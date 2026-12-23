extends RefCounted
## Banque de sons (packs Kenney, CC0 ; préparés par tools/build_sfx.py dans assets/sfx/).
## Chaque son a plusieurs variantes (nom_0.ogg, nom_1.ogg…) jouées au hasard avec une légère
## variation de hauteur, pour éviter l'effet « mitraillette » des sons répétés.
## - stream(nom) : flux à brancher sur un lecteur existant (sons fréquents) ;
## - play_2d / play_3d : son ponctuel, le lecteur se supprime tout seul à la fin.
## - play_at(hero, …) : en 2D si c'est le héros du joueur, sinon spatialisé à sa position.

const DIR := "res://assets/sfx/"

static var _streams := {}


static func stream(sound: String, pitch_variation := 1.06) -> AudioStream:
	var key := "%s/%.2f" % [sound, pitch_variation]
	if _streams.has(key):
		return _streams[key]
	var r := AudioStreamRandomizer.new()
	r.random_pitch = pitch_variation
	r.random_volume_offset_db = 1.0
	var i := 0
	while ResourceLoader.exists(DIR + "%s_%d.ogg" % [sound, i]):
		r.add_stream(-1, load(DIR + "%s_%d.ogg" % [sound, i]))
		i += 1
	if i == 0:
		push_warning("Son introuvable : " + sound)
	_streams[key] = r
	return r


## Charge toute la banque d'avance (appelé pendant l'écran de chargement : pas d'accroc au premier son).
static func preload_all() -> void:
	var dir := DirAccess.open(DIR)
	if dir == null:
		return
	var names := {}
	for f in dir.get_files():
		f = f.trim_suffix(".import").trim_suffix(".remap")
		if f.ends_with(".ogg"):
			names[f.substr(0, f.rfind("_"))] = true
	for n in names:
		stream(n)
		if n.begins_with("ann_") or n.begins_with("ult_"):
			stream(n, 1.0) # voix : jouées sans variation de hauteur


## Son d'interface ou du joueur lui-même (non spatialisé).
static func play_2d(parent: Node, sound: String, volume_db := 0.0, pitch_variation := 1.06) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var flow: AudioStreamRandomizer = stream(sound, pitch_variation)
	if flow.streams_count == 0:
		return # son manquant : silence plutôt qu'un lecteur vide
	var p := AudioStreamPlayer.new()
	p.stream = flow
	p.volume_db = volume_db
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Son dans le monde : on entend d'où il vient, et il s'atténue avec la distance.
static func play_3d(parent: Node, sound: String, at: Vector3, volume_db := 0.0, max_distance := 50.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var flow: AudioStreamRandomizer = stream(sound)
	if flow.streams_count == 0:
		return # son manquant : silence plutôt qu'un lecteur vide
	var p := AudioStreamPlayer3D.new()
	p.stream = flow
	p.volume_db = volume_db
	p.unit_size = 10.0
	p.max_distance = max_distance
	p.top_level = true
	p.bus = AudioMix.bus_at(at)
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()


## Son émis par un héros : en 2D (plein volume) pour le héros du joueur, en 3D pour les autres.
static func play_hero(hero: Node, sound: String, volume_db := 0.0) -> void:
	if hero == null or not hero.is_inside_tree():
		return
	if is_local(hero):
		play_2d(hero, sound, volume_db)
	else:
		play_3d(hero, sound, (hero as Node3D).global_position + Vector3(0, 1, 0), volume_db)


## Réplique d'ultime d'un héros (voix + son) : pleine voix pour le joueur, entendue de loin pour les autres
## (on doit savoir qu'un ultime part, même de l'autre côté de la carte). Un ennemi dit une autre phrase,
## plus menaçante, sur un son plus sombre : ult_<héros>_0.ogg (alliés) / ult_<héros>_enemy_0.ogg (ennemis).
static func play_ult_voice(hero: Node, enemy: bool) -> void:
	if hero == null or not hero.is_inside_tree():
		return
	var sound := "ult_" + String(hero.data.resource_path.get_file().get_basename()) + ("_enemy" if enemy else "")
	if not ResourceLoader.exists(DIR + sound + "_0.ogg"):
		return
	if is_local(hero):
		var mine := AudioStreamPlayer.new()
		mine.stream = stream(sound, 1.0)
		mine.bus = AudioMix.VOICE
		hero.add_child(mine)
		mine.finished.connect(mine.queue_free)
		mine.play()
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(sound, 1.0)
	p.volume_db = 4.0
	p.bus = AudioMix.VOICE
	p.unit_size = 30.0
	p.max_distance = 200.0
	p.top_level = true
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hero.get_parent().add_child(p)
	p.global_position = (hero as Node3D).global_position + Vector3.UP * 1.5
	p.finished.connect(p.queue_free)
	p.play()


static func is_local(hero: Node) -> bool:
	return hero != null and hero.get("controller") != null and hero.controller.get_script() != null \
		and hero.controller.get_script().resource_path.ends_with("player_input.gd")
