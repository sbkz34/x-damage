extends "res://scripts/abilities/ability.gd"
## Renforcement temporaire du héros (ultime de Zip) : vitesse, dégâts et munitions illimitées pendant
## data.duration secondes. Le héros garde le contrôle de ses déplacements.

var _left := 0.0


func _on_activate() -> void:
	_left = data.duration
	hero.start_buff(data.duration, data.speed_mult, data.damage_mult, data.infinite_ammo, data.lifesteal)
	if data.reveal:
		# Ultime de Mira : tous les ennemis repérés (visibles à travers les murs, dégâts subis +15 %)
		for h in hero.get_tree().get_nodes_in_group("heroes"):
			if h.team != hero.team and h.alive:
				h.mark(data.duration)


func tick(delta: float) -> void:
	super.tick(delta)
	_left = maxf(0.0, _left - delta)


func is_active() -> bool:
	return _left > 0.0


func overrides_movement() -> bool:
	return false


func cancel() -> void:
	_left = 0.0
	hero.end_buff()
