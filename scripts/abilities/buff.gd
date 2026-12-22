extends "res://scripts/abilities/ability.gd"
## Renforcement temporaire du héros (ultime de Zip) : vitesse, dégâts et munitions illimitées pendant
## data.duration secondes. Le héros garde le contrôle de ses déplacements.

var _left := 0.0


func _on_activate() -> void:
	_left = data.duration
	if _changes_hero():
		hero.start_buff(data.duration, data.speed_mult, data.damage_mult, data.infinite_ammo, data.lifesteal)
	if data.reveal:
		# Ultime de Mira : tous les ennemis repérés (visibles à travers les murs, dégâts subis +15 %)
		for h in hero.get_tree().get_nodes_in_group("heroes"):
			if h.team != hero.team and h.alive:
				h.mark(data.duration)


## Vrai si le renfort modifie le héros lui-même (faux pour une simple révélation des ennemis).
func _changes_hero() -> bool:
	return data.speed_mult != 1.0 or data.damage_mult != 1.0 or data.infinite_ammo or data.lifesteal > 0.0


## Un renfort de combo ne se lance pas pendant un ultime : il l'écraserait par un effet plus faible.
func ready_to_use() -> bool:
	if hero.abilities.get(&"ability_3") == self and _changes_hero() and hero.buff_left() > 0.0:
		return false
	return super.ready_to_use()


func tick(delta: float) -> void:
	super.tick(delta)
	_left = maxf(0.0, _left - delta)


func is_active() -> bool:
	return _left > 0.0


func overrides_movement() -> bool:
	return false


func cancel() -> void:
	_left = 0.0
	if _changes_hero():
		hero.end_buff()
