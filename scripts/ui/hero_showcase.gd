extends SubViewportContainer
## Vitrine 3D d'un héros (menu principal, choix du héros) : le héros sur un podium éclairé, dans son
## propre monde 3D, qui tourne lentement sur lui-même. show_hero(id) change de héros avec un petit
## effet (mains levées et lueur de son ultime) ; dance() le fait danser.
## Le héros affiché est retiré des groupes du jeu : en partie, les bots et les modes l'ignorent.

const HeroScript := preload("res://scripts/player/hero.gd")
const Teams := preload("res://scripts/core/teams.gd")

class Idle extends Node:
	func get_move() -> Vector2: return Vector2.ZERO
	func is_fire_held() -> bool: return false

var turn_speed := 0.35 ## rotation du héros (rad/s)
var camera_height := 1.05
var camera_distance := 6.4
var accent := Color(1.0, 0.8, 0.0)

var _viewport: SubViewport
var _world: Node3D
var _hero: Node3D
var _id := ""
var _yaw := 0.4
var _cam: Camera3D
var _ring_mat: StandardMaterial3D
var _spot: SpotLight3D


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	_world = Node3D.new()
	_viewport.add_child(_world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.72, 0.95)
	env.environment.ambient_light_energy = 0.55
	_world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 35, 0)
	sun.light_energy = 0.9
	_world.add_child(sun)
	var back := DirectionalLight3D.new()
	back.rotation_degrees = Vector3(-20, 200, 0)
	back.light_color = Color(0.6, 0.7, 1.0)
	back.light_energy = 0.5
	_world.add_child(back)
	_spot = SpotLight3D.new()
	_spot.position = Vector3(0, 5.5, 1.5)
	_spot.rotation_degrees = Vector3(-75, 0, 0)
	_spot.spot_range = 9.0
	_spot.spot_angle = 26.0
	_spot.light_energy = 3.0
	_world.add_child(_spot)
	# Podium : disque sombre, liseré lumineux, sol invisible pour la physique du héros
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.25
	cyl.bottom_radius = 1.35
	cyl.height = 0.2
	cyl.radial_segments = 40
	disc.mesh = cyl
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.12, 0.11, 0.18)
	dm.roughness = 0.6
	disc.material_override = dm
	disc.position.y = -0.1
	_world.add_child(disc)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.26
	torus.outer_radius = 1.34
	torus.rings = 48
	torus.ring_segments = 6
	ring.mesh = torus
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = accent
	ring.material_override = _ring_mat
	ring.scale = Vector3(1, 0.4, 1)
	_world.add_child(ring)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 1, 6)
	shape.shape = box
	shape.position.y = -0.5
	floor.add_child(shape)
	_world.add_child(floor)
	_cam = Camera3D.new()
	_cam.fov = 32.0
	_world.add_child(_cam)
	_place_camera()


func _place_camera() -> void:
	var h: float = _hero.data.body_height * _hero.data.model_scale if _hero else 1.8
	_cam.position = Vector3(0, camera_height * h / 1.8 + 0.15, camera_distance * maxf(h / 1.8, 0.9))
	_cam.look_at(Vector3(0, h * 0.5, 0))


## Affiche le héros `id` (heroes/<id>.tres).
func show_hero(id: String, flourish := true) -> void:
	if id == _id:
		return
	_id = id
	if _hero:
		_hero.queue_free()
	var h = HeroScript.new()
	h.data = load("res://heroes/%s.tres" % id)
	var c := Idle.new()
	h.controller = c
	h.add_child(c)
	h.studio = true
	h.profile_skin = true # le héros porte la tenue choisie par le joueur
	_world.add_child(h)
	for g in ["heroes", "damageable", "aim_targets"]:
		h.remove_from_group(g)
	h.position = Vector3(0, 0.02, 0)
	h.model.set_outline_color(Teams.SELF_OUTLINE)
	_hero = h
	_ring_mat.albedo_color = h.data.color
	_spot.light_color = h.data.color.lerp(Color.WHITE, 0.6)
	_place_camera()
	if flourish:
		h.model.play_power()
		h.ult_fx.start(1.4, false)


## Essayer une tenue sur le héros présenté (écran de progression).
func preview_skin(skin: String) -> void:
	if _hero and _hero.model:
		_hero.model.apply_skin(Profile.SKINS[skin])


func dance(on := true) -> void:
	if _hero:
		_hero.model.play_dance(on)


func _process(delta: float) -> void:
	if _hero == null:
		return
	_yaw += turn_speed * delta
	# Le héros regarde la caméra (vers +z) en se balançant de ±50°
	_hero.rotation.y = PI + sin(_yaw) * 0.9
