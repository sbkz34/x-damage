extends AnimatableBody3D
## Mannequin d'entraînement : encaisse les tirs, clignote, affiche les dégâts, réapparaît.

const Palette := preload("res://scripts/core/palette.gd")

const MAX_HP := 200
const LAYER_CHARACTERS := 2 ## couche 2 : personnages (couche 1 : décor)
const FLASH_TIME := 0.08
const RESPAWN_TIME := 1.5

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

	_mesh = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.4
	mesh.height = 1.8
	_mesh.mesh = mesh
	_mesh.position.y = 0.9
	_mat = Palette.toon(Palette.ENEMY)
	_mat.emission_enabled = true
	_mat.emission = Color.WHITE
	_mat.emission_energy_multiplier = 0.0
	_mesh.material_override = _mat
	add_child(_mesh)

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
	if _respawn > 0.0:
		_respawn -= delta
		if _respawn <= 0.0:
			hp = MAX_HP
			_mesh.visible = true
			collision_layer = LAYER_CHARACTERS
			_update_label()


## Interface « cible » lue par l'aide à la visée.
func is_targetable() -> bool:
	return hp > 0


func aim_point() -> Vector3:
	return get_global_transform_interpolated().origin + Vector3.UP * 1.1


## Retourne true si ce tir élimine le mannequin.
func take_hit(damage: int, at: Vector3, _attacker: Node = null) -> bool:
	if hp <= 0:
		return false
	hp -= damage
	_flash = FLASH_TIME
	if hp <= 0:
		hp = 0
		_mesh.visible = false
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
