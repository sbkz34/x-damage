extends Node
## Mode Point de contrôle (4v4) :
## - une zone neutre au centre, verrouillée quelques secondes au début de chaque manche ;
## - elle se capture en y restant sans ennemi (plus vite à plusieurs) ;
## - l'équipe qui la tient gagne du pourcentage ; à 100 %, elle remporte la manche ;
## - on ne peut pas finir une manche tant que le point est contesté (prolongation) ;
## - la partie se joue en 2 manches gagnantes ; réapparition 8 s après une élimination ;
## - avant chaque manche, compte à rebours portes fermées : chacun reste dans sa base ;
## - chaque base est une zone protégée : on y est invulnérable, on s'y soigne vite et on peut y changer
##   de héros ; un ennemi qui y entre (par un ultime, par exemple) est repoussé et blessé.

signal kill_feed(killer: Node, victim: Node)
signal round_over(winner: int)
signal match_over(winner: int)

enum Phase { SETUP, LOCKED, PLAYING, ROUND_END, MATCH_END }

const POINT := Vector3.ZERO
const RADIUS := 4.0
const SETUP_TIME := 10.0 ## compte à rebours avant la première manche (portes fermées)
const SETUP_TIME_NEXT := 6.0 ## avant les manches suivantes
const LOCK_TIME := 6.0
const SAFE_HEAL := 120.0 ## PV par seconde dans sa base
const REPEL_DAMAGE := 30
const CAPTURE_TIME := 8.0 ## secondes pour capturer seul
const PERCENT_PER_SECOND := 1.25 ## 80 s de contrôle pour gagner une manche
const RESPAWN_TIME := 8.0
const ROUND_END_TIME := 5.0
const ROUNDS_TO_WIN := 2
const SPAWN_Z := 27.0 ## distance des bases au point (arène de test ; chaque carte peut la changer)

var kind := "point" ## type de mode (« convoy » pour le Convoi)
var spawn_z := SPAWN_Z
## Zones protégées des bases, par équipe (vides = aucune). Fournies par la carte.
var safe_zones: Array[AABB] = [AABB(), AABB()]
var heroes: Array[Node] = []
var phase: Phase = Phase.SETUP
var phase_left := SETUP_TIME
var owner_team := -1 ## -1 = neutre
var capture := [0.0, 0.0] ## progression de capture (0..1) par équipe
var percent := [0.0, 0.0]
var rounds := [0, 0]
var round_number := 1
var on_point := [0, 0]
var contested := false
var winner := -1

var _respawn_left := {} ## héros -> secondes avant réapparition
var _killers := {} ## héros -> auteur de la dernière élimination
var _hold_spots := {} ## héros -> [position visée, temps restant] (bots)
var _rng := RandomNumberGenerator.new()
## Postes hors du point fournis par la carte, par équipe : nom → positions (voir FeteForaine.bot_posts).
var bot_posts: Array = [{}, {}]
var _posts := {} ## bot → [position, temps restant] quand il tient un poste hors du point


func setup(all_heroes: Array[Node]) -> void:
	heroes = all_heroes
	for h in heroes:
		h.died.connect(_on_died)
	_rng.randomize()


func _ready() -> void:
	_reset_round(true)


func _physics_process(delta: float) -> void:
	_tick_respawns(delta)
	_tick_safe_zones(delta)
	_count_on_point()
	match phase:
		Phase.SETUP:
			phase_left -= delta
			if phase_left <= 0.0:
				phase = Phase.LOCKED
				phase_left = LOCK_TIME
		Phase.LOCKED:
			phase_left -= delta
			if phase_left <= 0.0:
				phase = Phase.PLAYING
		Phase.PLAYING:
			_tick_capture(delta)
		Phase.ROUND_END:
			phase_left -= delta
			if phase_left <= 0.0:
				round_number += 1
				_reset_round(false)
		Phase.MATCH_END:
			phase_left -= delta


func spawn_point(team: int, index: int) -> Vector3:
	var side := 1.0 if team == 0 else -1.0
	return Vector3((index - 1.5) * 2.2, 0.05, spawn_z * side)


