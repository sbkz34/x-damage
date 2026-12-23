extends Node3D
## Fond sonore d'une carte : une nappe continue (foule, mer), des sources placées dans le décor (orgue du
## manège) et des événements espacés (mouettes, bouée, corne de brume, wagon des montagnes russes).

const DIR := "res://assets/ambiance/"
## bed : nappe [son, dB]. sources : [son, position, dB, portée]. events : [son, variantes, délai min, délai max, dB, position ou rayon].
const MAPS := {
	fete = {
		bed = ["fete_foule", -8.0],
		sources = [["fete_orgue", Vector3(0, 3.0, 0), -15.0, 60.0]],
		events = [["wagon", 3, 14.0, 30.0, -10.0, Vector3(-40, 14, -30)], ["stand", 3, 9.0, 24.0, -20.0, 26.0]],
	},
	port = {
		bed = ["port_mer", -9.0],
		sources = [],
		events = [["mouette", 5, 3.5, 11.0, -11.0, 34.0], ["bouee", 2, 12.0, 26.0, -14.0, Vector3(48, 1, 10)],
			["corne", 2, 45.0, 90.0, -12.0, Vector3(80, 6, -60)]],
	},
	arena = {bed = ["arene", -6.0], sources = [], events = []},
}

var map_id := "fete"
var _next: Array = [] ## délai restant de chaque événement


func _ready() -> void:
	var def: Dictionary = MAPS[map_id]
	var bed := AudioStreamPlayer.new()
	bed.stream = _loop(def.bed[0])
	bed.volume_db = def.bed[1]
	bed.bus = AudioMix.AMBIENCE
	add_child(bed)
	bed.play(randf() * 8.0)
	for s in def.sources:
		var p := _player3d(_loop(s[0]), s[1], s[2], s[3])
		p.play()
	for e in def.events:
		_next.append(randf_range(1.0, e[3] * 0.6))


func _loop(sound: String) -> AudioStream:
	var s: AudioStreamOggVorbis = load(DIR + sound + ".ogg")
	s.loop = true
	return s


func _player3d(stream: AudioStream, at: Vector3, db: float, reach: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = db
	p.unit_size = 14.0
	p.max_distance = reach
	p.bus = AudioMix.AMBIENCE
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(p)
	p.global_position = at
	return p


func _process(delta: float) -> void:
	var events: Array = MAPS[map_id].events
	for i in events.size():
		_next[i] -= delta
		if _next[i] > 0.0:
			continue
		var e: Array = events[i]
		_next[i] = randf_range(e[2], e[3])
		var at: Vector3
		if e[5] is Vector3:
			at = e[5]
		else:
			var a := randf() * TAU
			at = Vector3(cos(a) * e[5], randf_range(5.0, 14.0), sin(a) * e[5])
		var p := _player3d(load(DIR + "%s_%d.ogg" % [e[0], randi() % e[1]]), at, e[4], 200.0)
		p.unit_size = 40.0
		p.pitch_scale = randf_range(0.94, 1.07)
		p.finished.connect(p.queue_free)
		p.play()
