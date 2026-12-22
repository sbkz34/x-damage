extends "res://scripts/abilities/ability.gd"
## Dash dans la direction du stick gauche (vers l'avant si le stick est au repos).

const Fx := preload("res://scripts/world/fx.gd")

var _dir := Vector3.ZERO
var _left := 0.0


func _on_activate() -> void:
	var wish: Vector3 = hero.wish_direction()
	_dir = wish.normalized() if wish.length() > 0.1 else hero.forward_flat()
	_left = data.duration


func physics_update(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	hero.velocity = _dir * data.speed
	Fx.streak(hero.global_position + Vector3.UP * 0.9, hero.velocity, hero.data.color)


func is_active() -> bool:
	return _left > 0.0


func cancel() -> void:
	_left = 0.0
