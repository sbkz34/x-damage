extends "res://scripts/abilities/ability.gd"
## Bond vers l'endroit visé (14 m au plus), puis impact au sol : dégâts dégressifs, projection et
## étourdissement des ennemis dans la zone.

const Fx := preload("res://scripts/world/fx.gd")
const Sfx := preload("res://scripts/core/sfx.gd")
const Teams := preload("res://scripts/core/teams.gd")
const Palette := preload("res://scripts/core/palette.gd")
const MAX_DISTANCE := 14.0
const FLIGHT_TIME := 0.75
const GRAVITY := 20.0

var _active := false
var _t := 0.0


func _on_activate() -> void:
	var origin: Vector3 = hero.rig.aim_origin() if hero.rig else hero.global_position
	var dir: Vector3 = hero.rig.aim_direction() if hero.rig else hero.forward_flat()
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * MAX_DISTANCE)
	query.collision_mask = 1
	var hit: Dictionary = hero.get_world_3d().direct_space_state.intersect_ray(query)
	var landing: Vector3 = hit.position if not hit.is_empty() else origin + dir * MAX_DISTANCE
	var flat: Vector3 = landing - hero.global_position
	flat.y = 0.0
	if flat.length() > MAX_DISTANCE:
		flat = flat.normalized() * MAX_DISTANCE
	var dy: float = clampf(landing.y - hero.global_position.y, -2.0, 4.0)
	hero.velocity = Vector3(flat.x / FLIGHT_TIME, (dy + 0.5 * GRAVITY * FLIGHT_TIME * FLIGHT_TIME) / FLIGHT_TIME, flat.z / FLIGHT_TIME)
	_active = true
	_t = 0.0
	_pass_through(true)


func is_active() -> bool:
	return _active


func cancel() -> void:
	if _active:
		_active = false
		_pass_through(false)


## En vol, on traverse les personnages : effleurer un allié ne dévie plus le bond.
func _pass_through(on: bool) -> void:
	hero.collision_mask = hero.base_mask() & ~2 if on else hero.base_mask()


func physics_update(delta: float) -> void:
	if not _active:
		return
	_t += delta
	hero.velocity.y -= GRAVITY * delta
	if (_t > 0.15 and hero.is_on_floor()) or _t > 2.0:
		_active = false
		_pass_through(false)
		hero.velocity = Vector3.ZERO
		_slam()


func _slam() -> void:
	Game.mark("impact au sol")
	var center: Vector3 = hero.global_position
	for node in hero.get_tree().get_nodes_in_group("damageable"):
		if not node.is_targetable() or not Teams.are_enemies(hero, node):
			continue
		var p: Vector3 = node.global_position - center
		var dist := Vector2(p.x, p.z).length()
		if dist > data.radius or absf(p.y) > 3.0:
			continue
		var ratio := lerpf(1.0, data.min_damage_ratio, dist / data.radius)
		hero.deal_damage(node, roundi(data.damage * ratio), node.aim_point(), false, data.display_name)
		if node.has_method("knockback"):
			var out: Vector3 = Vector3(p.x, 0.0, p.z).normalized() if dist > 0.1 else hero.forward_flat()
			node.knockback(out * data.knockback * ratio + Vector3.UP * 6.0)
			node.apply_stun(data.stun)
	_shockwave(center)
	if data.impact_sound != "":
		Sfx.play_3d(hero.get_parent(), data.impact_sound, center, 0.0, 70.0)


func _shockwave(at: Vector3) -> void:
	Fx.explosion(at + Vector3.UP * 0.3, data.radius * 0.6, Color(1.0, 0.6, 0.2))
	Fx.shockwave(at, data.radius, Color(1.0, 0.7, 0.3))
	hero.get_tree().call_group("camera_rig", "shake_from", at, 1.0, data.radius * 4.0)
