extends Node
## Musique (autoload « Music ») : un seul lecteur, fondu entre deux morceaux, volume réglé dans les options.
## - play(chemin, boucle) : lance un morceau (ne fait rien s'il joue déjà) ;
## - stop(fondu) : coupe la musique en fondu (les parties se jouent sans musique).

var _player: AudioStreamPlayer
var _current := ""
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.set_meta("clear", true) # reste net quand le son du jeu est étouffé
	_player.bus = &"Clair"
	add_child(_player)
	Settings.changed.connect(_apply_volume)
	_apply_volume()


func play(path: String, loop := true, fade := 0.6) -> void:
	if path == _current and _player.playing:
		return
	_current = path
	var stream: AudioStreamOggVorbis = load(path)
	stream.loop = loop
	if _tween:
		_tween.kill()
	_player.stream = stream
	_player.volume_db = -40.0 if fade > 0.0 else _target_db()
	_player.play()
	if fade > 0.0:
		_tween = create_tween()
		_tween.tween_property(_player, "volume_db", _target_db(), fade)


func stop(fade := 0.8) -> void:
	_current = ""
	if not _player.playing:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_player, "volume_db", -40.0, fade)
	_tween.tween_callback(_player.stop)


## Position de lecture (s), corrigée de la latence de sortie : sert à caler l'intro sur la musique.
func position() -> float:
	if not _player.playing:
		return -1.0
	return _player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()


func _target_db() -> float:
	return linear_to_db(maxf(Settings.music_volume, 0.001)) - 2.0


func _apply_volume() -> void:
	if _player.playing and (_tween == null or not _tween.is_running()):
		_player.volume_db = _target_db()
