extends Node3D
## Projectile (clou, brique, giclée de soda) : avance dans la physique avec un rayon par pas, sans
## corps physique. Affichage lissé par l'interpolation physique.
## - traverse le tireur, ses alliés et leurs murs, sauf s'il soigne (il s'arrête alors sur l'allié touché) ;
## - dégâts de zone optionnels autour de l'impact (brique de Brikk).

const Palette := preload("res://scripts/core/palette.gd")
const Teams := preload("res://scripts/core/teams.gd")
const Sfx := preload("res://scripts/core/sfx.gd")

static var _cache := {} ## couleur + taille -> [mesh, matériau], partagés entre projectiles

var velocity := Vector3.ZERO
var weapon: WeaponData
var shooter: Node ## héros qui a tiré : crédité des dégâts et des soins
var _lifetime := 1.5
var _exclude: Array[RID] = []


static func make(from: Vector3, vel: Vector3, w: WeaponData, owner_hero: Node) -> Node3D:
	var p: Node3D = (load("res://scripts/weapons/projectile.gd") as GDScript).new()
	p.velocity = vel
	p.weapon = w
	p.shooter = owner_hero
	p.set_meta("spawn_position", from)
	return p


func _ready() -> void:
	top_level = true
	_lifetime = weapon.projectile_lifetime
	var key := "%s/%.2f" % [weapon.projectile_color.to_html(), weapon.projectile_size]
	if not _cache.has(key):
		var mesh: Mesh
		if weapon.projectile_size >= 0.6:
			var brick := BoxMesh.new()
			brick.size = Vector3(0.34, 0.18, 0.24) # brique
			mesh = brick
		elif weapon.projectile_size > 0.3:
			var nail := BoxMesh.new()
			nail.size = Vector3(0.05, 0.05, weapon.projectile_size) # clou
			mesh = nail
		else:
			var sphere := SphereMesh.new() # giclée
			sphere.radius = weapon.projectile_size * 0.5
			sphere.height = weapon.projectile_size
			sphere.radial_segments = 8
			sphere.rings = 4
			mesh = sphere
		_cache[key] = [mesh, Palette.toon(weapon.projectile_color, true)]
	var mi := MeshInstance3D.new()
	mi.mesh = _cache[key][0]
	mi.material_override = _cache[key][1]
	add_child(mi)
	global_position = get_meta("spawn_position")
	if is_instance_valid(shooter):
		_exclude.append(shooter.get_rid())
		for h in get_tree().get_nodes_in_group("heroes"):
			if h != shooter and not Teams.are_enemies(shooter, h) and weapon.heal <= 0:
				_exclude.append(h.get_rid())
		for b in get_tree().get_nodes_in_group("barriers"):
			if b.team == shooter.team:
				_exclude.append(b.get_rid())
	_orient()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_lifetime -= delta
	if _lifetime <= 0.0:
		queue_free()
		return
	var from := global_position
	var to := from + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = _exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_impact(hit.collider, hit.position)
		queue_free()
		return
	global_position = to
	velocity.y -= weapon.projectile_gravity * delta
	_orient()


func _impact(collider: Object, at: Vector3) -> void:
	if not is_instance_valid(shooter):
		return
	if weapon.heal > 0 and collider.has_method("heal") and not Teams.are_enemies(shooter, collider):
		collider.heal(weapon.heal, shooter)
	elif collider.has_method("take_hit"):
		shooter.deal_damage(collider, weapon.damage, at)
	if weapon.splash_radius > 0.0:
		for node in get_tree().get_nodes_in_group("damageable"):
			if node == collider or not node.is_targetable() or not Teams.are_enemies(shooter, node):
				continue
			var dist := at.distance_to(node.aim_point())
			if dist <= weapon.splash_radius:
				var ratio := weapon.splash_ratio * (1.0 - 0.5 * dist / weapon.splash_radius)
				shooter.deal_damage(node, roundi(weapon.damage * ratio), node.aim_point())
	shooter.weapon.show_impact(at)
	if weapon.impact_sound != "":
		Sfx.play_3d(get_parent(), weapon.impact_sound, at, weapon.impact_volume_db)


func _orient() -> void:
	if velocity.length_squared() > 0.01:
		var up := Vector3.UP if absf(velocity.normalized().y) < 0.99 else Vector3.FORWARD
		look_at(global_position + velocity, up)
