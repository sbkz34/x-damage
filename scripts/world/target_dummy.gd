extends AnimatableBody3D
## Mannequin d'entraînement : encaisse les tirs, clignote, affiche les dégâts, réapparaît.
## Il a une vraie tête (sphère) entourée d'un cercle de cible, pour s'entraîner aux tirs à la tête :
## le cercle s'allume en jaune quand un tir passe par la tête.

const Palette := preload("res://scripts/core/palette.gd")

const MAX_HP := 200
const LAYER_CHARACTERS := 2 ## couche 2 : personnages (couche 1 : décor)
const FLASH_TIME := 0.08
const RESPAWN_TIME := 1.5
const HEAD_Y := 1.58 ## centre de la tête
const HEAD_RADIUS := 0.24
const HeadZone := preload("res://scripts/weapons/head_zone.gd")

static var _ring_tex: ImageTexture

var strafe_amplitude := 0.0 ## mètres de chaque côté (0 = immobile)
var strafe_speed := 1.6

var hp := MAX_HP
var _origin := Vector3.ZERO
var _t := 0.0
var _flash := 0.0
var _respawn := 0.0
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _hp_label: Label3D
var _parts: Node3D
var _ring_mat: StandardMaterial3D
var _ring_flash := 0.0


func _ready() -> void:
	collision_layer = LAYER_CHARACTERS
	add_to_group("aim_targets")
	add_to_group("damageable")
	_origin = position
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)

	_mat = Palette.toon(Palette.ENEMY)
	_mat.emission_enabled = true
	_mat.emission = Color.WHITE
	_mat.emission_energy_multiplier = 0.0
	# Corps (capsule), cou et tête (sphère) : tout clignote ensemble quand on touche
	_parts = Node3D.new()
	add_child(_parts)
	_mesh = MeshInstance3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.38
	body.height = 1.36
	_mesh.mesh = body
	_mesh.position.y = 0.68
	_mesh.material_override = _mat
	_parts.add_child(_mesh)
	var neck := MeshInstance3D.new()
	var nm := CylinderMesh.new()
	nm.top_radius = 0.09
	nm.bottom_radius = 0.12
	nm.height = 0.14
	neck.mesh = nm
	neck.position.y = 1.36
	neck.material_override = _mat
	_parts.add_child(neck)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = HEAD_RADIUS
	hm.height = HEAD_RADIUS * 2.0
	hm.radial_segments = 16
	hm.rings = 8
	head.mesh = hm
	head.position.y = HEAD_Y
	head.material_override = _mat
	_parts.add_child(head)
	# Cercle de cible autour de la tête, toujours face à la caméra
	var ring := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	ring.mesh = quad
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_ring_mat.albedo_texture = _ring_texture()
	_ring_mat.albedo_color = Color(1, 1, 1, 0.9)
	ring.material_override = _ring_mat
	ring.position.y = HEAD_Y
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parts.add_child(ring)

	_hp_label = Label3D.new()
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.position.y = 2.15
	_hp_label.font_size = 48
	_hp_label.pixel_size = 0.005
	_hp_label.outline_size = 12
	_hp_label.no_depth_test = true
	add_child(_hp_label)
	_update_label()


func _physics_process(delta: float) -> void:
	if strafe_amplitude > 0.0:
		_t += delta
		position = _origin + Vector3(sin(_t * strafe_speed) * strafe_amplitude, 0.0, 0.0)


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		_mat.emission_energy_multiplier = 2.5 * _flash / FLASH_TIME
	if _ring_flash > 0.0:
		_ring_flash = maxf(0.0, _ring_flash - delta)
		_ring_mat.albedo_color = Color(1, 1, 1, 0.9).lerp(Color(1.0, 0.85, 0.1), _ring_flash / 0.3)
	if _respawn > 0.0:
		_respawn -= delta
		if _respawn <= 0.0:
			hp = MAX_HP
			_parts.visible = true
			collision_layer = LAYER_CHARACTERS
			_update_label()


## Interface « cible » lue par l'aide à la visée.
func is_targetable() -> bool:
	return hp > 0


func aim_point() -> Vector3:
	return get_global_transform_interpolated().origin + Vector3.UP * 1.1


func head_point() -> Vector3:
	return get_global_transform_interpolated().origin + Vector3.UP * HEAD_Y


func is_head_hit(at: Vector3, dir: Vector3) -> bool:
	var head := HeadZone.line_hits(at, dir, global_position + Vector3.UP * HEAD_Y, HEAD_RADIUS + 0.02)
	if head:
		_ring_flash = 0.3
	return head


## Texture du cercle de cible : deux anneaux et quatre repères (générée une fois).
static func _ring_texture() -> ImageTexture:
	if _ring_tex:
		return _ring_tex
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) * 0.5
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c) / (n * 0.5) # 0 au centre, 1 au bord
			var a := 0.0
			a = maxf(a, 1.0 - absf(d - 0.86) / 0.06) # anneau extérieur
			a = maxf(a, 0.7 * (1.0 - absf(d - 0.68) / 0.03)) # anneau intérieur fin
			var px := absf(x + 0.5 - c.x) / (n * 0.5)
			var py := absf(y + 0.5 - c.y) / (n * 0.5)
			if d > 0.74 and d < 1.0 and (px < 0.035 or py < 0.035):
				a = 1.0 # repères en croix
			a = clampf(a, 0.0, 1.0)
			var black := clampf(1.0 - absf(d - 0.86) / 0.1, 0.0, 1.0) * 0.5
			img.set_pixel(x, y, Color(1, 1, 1, a).lerp(Color(0, 0, 0, maxf(a, black)), black * (1.0 - a)))
	_ring_tex = ImageTexture.create_from_image(img)
	return _ring_tex


## Retourne true si ce tir élimine le mannequin.
func take_hit(damage: int, at: Vector3, _attacker: Node = null) -> bool:
	if hp <= 0:
		return false
	hp -= damage
	_flash = FLASH_TIME
	if hp <= 0:
		hp = 0
		_parts.visible = false
		collision_layer = 0
		_respawn = RESPAWN_TIME
		_update_label()
		return true
	_update_label()
	return false


func aim_label_name() -> String:
	return "Mannequin"


func _update_label() -> void:
	_hp_label.text = "Éliminé" if hp <= 0 else "%d / %d" % [hp, MAX_HP]


func _spawn_damage_number(damage: int, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = str(damage)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 64
	label.pixel_size = 0.005
	label.outline_size = 14
	label.modulate = Palette.FLASH
	label.no_depth_test = true
	label.top_level = true
	label.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(label)
	label.global_position = at + Vector3(randf_range(-0.2, 0.2), 0.2, 0.0)
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "global_position", label.global_position + Vector3.UP * 0.6, 0.5)
	tween.tween_property(label, "modulate:a", 0.0, 0.5)
	tween.chain().tween_callback(label.queue_free)
