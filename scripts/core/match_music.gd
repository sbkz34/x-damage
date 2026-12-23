extends Node
## Musique de match : silencieuse la plupart du temps, elle monte quand la manche se joue.
## Trois couches jouées exactement ensemble (assets/music/match_1 à 3), dosées selon la tension (0 à 1) :
## pulsation grave, puis cordes et percussions, puis cuivres et chœur en prolongation.

const LAYERS := 3
const STARTS := [0.15, 0.45, 0.8] ## tension à laquelle chaque couche commence à entrer
const FULL := [0.4, 0.75, 1.0]

var mode: Node
var tension := 0.0

var _sync: AudioStreamSynchronized
var _player: AudioStreamPlayer
var _levels := [0.0, 0.0, 0.0]


func _ready() -> void:
	_sync = AudioStreamSynchronized.new()
	_sync.stream_count = LAYERS
	for i in LAYERS:
		var s: AudioStreamOggVorbis = load("res://assets/music/match_%d.ogg" % (i + 1))
		s.loop = true
		_sync.set_sync_stream(i, s)
		_sync.set_sync_stream_volume(i, -60.0)
	_player = AudioStreamPlayer.new()
	_player.stream = _sync
	_player.bus = AudioMix.MUSIC
	add_child(_player)


func _process(delta: float) -> void:
	var goal := _goal() if Settings.match_music else 0.0
	# Monte en 2 s, retombe en 6 s : pas d'aller-retour à chaque changement de main
	tension = move_toward(tension, goal, delta * (0.5 if goal > tension else 0.17))
	var heard := false
	for i in LAYERS:
		var want := clampf(inverse_lerp(STARTS[i], FULL[i], tension), 0.0, 1.0)
		_levels[i] = move_toward(_levels[i], want, delta * 0.6)
		_sync.set_sync_stream_volume(i, linear_to_db(maxf(_levels[i], 0.001)))
		heard = heard or _levels[i] > 0.0
	_player.volume_db = linear_to_db(maxf(Settings.music_volume, 0.001)) - 7.0
	if heard and not _player.playing:
		_player.play()
	elif not heard and _player.playing:
		_player.stop() # rien à décoder tant que la partie est calme


## Tension de la partie, de 0 (calme) à 1 (prolongation).
func _goal() -> float:
	if mode == null or mode.phase != mode.Phase.PLAYING:
		return 0.0
	if mode.kind == "convoy":
		if mode.overtime:
			return 1.0
		var t := 0.0
		if mode.time_left < 30.0:
			t = remap(mode.time_left, 30.0, 0.0, 0.4, 0.8)
		var goal: float = mode.checkpoints[mini(mode.next_checkpoint, mode.checkpoints.size() - 1)]
		if goal - mode.progress < 8.0 and mode.moving > 0:
			t = maxf(t, 0.6)
		return t
	var lead: float = maxf(mode.percent[0], mode.percent[1])
	var owner: int = mode.owner_team
	if owner >= 0 and mode.percent[owner] >= 99.0 and mode.contested:
		return 1.0
	var tense := clampf(remap(lead, 65.0, 95.0, 0.2, 0.75), 0.0, 0.75) if lead >= 65.0 else 0.0
	# Le point est en train de basculer : la pulsation entre
	if owner >= 0 and mode.capture[1 - owner] > 0.45:
		tense = maxf(tense + 0.15, 0.35)
	return minf(tense, 0.9)
