extends "res://scripts/abilities/ability.gd"
## Charge vers l'avant : blesse, repousse et étourdit brièvement chaque ennemi percuté.
## S'arrête net contre un mur.

const Teams := preload("res://scripts/core/teams.gd")

var _left := 0.0
var _dir := Vector3.ZERO
var _hit: Array[Node] = []


func _on_activate() -> void:
	_dir = hero.forward_flat()
	_left = data.duration
	_hit.clear()


func is_active() -> bool:
	return _left > 0.0


func cancel() -> void:
	_left = 0.0


func physics_update(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	hero.velocity = _dir * data.speed
	var center: Vector3 = hero.global_position + Vector3.UP * 0.9
	for node in hero.get_tree().get_nodes_in_group("damageable"):
		if node in _hit or not node.is_targetable() or not Teams.are_enemies(hero, node):
			continue
		if center.distance_to(node.aim_point()) <= data.radius:
			_hit.append(node)
			hero.deal_damage(node, data.damage, node.aim_point())
			if node.has_method("knockback"):
				node.knockback(_dir * data.knockback + Vector3.UP * 4.0)
				node.apply_stun(data.stun)
	# Contre un mur : fin de la charge
	if hero.is_on_wall() and _left < data.duration - 0.08:
		_left = 0.0
