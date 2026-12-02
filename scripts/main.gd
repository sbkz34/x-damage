extends Node3D
## Scène de la phase 0 : arène grise, héros de test, mannequins, HUD, mesures et options.

const Palette := preload("res://scripts/core/palette.gd")
const Arena := preload("res://scripts/world/arena.gd")
const Hero := preload("res://scripts/player/hero.gd")
const CameraRig := preload("res://scripts/player/camera_rig.gd")
const TargetDummy := preload("res://scripts/world/target_dummy.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const PerfOverlay := preload("res://scripts/ui/perf_overlay.gd")
const OptionsMenu := preload("res://scripts/ui/options_menu.gd")

var hero: Hero
var rig: CameraRig
var _sun: DirectionalLight3D


func _ready() -> void:
	_setup_environment()
	Arena.build(self)

	hero = Hero.new()
	hero.name = "Hero"
	hero.data = load("res://heroes/zip.tres")
	hero.position = Vector3(0, 0, 20)
	add_child(hero)
	rig = CameraRig.new()
	rig.name = "CameraRig"
	rig.target = hero
	add_child(rig)
	hero.rig = rig

	_add_dummy(Vector3(-3, 0, 0), 0.0)
	_add_dummy(Vector3(3, 0, 0), 0.0)
	_add_dummy(Vector3(0, 0, -6), 3.5) # mannequin mobile, pour le suivi de cible
	_add_dummy(Vector3(-18, 2.5, -15), 0.0) # sur la plateforme
	_add_dummy(Vector3(12, 0, 16), 2.0)

	var hud := Hud.new()
	hud.hero = hero
	add_child(hud)
	add_child(PerfOverlay.new())
	add_child(OptionsMenu.new())

	Settings.changed.connect(_on_settings_changed)
	_on_settings_changed()


func _unhandled_input(event: InputEvent) -> void:
	# Tests sur PC : la souris est capturée au premier clic.
	if event is InputEventMouseButton and event.pressed and not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_settings_changed() -> void:
	_sun.shadow_enabled = Settings.shadows


func _add_dummy(pos: Vector3, strafe: float) -> void:
	var dummy := TargetDummy.new()
	dummy.position = pos
	dummy.strafe_amplitude = strafe
	add_child(dummy)


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.72, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.95)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-55, -35, 0)
	_sun.light_energy = 1.1
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 40.0
	add_child(_sun)
