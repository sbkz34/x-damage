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
var _spark := false ## Charge étincelle (Mira) : boule d'énergie avec traînée
var _core: MeshInstance3D


func _ready() -> void:
	top_level = true
	_fuse = data.fuse
	var mesh := MeshInstance3D.new()
	_spark = data.icon == "spark"
	if _spark:
		_build_spark()
		global_position = get_meta("spawn_position")
		reset_physics_interpolation()
		return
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


func _build_spark() -> void:
	# Boule lumineuse (noyau blanc, halo coloré) et traînée étirée derrière elle
	_core = MeshInstance3D.new()
	var core := SphereMesh.new()
	core.radius = 0.12
	core.height = 0.24
	core.radial_segments = 10
	core.rings = 5
	_core.mesh = core
	_core.material_override = Palette.toon(Color(1, 1, 1), true)
	add_child(_core)
	var halo := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.3
	hs.height = 0.6
	hs.radial_segments = 12
	hs.rings = 6
	halo.mesh = hs
	_mat = Palette.toon(data.object_color, true)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color.a = 0.55
	halo.material_override = _mat
	add_child(halo)
	var trail := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.0
	cyl.height = 2.4
	cyl.radial_segments = 8
	cyl.rings = 1
	trail.mesh = cyl
	var tm := Palette.toon(data.object_color, true)
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.albedo_color.a = 0.4
	trail.material_override = tm
	trail.rotation.x = -PI / 2 # le long de -Z, derrière la boule
	trail.position.z = 1.2
	add_child(trail)
	if velocity.length() > 0.1:
		look_at_from_position(get_meta("spawn_position"), get_meta("spawn_position") + velocity,
			Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.RIGHT)


func _process(_delta: float) -> void:
	if _spark:
		_core.scale = Vector3.ONE * (1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.06))
		return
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
		query.exclude = _exclude()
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


## Le lanceur, et pour un tir tendu ses alliés aussi (le tir les traverse).
func _exclude() -> Array[RID]:
	var list: Array[RID] = [thrower.get_rid()]
	if _spark:
		for h in get_tree().get_nodes_in_group("heroes"):
			if h != thrower and not Teams.are_enemies(thrower, h):
				list.append(h.get_rid())
	return list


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
			thrower.deal_damage(node, roundi(data.damage * ratio), point, false, data.display_name)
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
	var mat := Palette.toon(Color(1.0, 0.6, 0.15) if data.damage > 0 and not _spark else data.object_color, true)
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
	if _spark:
		_spark_flash(at)


## Charge étincelle : flash blanc au centre et anneau électrique qui s'élargit au ras du sol.
func _spark_flash(at: Vector3) -> void:
	var flash := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	flash.mesh = sphere
	var fm := Palette.toon(Color(1, 1, 1), true)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.material_override = fm
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 6
	ring.mesh = torus
	var rm := Palette.toon(data.object_color.lightened(0.3), true)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rm
	for n in [flash, ring]:
		n.top_level = true
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		get_parent().add_child(n)
		n.global_position = at
	flash.scale = Vector3.ONE * data.radius * 0.45
	ring.scale = Vector3.ONE * 0.5
	var tw := flash.create_tween().set_parallel(true)
	tw.tween_property(fm, "albedo_color:a", 0.0, 0.14)
	tw.tween_property(flash, "scale", Vector3.ONE * data.radius * 0.6, 0.14)
	tw.chain().tween_callback(flash.queue_free)
	var tr := ring.create_tween().set_parallel(true)
	tr.tween_property(ring, "scale", Vector3(data.radius, 1.0, data.radius), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tr.tween_property(rm, "albedo_color:a", 0.0, 0.35)
	tr.chain().tween_callback(ring.queue_free)
