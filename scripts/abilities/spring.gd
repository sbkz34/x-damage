extends "res://scripts/abilities/ability.gd"
## Ressort de foire (Mira) : bond vertical (data.speed m/s), avec un petit élan dans la direction du
## stick. Le héros garde le contrôle en l'air : idéal pour prendre de la hauteur.


func _on_activate() -> void:
	var push: Vector3 = hero.wish_direction() * 4.0 if hero.has_method("wish_direction") else Vector3.ZERO
	hero.velocity = Vector3(hero.velocity.x + push.x, data.speed, hero.velocity.z + push.z)


func overrides_movement() -> bool:
	return false
