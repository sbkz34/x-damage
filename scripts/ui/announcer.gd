extends Node
## Annonceuse (voix) du mode Point de contrôle et du Convoi, du point de vue de l'équipe du joueur.
## Point de contrôle :
## point ouvert, point pris / repris / pris par l'ennemi, 50 % atteints (par nous ou par l'ennemi),
## prolongations, manche remportée / perdue, victoire / défaite.
## Convoi : rôle (« Escortez / Arrêtez le convoi »), points de passage franchis, convoi livré,
## changement de camp, prolongations, victoire / défaite.
## Une réplique à la fois : les suivantes attendent leur tour (et sont oubliées si elles ont trop attendu).

const Sfx := preload("res://scripts/core/sfx.gd")
const MAX_WAIT_MS := 3500

var mode: Node
var team := 0

var _player: AudioStreamPlayer
var _queue: Array = [] ## [nom du son, instant de la demande]
var _last_phase := -1
var _last_owner := -1
var _half_said := [false, false]
var _overtime_said := false
var _round := 1


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = AudioMix.VOICE # reste net quand le son du jeu est étouffé
	_player.volume_db = 0.0
	add_child(_player)
	_last_phase = mode.phase
	mode.round_over.connect(_on_round_over)
	if mode.kind == "convoy":
		mode.checkpoint_reached.connect(func(attacker: int, _i: int) -> void:
			say("ann_checkpoint_us" if attacker == team else "ann_checkpoint_enemy"))
		mode.attack_over.connect(_on_attack_over)


## Vrai pendant une annonce, ou si une annonce attend : les héros se taisent.
func speaking() -> bool:
	return _player.playing or not _queue.is_empty()


func say(line: String) -> void:
	_queue.append([line, Time.get_ticks_msec()])


func _process(_delta: float) -> void:
	_watch()
	if not _player.playing and not _queue.is_empty():
		var next: Array = _queue.pop_front()
		if Time.get_ticks_msec() - int(next[1]) <= MAX_WAIT_MS:
			_player.stream = Sfx.stream(next[0], 1.0)
			_player.play()


func _watch() -> void:
	if mode.kind == "convoy":
		_watch_convoy()
		return
	if mode.round_number != _round:
		_round = mode.round_number
		_half_said = [false, false]
		_overtime_said = false
		_last_owner = -1
	var phase: int = mode.phase
	if phase != _last_phase:
		if phase == mode.Phase.PLAYING and _last_phase == mode.Phase.LOCKED:
			say("ann_point_open")
		_last_phase = phase
	if phase != mode.Phase.PLAYING:
		return
	var owner: int = mode.owner_team
	if owner != _last_owner and owner >= 0:
		if owner == team:
			say("ann_we_retook" if _last_owner == 1 - team else "ann_we_took")
		else:
			say("ann_enemy_took")
	_last_owner = owner
	for t in 2:
		if not _half_said[t] and mode.percent[t] >= 50.0:
			_half_said[t] = true
			say("ann_we_50" if t == team else "ann_enemy_50")
	if not _overtime_said and owner >= 0 and mode.percent[owner] >= 99.0 and mode.contested:
		_overtime_said = true
		say("ann_overtime")


## Convoi : rôle au début de chaque manche (défenseurs à l'ouverture de leurs portes, attaquants à la
## leur), prolongation.
func _watch_convoy() -> void:
	if mode.round_number != _round:
		_round = mode.round_number
		_overtime_said = false
	var phase: int = mode.phase
	if phase != _last_phase:
		var attack: bool = mode.attacker == team
		if phase == mode.Phase.LOCKED and not attack:
			say("ann_convoy_defend")
		elif phase == mode.Phase.PLAYING and attack:
			say("ann_convoy_attack")
		_last_phase = phase
	if not _overtime_said and mode.overtime:
		_overtime_said = true
		say("ann_overtime")


func _on_attack_over(attacker: int, _distance: float, full: bool) -> void:
	if full:
		say("ann_delivered_us" if attacker == team else "ann_delivered_enemy")
	await get_tree().process_frame
	if mode.phase == mode.Phase.ROUND_END:
		say("ann_swap")


func _on_round_over(winner: int) -> void:
	# La dernière manche se termine par « Victoire » ou « La partie est perdue ».
	await get_tree().process_frame
	if mode.phase == mode.Phase.MATCH_END:
		say("ann_victory" if mode.winner == team else "ann_defeat")
	else:
		say("ann_round_won" if winner == team else "ann_round_lost")
