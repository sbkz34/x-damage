extends Node3D
## Objet lancé : vol en cloche, puis explosion. Selon la fiche de l'aptitude :
## - Colis piégé : se colle, clignote de plus en plus vite, explose (dégâts dégressifs, bloqués par les murs) ;
## - Canette pétillante : explose à l'impact et soigne les alliés proches ;
## - Gaz collant : explose à l'impact et laisse une zone qui ralentit les ennemis.

const Palette := preload("res://scripts/core/palette.gd")
const Teams := preload("res://scripts/core/teams.gd")
const ZoneArea := preload("res://scripts/world/zone_area.gd")
const Sfx := preload("res://scripts/core/sfx.gd")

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
	if data.icon == "parcel":
		var box := BoxMesh.new()
		box.size = Vector3(0.35, 0.28, 0.35)
		mesh.mesh = box
	else:
		var can := CylinderMesh.new()
		can.top_radius = 0.09
		can.bottom_radius = 0.09
		can.height = 0.26
		can.radial_segments = 10
		mesh.mesh = can
		mesh.rotation.x = PI / 2
	_mat = Palette.toon(data.object_color)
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
	query.collision_mask = 1 | 2 # décor et personnages
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit.position + hit.normal * 0.15
		if data.explode_on_impact:
			_explode()
			return
		_stuck = true
		return
	global_position = to
	velocity.y -= data.throw_gravity * delta


func _explode() -> void:
	Game.mark("explosion : " + data.display_name)
	var center := global_position
	if data.zone_duration > 0.0 and is_instance_valid(thrower):
		var z := ZoneArea.new()
		z.owner_hero = thrower
		z.radius = data.radius
		z.duration = data.zone_duration
		z.heal_per_second = 0.0
		z.slow = data.slow
		z.color = data.object_color
		get_parent().add_child(z)
		var ground := PhysicsRayQueryParameters3D.create(center, center + Vector3.DOWN * 6.0)
		ground.collision_mask = 1
		var g := get_world_3d().direct_space_state.intersect_ray(ground)
		z.global_position = g.position if not g.is_empty() else center
	if data.heal > 0 and is_instance_valid(thrower):
		for h in get_tree().get_nodes_in_group("heroes"):
			if h.alive and not Teams.are_enemies(thrower, h) and center.distance_to(h.aim_point()) <= data.radius:
				h.heal(data.heal, thrower)
	var space := get_world_3d().direct_space_state
	for node in get_tree().get_nodes_in_group("damageable"):
		if data.damage <= 0:
			break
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
		if data.knockback > 0.0 and node.has_method("knockback"):
			# Projection hors du souffle (Bulle-rebond)
			var away := point - center
			away.y = 0.0
			away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
			node.knockback(away * data.knockback + Vector3.UP * data.knockback * 0.45)
	_spawn_blast(center)
	if data.impact_sound != "":
		Sfx.play_3d(get_parent(), data.impact_sound, center, 0.0, 70.0)
	queue_free()


func _spawn_blast(at: Vector3) -> void:
	var blast := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	blast.mesh = sphere
	var mat := Palette.toon(Color(1.0, 0.6, 0.15) if data.damage > 0 else data.object_color, true)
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
