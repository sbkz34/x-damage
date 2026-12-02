extends StaticBody3D
## Mur destructible (Brikk) : bloque les tirs ennemis, laisse passer les tirs alliés et les personnages.
## Couche de collision 4 : seuls les rayons des armes et des projectiles la rencontrent.

const Palette := preload("res://scripts/core/palette.gd")
const Teams := preload("res://scripts/core/teams.gd")
const Sfx := preload("res://scripts/core/sfx.gd")
const LAYER_BARRIER := 4

var team := 0
var max_hp := 600
var hp := 600
var lifetime := 8.0
var size := Vector3(4.0, 2.5, 0.35)

var _mat: StandardMaterial3D
var _flash := 0.0


func _ready() -> void:
	collision_layer = LAYER_BARRIER
	collision_mask = 0
	add_to_group("barriers")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.position.y = size.y * 0.5
	_mat = Palette.toon(Teams.color_for(team, Game.player_team), true)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color.a = 0.35
	mesh.material_override = _mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	# Cadre opaque, pour bien lire les bords du mur
	for y in [0.06, size.y - 0.06]:
		var bar := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(size.x, 0.12, size.z + 0.04)
		bar.mesh = b
		bar.position.y = y
		bar.material_override = Palette.toon(Color(0.78, 0.4, 0.2))
		add_child(bar)


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
	_mat.albedo_color.a = 0.25 + 0.2 * float(hp) / max_hp + _flash * 3.0


func is_targetable() -> bool:
	return hp > 0


func take_hit(amount: int, _at: Vector3, _attacker: Node = null) -> bool:
	hp -= amount
	_flash = 0.08
	if hp <= 0:
		Game.mark("mur détruit")
		Sfx.play_3d(get_parent(), "barrier_break", global_position + Vector3.UP, 0.0, 60.0)
		queue_free()
		return true
	return false
