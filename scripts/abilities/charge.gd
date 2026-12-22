extends "res://scripts/abilities/ability.gd"
## Charge vers l'avant : blesse, repousse et étourdit brièvement chaque ennemi percuté.
## S'arrête net contre un mur.

const Fx := preload("res://scripts/world/fx.gd")
const Teams := preload("res://scripts/core/teams.gd")

var _left := 0.0
var _dir := Vector3.ZERO
var _hit: Array[Node] = []


func _on_activate() -> void:
	_dir = hero.forward_flat()
	if data.homing_deg > 0.0:
		_dir = _home(_dir)
	_left = data.duration
	_hit.clear()


## Guidage : vise l'ennemi visible le plus proche du réticule, dans le cône et à portée de la charge.
func _home(fwd: Vector3) -> Vector3:
	var reach: float = data.speed * data.duration + data.radius + 1.0
	var best := fwd
	var best_angle := deg_to_rad(data.homing_deg)
	var space: PhysicsDirectSpaceState3D = hero.get_world_3d().direct_space_state
	for node in hero.get_tree().get_nodes_in_group("damageable"):
		if not node.is_targetable() or not Teams.are_enemies(hero, node):
			continue
		var to: Vector3 = node.global_position - hero.global_position
		to.y = 0.0
		if to.length() > reach or to.length() < 0.3:
			continue
		var angle := fwd.angle_to(to.normalized())
		if angle > best_angle:
			continue
		var q := PhysicsRayQueryParameters3D.create(hero.aim_point(), node.aim_point())
		q.collision_mask = 1 | 4
		q.exclude = [hero.get_rid()]
		if not space.intersect_ray(q).is_empty():
			continue
		best_angle = angle
		best = to.normalized()
	return best


func is_active() -> bool:
	return _left > 0.0


func cancel() -> void:
	_left = 0.0


func physics_update(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	hero.velocity = _dir * data.speed
	Fx.streak(hero.global_position + Vector3.UP * 0.9, hero.velocity, hero.data.color)
	var center: Vector3 = hero.global_position + Vector3.UP * 0.9
	for node in hero.get_tree().get_nodes_in_group("damageable"):
		if node in _hit or not node.is_targetable() or not Teams.are_enemies(hero, node):
			continue
		if center.distance_to(node.aim_point()) <= data.radius:
			_hit.append(node)
			Fx.body_hit(node.aim_point(), _dir, Color(1.0, 0.6, 0.2), true)
			hero.deal_damage(node, data.damage, node.aim_point(), false, data.display_name)
			if node.has_method("knockback"):
				node.knockback(_dir * data.knockback + Vector3.UP * data.knock_up)
				node.apply_stun(data.stun)
			Fx.shockwave(node.global_position, 1.8, Color(1.0, 0.75, 0.35))
			hero.get_tree().call_group("camera_rig", "shake_from", node.global_position, 0.6, 12.0)
	# Contre un mur : fin de la charge
	if hero.is_on_wall() and _left < data.duration - 0.08:
		_left = 0.0
