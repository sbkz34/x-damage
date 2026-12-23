extends Node
## Répliques des héros pendant la partie (hors ultimes) : élimination, série, merci, appel au soin, combo,
## réapparition. Fichiers assets/voix/<héros>_<situation>_<n>.ogg ; une situation sans fichier reste muette.
## Règles : une seule réplique à la fois dans l'équipe, jamais par-dessus l'annonceuse ou un ultime, et
## jamais deux fois la même prise de suite. Les coéquipiers s'entendent de près, les ennemis de très près.

const Sfx := preload("res://scripts/core/sfx.gd")
const DIR := "res://assets/voix/"
## situation -> [chance pour le joueur, chance pour un bot, pause mini par héros (s), priorité]
const RULES := {
	elim = [0.65, 0.4, 7.0, 1],
	serie = [1.0, 0.7, 10.0, 3],
	merci = [0.8, 0.4, 14.0, 1],
	bas = [0.9, 0.5, 16.0, 2],
	combo = [1.0, 0.7, 6.0, 2],
	retour = [0.6, 0.15, 20.0, 0],
}
const QUIET := 1.2 ## silence après chaque réplique (s)
const SERIES_WINDOW := 6.0

static var _streams := {}

var heroes: Array = []
var viewer: Node
var announcer: Node
var spoken := 0 ## nombre de répliques dites (tests)
var last := "" ## dernière réplique : « héros_situation »

var _t := 0.0
var _busy_until := 0.0
var _priority := -1
var _player: Node
var _ready_at := {} ## « héros:situation » -> instant
var _kills := {} ## héros -> instants des dernières éliminations
var _healed := {} ## héros -> soins reçus récemment


static func stream(hero_id: String, event: String) -> AudioStream:
	var key := hero_id + "_" + event
	if _streams.has(key):
		return _streams[key]
	var r := AudioStreamRandomizer.new()
	r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	r.random_pitch = 1.015
	var i := 0
	while ResourceLoader.exists(DIR + "%s_%d.ogg" % [key, i]):
		r.add_stream(-1, load(DIR + "%s_%d.ogg" % [key, i]))
		i += 1
	_streams[key] = r if i > 0 else null
	return _streams[key]


func setup(all: Array, the_viewer: Node, the_announcer: Node) -> void:
	heroes = all
	viewer = the_viewer
	announcer = the_announcer
	for h in heroes:
		_healed[h] = 0.0
		h.eliminated.connect(_on_kill.bind(h))
		h.respawned.connect(func() -> void: say(h, "retour", 0.7))
		h.damaged.connect(func(_n: int, _who: Node) -> void: _on_damaged(h))
		h.healed.connect(func(n: int) -> void: _on_healed(h, n))
		h.ability_used.connect(_on_ability.bind(h))
		_preload(h)
		h.hero_changed.connect(_preload.bind(h))


func _preload(h: Node) -> void:
	for event in RULES:
		stream(_id(h), event)


func _id(h: Node) -> String:
	return h.data.resource_path.get_file().get_basename()


func _on_kill(target: Node, h: Node) -> void:
	if not target.has_method("respawn"):
		return
	var list: Array = _kills.get(h, [])
	list = list.filter(func(t: float) -> bool: return _t - t < SERIES_WINDOW)
	list.append(_t)
	_kills[h] = list
	say(h, "serie" if list.size() >= 3 else "elim", 0.45)


func _on_damaged(h: Node) -> void:
	if h.alive and h.hp < h.data.max_hp * 0.3:
		say(h, "bas", 0.15)


func _on_healed(h: Node, amount: int) -> void:
	_healed[h] = _healed.get(h, 0.0) + amount
	if _healed[h] > h.data.max_hp * 0.35 and not h.safe:
		_healed[h] = 0.0
		# On ne remercie pas quand on s'est soigné tout seul
		if h.data.role != 2 and _healer_near(h):
			say(h, "merci", 0.3)


func _healer_near(h: Node) -> bool:
	for o in heroes:
		if o != h and o.team == h.team and o.data.role == 2 and o.alive and o.global_position.distance_to(h.global_position) < 25.0:
			return true
	return false


func _on_ability(slot: StringName, h: Node) -> void:
	if slot == &"ultimate":
		# L'ultime a sa propre voix : tout le monde se tait
		_stop()
		_busy_until = _t + 2.6
		_priority = 9
	elif slot == &"ability_3" and not h.combo.is_empty():
		say(h, "combo", 0.0)


## Demande une réplique. Elle est abandonnée si le héros meurt, si quelqu'un parle déjà ou si c'est trop tôt.
func say(h: Node, event: String, delay := 0.0) -> bool:
	var rule: Array = RULES[event]
	var mine: bool = h == viewer
	var key := "%d:%s" % [h.get_instance_id(), event]
	if _t < _ready_at.get(key, 0.0) or randf() > (rule[0] if mine else rule[1]):
		return false
	var flow := stream(_id(h), event)
	if flow == null:
		return false
	var priority: int = rule[3] + (2 if mine else 0)
	if _t < _busy_until and priority <= _priority:
		return false
	if announcer and announcer.speaking():
		return false
	var reach := 200.0
	if not mine:
		reach = 40.0 if h.team == viewer.team else 16.0
		var cam := get_viewport().get_camera_3d()
		if cam == null or cam.global_position.distance_to(h.global_position) > reach:
			return false
	_ready_at[key] = _t + rule[2]
	_priority = priority
	_busy_until = _t + delay + 2.5
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
		if not is_instance_valid(h) or not h.alive or h.replaying:
			return false
	_play(h, flow, mine)
	last = _id(h) + "_" + event
	return true


func _play(h: Node, flow: AudioStream, mine: bool) -> void:
	_stop()
	if mine:
		_player = AudioStreamPlayer.new()
		_player.volume_db = -3.0
	else:
		_player = AudioStreamPlayer3D.new()
		_player.unit_size = 9.0
		_player.volume_db = 0.0
		_player.max_distance = 50.0
		_player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_player.stream = flow
	_player.bus = AudioMix.VOICE
	h.add_child(_player)
	if not mine:
		_player.position = Vector3.UP * 1.6
		if AudioMix.bus_at(_player.global_position) == AudioMix.BEHIND:
			_player.volume_db = -8.0
	_player.finished.connect(_player.queue_free)
	_player.play()
	spoken += 1


func _stop() -> void:
	if is_instance_valid(_player) and not _player.is_queued_for_deletion():
		_player.queue_free()
	_player = null


func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(_player) and _player.playing:
		_busy_until = _t + QUIET
	elif _t >= _busy_until:
		_priority = -1
	for h in _healed:
		_healed[h] = maxf(0.0, _healed[h] - delta * 12.0)
