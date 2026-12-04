extends "res://scripts/abilities/ability.gd"
## Lance un objet qui explose : après un délai (Colis piégé) ou à l'impact (Canette pétillante,
## Gaz collant). L'explosion blesse les ennemis, soigne les alliés et/ou crée une zone.
## Avec data.charge_time > 0 (Charge étincelle de Mira) : le héros charge d'abord le tir (boule d'énergie
## au bout de l'arme, pas de tir pendant ce temps), puis le projectile part tout droit vers le réticule.

const Parcel := preload("res://scripts/abilities/parcel.gd")
const Palette := preload("res://scripts/core/palette.gd")
const Sfx := preload("res://scripts/core/sfx.gd")

var _charge := 0.0
var _orb: MeshInstance3D


func _on_activate() -> void:
	if data.charge_time > 0.0:
		_charge = data.charge_time
		_show_orb()
		return
	throw_object(data, hero)


func is_active() -> bool:
	return _charge > 0.0


func overrides_movement() -> bool:
	return false # on se déplace normalement pendant la charge


func blocks_fire() -> bool:
	return _charge > 0.0


func tick(delta: float) -> void:
	super.tick(delta)
	if _charge <= 0.0:
		return
	_charge -= delta
	if is_instance_valid(_orb):
		var k := 1.0 - _charge / data.charge_time
		_orb.global_position = hero.muzzle_position()
		_orb.scale = Vector3.ONE * lerpf(0.25, 1.0, k) * (1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.05))
	if _charge <= 0.0:
		_charge = 0.0
		_hide_orb()
		if hero.alive:
			throw_object(data, hero)
			if hero.model:
				hero.model.play_shot()
			Sfx.play_hero(hero, "rivet_shot", -1.0)


func cancel() -> void:
	_charge = 0.0
	_hide_orb()


func _show_orb() -> void:
	_orb = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	sphere.radial_segments = 12
	sphere.rings = 6
	_orb.mesh = sphere
	_orb.material_override = Palette.toon(data.object_color, true)
	_orb.top_level = true
	_orb.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hero.add_child(_orb)
	_orb.global_position = hero.muzzle_position()
	_orb.scale = Vector3.ONE * 0.25


func _hide_orb() -> void:
	if is_instance_valid(_orb):
		_orb.queue_free()
	_orb = null


static func throw_object(d: AbilityData, thrower: Node) -> void:
	var parcel := Parcel.new()
	parcel.data = d
	parcel.thrower = thrower
	var aim: Vector3 = thrower.rig.aim_direction() if thrower.rig else thrower.forward_flat()
	var spawn: Vector3 = thrower.global_position + Vector3.UP * (thrower.data.camera_height - 0.15) \
		+ thrower.forward_flat() * 0.6
	if d.throw_gravity <= 0.0 and thrower.rig:
		# Tir tendu : part du bout de l'arme et va droit sur le point visé au réticule
		spawn = thrower.muzzle_position()
		var origin: Vector3 = thrower.rig.aim_origin()
		var q := PhysicsRayQueryParameters3D.create(origin, origin + aim * d.throw_speed * d.fuse)
		q.collision_mask = 1 | 2
		q.exclude = [thrower.get_rid()]
		var hit: Dictionary = thrower.get_world_3d().direct_space_state.intersect_ray(q)
		var target: Vector3 = hit.position if not hit.is_empty() else q.to
		if target.distance_to(spawn) > 1.0:
			aim = (target - spawn).normalized()
	parcel.velocity = aim * d.throw_speed + Vector3.UP * d.throw_up
	parcel.set_meta("spawn_position", spawn)
	thrower.get_parent().add_child(parcel)
