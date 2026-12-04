extends "res://scripts/modes/control_point_mode.gd"
## Mode Convoi (4v4), en deux manches :
## - à chaque manche, une équipe attaque : elle escorte le convoi le long du parcours, de sa base jusqu'à
##   la porte de la base adverse ; l'autre équipe défend et doit l'arrêter ;
## - le convoi avance quand un attaquant est à côté (plus vite à plusieurs), s'arrête dès qu'un défenseur
##   est à côté, et recule lentement s'il reste seul trop longtemps (jamais en deçà d'un point de passage) ;
## - le temps est compté ; chaque point de passage franchi en rajoute ; quand le temps est écoulé,
##   la manche continue tant qu'un attaquant touche le convoi (prolongation) ;
## - à la seconde manche, les rôles s'inversent : l'équipe qui va le plus loin gagne ; si les deux
##   équipes livrent le convoi, la plus rapide gagne ;
## - les défenseurs sortent les premiers : les portes des attaquants restent fermées ATTACK_DELAY
##   secondes de plus.
## La carte est symétrique par rotation d'un demi-tour : le parcours de l'équipe rouge est celui de
## l'équipe bleue tourné de 180° autour du centre ; chaque équipe garde sa base.

signal checkpoint_reached(attacker: int, index: int)
signal attack_over(attacker: int, distance: float, delivered: bool)

const PUSH_RADIUS := 3.6 ## distance (au sol) pour pousser ou bloquer le convoi
const SPEEDS := [0.0, 1.5, 1.8, 2.1] ## vitesse (m/s) selon le nombre d'attaquants à côté
const ROLLBACK_DELAY := 6.0 ## secondes sans attaquant avant que le convoi recule
const ROLLBACK_SPEED := 0.35
const START_TIME := 90.0 ## temps de départ de chaque attaque
const CHECKPOINT_BONUS := 45.0 ## temps ajouté à chaque point de passage
const OVERTIME_GRACE := 1.0 ## la prolongation s'arrête 1 s après le départ du dernier attaquant
const ATTACK_DELAY := 10.0 ## avance des défenseurs : les portes des attaquants s'ouvrent 10 s après les leurs

var path := PackedVector3Array() ## parcours de l'équipe bleue (0) ; celui de l'équipe rouge est tourné de 180°
var checkpoints: Array[float] = [] ## distances (m) des points de passage, le dernier = l'arrivée
var length := 0.0
var _cum := PackedFloat32Array()

var first_attacker := 0
var attacker := 0
var progress := 0.0 ## distance parcourue (m)
var time_left := START_TIME
var time_used := 0.0
var overtime := false
var pushers := 0
var blockers := 0
var moving := 0 ## 1 = avance, -1 = recule, 0 = arrêté
var next_checkpoint := 0
## Résultat de chaque attaque : distance atteinte (m) et temps mis (s), -1 = pas encore jouée
var reached := [-1.0, -1.0]
var duration := [0.0, 0.0]
var delivered := [false, false]

var _idle_t := 0.0
var _grace := 0.0


func _init() -> void:
	kind = "convoy"


func set_path(points: PackedVector3Array, checkpoint_fractions: Array) -> void:
	path = points
	_cum.resize(path.size())
	_cum[0] = 0.0
	for i in range(1, path.size()):
		_cum[i] = _cum[i - 1] + path[i - 1].distance_to(path[i])
	length = _cum[path.size() - 1]
	checkpoints.clear()
	for f in checkpoint_fractions:
		checkpoints.append(length * float(f))
	checkpoints.append(length)


func _ready() -> void:
	_rng.randomize()
	first_attacker = _rng.randi_range(0, 1)
	attacker = first_attacker
	_reset_round(true)


## Point du parcours de l'équipe donnée, à une distance d.
func path_point(team: int, d: float) -> Vector3:
	var p := _sample(d)
	return p if team == 0 else Vector3(-p.x, p.y, -p.z)


## Direction (unitaire, au sol) du parcours de l'équipe donnée, à une distance d.
func path_dir(team: int, d: float) -> Vector3:
	var a := _sample(clampf(d - 1.0, 0.0, length))
	var b := _sample(clampf(d + 1.0, 0.0, length))
	var dir := (b - a)
	dir.y = 0.0
	dir = dir.normalized()
	return dir if team == 0 else -dir


func payload_position() -> Vector3:
	return path_point(attacker, progress)


func payload_dir() -> Vector3:
	return path_dir(attacker, progress)


func defender() -> int:
	return 1 - attacker


func _sample(d: float) -> Vector3:
	if path.size() < 2:
		return Vector3.ZERO
	d = clampf(d, 0.0, length)
	var i := _cum.bsearch(d)
	i = clampi(i, 1, path.size() - 1)
	var seg := _cum[i] - _cum[i - 1]
	var t := 0.0 if seg <= 0.0 else (d - _cum[i - 1]) / seg
	return path[i - 1].lerp(path[i], t)


func _physics_process(delta: float) -> void:
	_tick_respawns(delta)
	_tick_safe_zones(delta)
	_count_near()
	match phase:
		Phase.SETUP:
			phase_left -= delta
			if phase_left <= 0.0:
				phase = Phase.LOCKED
				phase_left = ATTACK_DELAY
		Phase.LOCKED:
			phase_left -= delta
			if phase_left <= 0.0:
				phase = Phase.PLAYING
		Phase.PLAYING:
			_tick_convoy(delta)
		Phase.ROUND_END:
			phase_left -= delta
			if phase_left <= 0.0:
				round_number += 1
				attacker = 1 - first_attacker
				_reset_round(false)
		Phase.MATCH_END:
			phase_left -= delta


