extends Node3D
## Colis piégé : vol en cloche, se colle à la première surface touchée, clignote de plus en plus vite
## puis explose (dégâts de zone dégressifs, bloqués par les murs).

const Palette := preload("res://scripts/core/palette.gd")
const Teams := preload("res://scripts/core/teams.gd")

var data: AbilityData
var thrower: Node
var velocity := Vector3.ZERO

var _fuse := 0.0
var _stuck := false
var _mat: StandardMaterial3D


func _ready() -> void:
	top_level = true
	_fuse = data.fuse
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.35, 0.28, 0.35)
	mesh.mesh = box
	_mat = Palette.toon(Color(0.78, 0.52, 0.28))
	_mat.emission_enabled = true
	_mat.emission = Color(1.0, 0.2, 0.2)
	mesh.material_override = _mat
	add_child(mesh)
	global_position = get_meta("spawn_position")
	reset_physics_interpolation()


func _process(_delta: float) -> void:
	var rate := lerpf(4.0, 16.0, 1.0 - _fuse / data.fuse)
	_mat.emission_energy_multiplier = 2.0 if fmod(Time.get_ticks_msec() / 1000.0 * rate, 1.0) < 0.5 else 0.0


func _physics_process(delta: float) -> void:
	_fuse -= delta
	if _fuse <= 0.0:
		_explode()
		return
	if _stuck:
		return
	var from := global_position
	var to := from + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(from, to)
	if is_instance_valid(thrower):
		query.exclude = [thrower.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit.position + hit.normal * 0.15
		_stuck = true
		return
	global_position = to
	velocity.y -= data.throw_gravity * delta


func _explode() -> void:
	Game.mark("explosion du colis")
	var center := global_position
	var space := get_world_3d().direct_space_state
	for node in get_tree().get_nodes_in_group("damageable"):
		if not node.is_targetable() or not Teams.are_enemies(thrower, node):
			continue
		var point: Vector3 = node.aim_point()
		var dist := center.distance_to(point)
		if dist > data.radius:
			continue
		var query := PhysicsRayQueryParameters3D.create(center, point)
		query.collision_mask = 1 # seuls les murs protègent de l'explosion
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			continue # protégé par un mur
		var ratio := lerpf(1.0, data.min_damage_ratio, dist / data.radius)
		if is_instance_valid(thrower):
			thrower.deal_damage(node, roundi(data.damage * ratio), point)
	_spawn_blast(center)
	queue_free()


func _spawn_blast(at: Vector3) -> void:
	var blast := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	blast.mesh = sphere
	var mat := Palette.toon(Color(1.0, 0.6, 0.15), true)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.7
	blast.material_override = mat
	blast.top_level = true
	blast.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_parent().add_child(blast)
	blast.global_position = at
	blast.scale = Vector3.ONE * 0.3
	var tween := blast.create_tween()
	tween.set_parallel(true)
	tween.tween_property(blast, "scale", Vector3.ONE * data.radius, 0.22)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tween.chain().tween_callback(blast.queue_free)
