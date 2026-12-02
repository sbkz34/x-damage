extends Node3D
## Projectile rapide (clou) : avance dans la physique avec un rayon par pas, sans corps physique.
## Affichage lissé par l'interpolation physique.

const Palette := preload("res://scripts/core/palette.gd")
const Teams := preload("res://scripts/core/teams.gd")

static var _mesh: Mesh
static var _material: Material

var velocity := Vector3.ZERO
var gravity := 0.0
var damage := 0
var lifetime := 1.5
var shooter: Node ## héros qui a tiré : crédité des dégâts
var _exclude: Array[RID] = [] ## le tireur et ses alliés : les projectiles les traversent


static func make(from: Vector3, vel: Vector3, dmg: int, grav: float, life: float, owner_hero: Node) -> Node3D:
	var p: Node3D = (load("res://scripts/weapons/projectile.gd") as GDScript).new()
	p.velocity = vel
	p.damage = dmg
	p.gravity = grav
	p.lifetime = life
	p.shooter = owner_hero
	p.set_meta("spawn_position", from)
	return p


func _ready() -> void:
	top_level = true
	if _mesh == null:
		var box := BoxMesh.new()
		box.size = Vector3(0.05, 0.05, 0.45)
		_mesh = box
		_material = Palette.toon(Palette.FLASH, true)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.material_override = _material
	add_child(mi)
	global_position = get_meta("spawn_position")
	if is_instance_valid(shooter):
		for h in get_tree().get_nodes_in_group("heroes"):
			if h == shooter or not Teams.are_enemies(shooter, h):
				_exclude.append(h.get_rid())
	_orient()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	var from := global_position
	var to := from + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = _exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit.collider
		if collider.has_method("take_hit") and is_instance_valid(shooter):
			shooter.deal_damage(collider, damage, hit.position)
		if is_instance_valid(shooter):
			shooter.weapon.show_impact(hit.position)
		queue_free()
		return
	global_position = to
	velocity.y -= gravity * delta
	_orient()


func _orient() -> void:
	if velocity.length_squared() > 0.01:
		var up := Vector3.UP if absf(velocity.normalized().y) < 0.99 else Vector3.FORWARD
		look_at(global_position + velocity, up)
