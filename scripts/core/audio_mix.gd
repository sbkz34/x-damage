extends Node
## Mixage du jeu (autoload « AudioMix »). Bus en plus du principal :
## - « Monde » : sons du jeu (armes, impacts, pas…). Filtre passe-bas qui étouffe tout quand le joueur est
##   à bout de PV (set_muffle), puis écho du lieu : fort sous un toit, presque nul en plein air ;
## - « Derriere » : sons cachés par un mur, plus sourds et plus faibles, puis envoyés dans « Monde » ;
## - « Voix » : annonceuse et répliques des héros, volume réglable à part ;
## - « Ambiance » et « Musique » : fond sonore, qui s'efface un peu quand une voix parle ;
## - « Clair » : ce qui doit rester net (battement de cœur).
## Tout lecteur audio créé sur le bus principal passe automatiquement sur « Monde » ; ceux qui
## doivent rester nets se déclarent avec keep_clear(lecteur).

const WORLD := &"Monde"
const BEHIND := &"Derriere"
const VOICE := &"Voix"
const AMBIENCE := &"Ambiance"
const MUSIC := &"Musique"
const CLEAR := &"Clair"
const OPEN_HZ := 20000.0
const MUFFLED_HZ := 900.0
const LAYER_ROOF := 1 << 12 ## toits sans collision de jeu (voir MapBuilder)
const PROBE_EVERY := 0.25 ## s entre deux mesures du lieu
const CEILING := 14.0 ## au-dessus de cette hauteur, on est dehors
const WALL := 16.0

var _world_idx := -1
var _filter: AudioEffectLowPassFilter
var _reverb: AudioEffectReverb
var _muffle := 0.0
var _probe_t := 0.0
var _indoor := 0.0 ## 0 = plein air, 1 = pièce fermée
var _size := 0.5
var _wet := 0.0


func _ready() -> void:
	_world_idx = _add_bus(WORLD)
	_add_bus(CLEAR)
	_filter = AudioEffectLowPassFilter.new()
	_filter.cutoff_hz = OPEN_HZ
	_filter.resonance = 0.6
	AudioServer.add_bus_effect(_world_idx, _filter)
	AudioServer.set_bus_effect_enabled(_world_idx, 0, false)
	_reverb = AudioEffectReverb.new()
	_reverb.predelay_msec = 18.0
	_reverb.predelay_feedback = 0.15
	_reverb.hipass = 0.25
	_reverb.damping = 0.55
	_reverb.dry = 1.0
	_reverb.wet = 0.0
	AudioServer.add_bus_effect(_world_idx, _reverb)
	AudioServer.set_bus_effect_enabled(_world_idx, 1, false)

	var behind := _add_bus(BEHIND, WORLD)
	var wall := AudioEffectLowPassFilter.new()
	wall.cutoff_hz = 1500.0
	wall.resonance = 0.4
	AudioServer.add_bus_effect(behind, wall)
	AudioServer.set_bus_volume_db(behind, -3.0)

	_add_bus(VOICE)
	for bus in [AMBIENCE, MUSIC]:
		var duck := AudioEffectCompressor.new()
		duck.sidechain = VOICE
		duck.threshold = -30.0
		duck.ratio = 3.0
		duck.attack_us = 20000.0
		duck.release_ms = 500.0
		AudioServer.add_bus_effect(_add_bus(bus), duck)
	get_tree().node_added.connect(_on_node_added)
	Settings.changed.connect(_apply_volume)
	_apply_volume()


func _add_bus(bus_name: StringName, send := &"Master") -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		return idx
	AudioServer.add_bus()
	idx = AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, send)
	return idx


func _on_node_added(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer3D or node is AudioStreamPlayer2D:
		if node.bus == &"Master" and not node.has_meta("clear"):
			node.bus = WORLD


## Le lecteur reste net (pas d'étouffement).
func keep_clear(player: Node) -> void:
	player.set_meta("clear", true)
	player.bus = CLEAR


# --- espace -------------------------------------------------------------------------------------

## Mesure le lieu où se trouve l'oreille (la caméra) : plafond, murs, taille. L'écho suit en douceur.
func _physics_process(delta: float) -> void:
	_probe_t -= delta
	if _probe_t <= 0.0:
		_probe_t = PROBE_EVERY
		_probe()
	# Dehors, un léger renvoi des façades ; sous un toit, un vrai écho
	var target := lerpf(0.02, 0.26, _indoor)
	_wet = move_toward(_wet, target, delta * 0.35)
	_reverb.wet = _wet
	_reverb.room_size = lerpf(_reverb.room_size, _size, minf(1.0, delta * 3.0))
	AudioServer.set_bus_effect_enabled(_world_idx, 1, _wet > 0.025)


func _probe() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		_indoor = 0.0
		return
	var space := cam.get_world_3d().direct_space_state
	var from := cam.global_position
	var up := 0
	for d in [Vector3(0, 1, 0), Vector3(0.45, 1, 0), Vector3(-0.45, 1, 0), Vector3(0, 1, 0.45), Vector3(0, 1, -0.45)]:
		if _hit(space, from, d.normalized() * CEILING) >= 0.0:
			up += 1
	var walls := 0
	var total := 0.0
	for k in 6:
		var hit := _hit(space, from, Vector3(cos(k * TAU / 6.0), 0.05, sin(k * TAU / 6.0)) * WALL)
		walls += 1 if hit >= 0.0 else 0
		total += hit if hit >= 0.0 else WALL
	_indoor = (up / 5.0) * lerpf(0.35, 1.0, walls / 6.0)
	_size = clampf(0.25 + total / 6.0 / WALL * 0.6, 0.25, 0.8)


func _hit(space: PhysicsDirectSpaceState3D, from: Vector3, ray: Vector3) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ray, 1 | LAYER_ROOF))
	return from.distance_to(hit.position) if not hit.is_empty() else -1.0


func indoor() -> float:
	return _indoor


## Bus d'un son émis à cet endroit : « Derriere » si un mur le sépare de l'oreille, sinon « Monde ».
func bus_at(at: Vector3) -> StringName:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		return WORLD
	var ear := cam.global_position
	if ear.distance_squared_to(at) < 9.0:
		return WORLD
	var space := cam.get_world_3d().direct_space_state
	# Le son passe aussi par-dessus les obstacles bas : il faut que les deux trajets soient bouchés
	for lift in [0.3, 1.8]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(ear, at + Vector3.UP * lift, 1)).is_empty():
			return WORLD
	return BEHIND


# --- étouffement et volumes -----------------------------------------------------------------------

## Étouffement des sons du monde : 0 = normal, 1 = très étouffé (filtre grave et volume un peu plus bas).
func set_muffle(amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	if is_equal_approx(amount, _muffle):
		return
	_muffle = amount
	var on := amount > 0.001
	AudioServer.set_bus_effect_enabled(_world_idx, 0, on)
	# Courbe exponentielle : la coupure descend vite au début, comme une oreille qui se ferme
	_filter.cutoff_hz = OPEN_HZ * pow(MUFFLED_HZ / OPEN_HZ, amount)
	_apply_volume()


## Volumes réglés dans les options. « Monde » et l'ambiance baissent un peu quand le son est étouffé.
func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(_world_idx, _db(Settings.sfx_volume) - 4.0 * _muffle)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(VOICE), _db(Settings.voice_volume))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(AMBIENCE), _db(Settings.ambience_volume) - 8.0 * _muffle)


func _db(v: float) -> float:
	return linear_to_db(maxf(v, 0.0001))


func muffle() -> float:
	return _muffle