## Les défenseurs sortent pendant que les portes des attaquants restent fermées.
func doors_closed_for(team: int) -> bool:
	if phase == Phase.SETUP:
		return true
	return phase == Phase.LOCKED and team == attacker


func doors_closed() -> bool:
	return phase == Phase.SETUP


func can_change_hero(h: Node) -> bool:
	if phase == Phase.MATCH_END:
		return false
	return phase == Phase.SETUP or not h.alive or h.safe


## Distance atteinte par l'attaque d'une équipe (« 62 m », « livré », « — » si pas encore jouée).
func attack_text(team: int) -> String:
	if team == attacker and phase != Phase.MATCH_END and reached[team] < 0.0:
		return "%d m" % floori(progress) if phase >= Phase.PLAYING else "—"
	if reached[team] < 0.0:
		return "—"
	if delivered[team]:
		return "livré en %d:%02d" % [int(duration[team]) / 60, int(duration[team]) % 60]
	return "%d m" % floori(reached[team])


func score_text(team: int) -> String:
	return "%s – %s" % [attack_text(team), attack_text(1 - team)]


func score_label(team: int) -> String:
	return "Convoi  " + score_text(team)


func on_objective(h: Node) -> bool:
	return _near_payload(h)


func _near_payload(h: Node) -> bool:
	var p: Vector3 = h.global_position - payload_position()
	return Vector2(p.x, p.z).length() <= PUSH_RADIUS and absf(p.y) < 3.0


func _count_near() -> void:
	pushers = 0
	blockers = 0
	for h in heroes:
		if h.alive and _near_payload(h):
			if h.team == attacker:
				pushers += 1
			else:
				blockers += 1
	contested = pushers > 0 and blockers > 0
	on_point = [0, 0]
	on_point[attacker] = pushers
	on_point[defender()] = blockers


func _tick_convoy(delta: float) -> void:
	time_used += delta
	time_left = maxf(0.0, time_left - delta)
	moving = 0
	if pushers > 0 and blockers == 0:
		_idle_t = 0.0
		progress = minf(length, progress + SPEEDS[mini(pushers, 3)] * delta)
		moving = 1
	elif pushers == 0:
		_idle_t += delta
		var floor_d: float = checkpoints[next_checkpoint - 1] if next_checkpoint > 0 else 0.0
		if _idle_t >= ROLLBACK_DELAY and progress > floor_d:
			progress = maxf(floor_d, progress - ROLLBACK_SPEED * delta)
			moving = -1
	else:
		_idle_t = 0.0
	# Points de passage (le dernier est l'arrivée)
	while next_checkpoint < checkpoints.size() and progress >= checkpoints[next_checkpoint] - 0.01:
		next_checkpoint += 1
		if next_checkpoint >= checkpoints.size():
			_end_attack(true)
			return
		time_left += CHECKPOINT_BONUS
		checkpoint_reached.emit(attacker, next_checkpoint - 1)
	# Deuxième attaque : dès qu'elle dépasse la première (qui n'a pas livré), c'est gagné
	if round_number == 2 and not delivered[first_attacker] and progress > reached[first_attacker] + 0.01:
		_end_attack(false)
		return
	# Temps écoulé : prolongation tant qu'un attaquant touche le convoi
	if time_left <= 0.0:
		if pushers > 0:
			_grace = OVERTIME_GRACE
			overtime = true
		else:
			_grace -= delta
			if not overtime or _grace <= 0.0:
				_end_attack(false)


func _end_attack(full: bool) -> void:
	reached[attacker] = length if full else progress
	duration[attacker] = time_used
	delivered[attacker] = full
	attack_over.emit(attacker, reached[attacker], full)
	if round_number == 1:
		phase = Phase.ROUND_END
		phase_left = ROUND_END_TIME + 1.0
		return
	var a := first_attacker
	var b := 1 - first_attacker
	var win := a
	if delivered[a] and delivered[b]:
		win = b if duration[b] < duration[a] else a
	elif reached[b] > reached[a] or delivered[b]:
		win = b
	_finish(win)


func _finish(team: int) -> void:
	rounds[team] += 1
	winner = team
	phase = Phase.MATCH_END
	phase_left = 6.0
	round_over.emit(team)
	match_over.emit(team)


func _reset_round(first: bool) -> void:
	phase = Phase.SETUP
	phase_left = SETUP_TIME if first else SETUP_TIME_NEXT
	progress = 0.0
	time_left = START_TIME
	time_used = 0.0
	overtime = false
	next_checkpoint = 0
	_idle_t = 0.0
	_grace = 0.0
	moving = 0
	_respawn_left.clear()
	_hold_spots.clear()
	var counts := [0, 0]
	for h in heroes:
		var i: int = counts[h.team]
		counts[h.team] += 1
		h.respawn(spawn_point(h.team, i), spawn_yaw(h.team))
		if first:
			h.ult_charge = 0.0


## Où un bot doit aller : autour du convoi. Les attaquants se placent à côté ou derrière, les
## défenseurs un peu devant (entre le convoi et leur base) pour le bloquer.
func bot_goal(h: Node) -> Vector3:
	var spot: Array = _hold_spots.get(h, [Vector3.ZERO, 0.0])
	spot[1] -= 0.1
	var base := payload_position()
	var dir := payload_dir()
	var side := Vector3(-dir.z, 0.0, dir.x)
	if spot[1] <= 0.0:
		var ahead := _rng.randf_range(-2.0, 0.5) if h.team == attacker else _rng.randf_range(0.5, 2.6)
		var lateral := _rng.randf_range(-2.4, 2.4)
		spot = [Vector3(ahead, 0.0, lateral), _rng.randf_range(2.0, 4.0)]
	_hold_spots[h] = spot
	var o: Vector3 = spot[0]
	return base + dir * o.x + side * o.z
