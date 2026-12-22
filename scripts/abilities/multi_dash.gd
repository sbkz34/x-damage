extends "res://scripts/abilities/ability.gd"

const Fx := preload("res://scripts/world/fx.gd")
const Teams := preload("res://scripts/core/teams.gd")
## Série de dashes vers l'endroit visé ; chaque dash blesse une fois chaque ennemi traversé.
## Entre deux dashes, le héros reste suspendu un court instant et peut changer de direction en visant.

var _index := 0
var _phase_left := 0.0
var _in_gap := false
var _active := false
var _dir := Vector3.ZERO
var _hit: Array[Node] = []


func _on_activate() -> void:
	# Traverse les personnages (couche 2) pendant l'ultime, pas le décor.
	hero.collision_mask = hero.base_mask() & ~2 # traverse les personnages
	_active = true
	_index = 0
	_start_dash()


func is_active() -> bool:
	return _active


func physics_update(delta: float) -> void:
	if not _active:
		return
	_phase_left -= delta
	if _in_gap:
		hero.velocity = Vector3.ZERO
		if _phase_left <= 0.0:
			_start_dash()
		return
	hero.velocity = _dir * data.speed
	Fx.streak(hero.global_position + Vector3.UP * 0.9, hero.velocity, hero.data.color)
	_damage_contacts()
	if _phase_left <= 0.0:
		_index += 1
		if _index >= data.count:
			_active = false
			hero.collision_mask = hero.base_mask()
			hero.velocity = _dir * hero.data.move_speed
		else:
			_in_gap = true
			_phase_left = data.gap


func _start_dash() -> void:
	_in_gap = false
	_phase_left = data.duration
	_hit.clear()
	var aim: Vector3 = hero.rig.aim_direction() if hero.rig else hero.forward_flat()
	aim.y = 0.0
	_dir = aim.normalized() if aim.length() > 0.01 else hero.forward_flat()


func cancel() -> void:
	_active = false


func _damage_contacts() -> void:
	var center: Vector3 = hero.global_position + Vector3.UP * 0.9
	for node in hero.get_tree().get_nodes_in_group("damageable"):
		if node in _hit or not node.is_targetable() or not Teams.are_enemies(hero, node):
			continue
		if center.distance_to(node.aim_point()) <= data.radius:
			_hit.append(node)
			Fx.body_hit(node.aim_point(), _dir, Color(1.0, 0.85, 0.2), true)
			hero.deal_damage(node, data.damage, node.aim_point(), false, data.display_name)