func spawn_yaw(team: int) -> float:
	return 0.0 if team == 0 else PI # face au point


## Portes des bases fermées (compte à rebours avant la manche).
func doors_closed() -> bool:
	return phase == Phase.SETUP


## Portes de la base d'une équipe fermées (le Convoi garde les attaquants enfermés plus longtemps).
func doors_closed_for(_team: int) -> bool:
	return doors_closed()


## Score de la partie vu par une équipe (« 2 – 1 »).
func score_text(team: int) -> String:
	return "%d – %d" % [rounds[team], rounds[1 - team]]


## Score avec son intitulé, pour le tableau des scores.
func score_label(team: int) -> String:
	return "Manches  " + score_text(team)


## Le héros est-il sur l'objectif (pour les statistiques) ?
func on_objective(h: Node) -> bool:
	var p: Vector3 = h.global_position - POINT
	return Vector2(p.x, p.z).length() <= RADIUS and absf(p.y) < 3.0


## On peut changer de héros pendant le compte à rebours, mort, ou dans sa base.
func can_change_hero(h: Node) -> bool:
	if phase == Phase.MATCH_END:
		return false
	return phase == Phase.SETUP or not h.alive or h.safe


func respawn_left(h: Node) -> float:
	return _respawn_left.get(h, 0.0)


func killer_of(h: Node) -> Node:
	return _killers.get(h)


## Où un bot doit aller : sur le point, à une place qui lui est propre pour ne pas s'empiler.
## Où va un bot. La plupart du temps sur le point (un emplacement au hasard, renouvelé toutes les 2 à 4 s),
## mais pas tous : la tireuse d'élite prend souvent le toit du chamboule-tout, les autres tiennent parfois
## la piste ou la sortie de l'allée. Un bot à son poste revient sur le point si l'adversaire le prend
## sans que personne de son équipe ne le conteste.
func bot_goal(h: Node) -> Vector3:
	var post: Array = _posts.get(h, [])
	if not post.is_empty():
		post[1] -= 0.1
		if post[1] > 0.0 and not _point_needs_help(h):
			return post[0]
		_posts.erase(h)
	var spot: Array = _hold_spots.get(h, [Vector3.ZERO, 0.0])
	spot[1] -= 0.1
	if spot[1] <= 0.0:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.5, RADIUS - 1.0)
		spot = [POINT + Vector3(cos(a) * r, 0.0, sin(a) * r), _rng.randf_range(2.0, 4.0)]
		_hold_spots[h] = spot
		var chosen := _pick_post(h)
		if not chosen.is_empty():
			_posts[h] = chosen
			return chosen[0]
	_hold_spots[h] = spot
	return spot[0]


## Tire au sort un poste hors du point (ou rien) : [position, durée].
func _pick_post(h: Node) -> Array:
	var posts: Dictionary = bot_posts[h.team] if h.team < bot_posts.size() else {}
	if posts.is_empty() or phase != Phase.PLAYING or _point_needs_help(h):
		return []
	var sniper: bool = h.data.scope_fov > 0.0
	var ranged_dps: bool = h.data.role == HeroData.Role.DPS and h.weapon.data.kind != WeaponData.Kind.MELEE
	var chance := 0.55 if sniper else (0.14 if ranged_dps else 0.05)
	if _rng.randf() > chance:
		return []
	var kind: String
	if sniper:
		kind = "perch" if _rng.randf() < 0.7 else "rink"
	else:
		kind = ["flank", "rink", "perch"][_rng.randi_range(0, 2)] if ranged_dps else ["flank", "rink"][_rng.randi_range(0, 1)]
	var list: Array = posts.get(kind, [])
	if list.is_empty():
		return []
	var p: Vector3 = list[_rng.randi_range(0, list.size() - 1)]
	return [p + Vector3(_rng.randf_range(-0.6, 0.6), 0.0, _rng.randf_range(-0.6, 0.6)),
		_rng.randf_range(18.0, 32.0) if sniper else _rng.randf_range(8.0, 15.0)]


