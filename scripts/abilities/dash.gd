extends "res://scripts/abilities/ability.gd"
## Dash dans la direction du stick gauche (vers l'avant si le stick est au repos).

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


func is_active() -> bool:
	return _left > 0.0


func cancel() -> void:
	_left = 0.0