## Le point est (ou va être) pris par l'adversaire et personne de l'équipe n'y est.
func _point_needs_help(h: Node) -> bool:
	if phase != Phase.PLAYING:
		return false
	var enemy := 1 - int(h.team)
	return on_point[h.team] == 0 and (on_point[enemy] > 0 or owner_team == enemy)


func _reset_round(first: bool) -> void:
	phase = Phase.SETUP
	phase_left = SETUP_TIME if first else SETUP_TIME_NEXT
	owner_team = -1
	capture = [0.0, 0.0]
	percent = [0.0, 0.0]
	_respawn_left.clear()
	var counts := [0, 0]
	for h in heroes:
		var i: int = counts[h.team]
		counts[h.team] += 1
		h.respawn(spawn_point(h.team, i), spawn_yaw(h.team))
		if first:
			h.ult_charge = 0.0


func _tick_respawns(delta: float) -> void:
	for h in _respawn_left.keys():
		_respawn_left[h] -= delta
		if _respawn_left[h] <= 0.0:
			_respawn_left.erase(h)
			if phase != Phase.MATCH_END:
				h.respawn(spawn_point(h.team, _rng.randi_range(0, 3)), spawn_yaw(h.team))


func _tick_safe_zones(delta: float) -> void:
	for h in heroes:
		if not h.alive:
			h.safe = false
			continue
		var own: AABB = safe_zones[h.team]
		h.safe = own.has_volume() and own.has_point(h.global_position)
		if h.safe and h.hp < h.data.max_hp:
			h.heal(SAFE_HEAL * delta, null)
		var enemy: AABB = safe_zones[1 - h.team]
		if enemy.has_volume() and enemy.has_point(h.global_position) and h._knock_t <= 0.0:
			# Repoussé vers le centre de la carte, et blessé.
			var out := Vector3(0, 0, -signf(enemy.get_center().z))
			h.knockback(out * 14.0 + Vector3.UP * 5.0, true) # même Bosco (pied marin) est repoussé
			h.take_hit(REPEL_DAMAGE, h.global_position, null)


func _count_on_point() -> void:
	on_point = [0, 0]
	for h in heroes:
		if not h.alive:
			continue
		var p: Vector3 = h.global_position - POINT
		if Vector2(p.x, p.z).length() <= RADIUS and absf(p.y) < 3.0:
			on_point[h.team] += 1
	contested = on_point[0] > 0 and on_point[1] > 0


func _tick_capture(delta: float) -> void:
	for t in 2:
		var other := 1 - t
		if on_point[t] > 0 and on_point[other] == 0 and owner_team != t:
			# Capture, plus rapide à plusieurs (jusqu'à x2 à trois et plus).
			var speed := 1.0 + 0.5 * (mini(on_point[t], 3) - 1)
			capture[t] += delta / CAPTURE_TIME * speed
			capture[other] = maxf(0.0, capture[other] - delta / CAPTURE_TIME)
			if capture[t] >= 1.0:
				owner_team = t
				capture = [0.0, 0.0]
		elif on_point[t] == 0 and owner_team != t:
			capture[t] = maxf(0.0, capture[t] - delta / (CAPTURE_TIME * 2.0))

	if owner_team >= 0:
		var enemy := 1 - owner_team
		var cap := 99.0 if (contested or capture[enemy] > 0.0) else 100.0 # prolongation
		percent[owner_team] = minf(cap, percent[owner_team] + PERCENT_PER_SECOND * delta)
		if percent[owner_team] >= 100.0:
			_end_round(owner_team)


func _end_round(team: int) -> void:
	rounds[team] += 1
	round_over.emit(team)
	if rounds[team] >= ROUNDS_TO_WIN:
		phase = Phase.MATCH_END
		phase_left = 6.0
		winner = team
		match_over.emit(team)
	else:
		phase = Phase.ROUND_END
		phase_left = ROUND_END_TIME


func _on_died(victim: Node, killer: Node) -> void:
	_respawn_left[victim] = RESPAWN_TIME
	_killers[victim] = killer
	kill_feed.emit(killer, victim)
