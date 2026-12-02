extends RefCounted
## Brique d'aptitude de base. Les briques concrètes (dash, lancer, multi-dash) en héritent.

var data: AbilityData
var hero: Node
var cooldown_left := 0.0


func tick(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)


func ready_to_use() -> bool:
	return cooldown_left <= 0.0 and not is_active()


func activate() -> void:
	cooldown_left = data.cooldown
	_on_activate()


## Appelée à chaque pas de physique, avant le déplacement du héros.
func physics_update(_delta: float) -> void:
	pass


func is_active() -> bool:
	return false


## Tant que c'est vrai, l'aptitude pilote la vitesse du héros à la place des contrôles.
func overrides_movement() -> bool:
	return is_active()


## Interrompt l'aptitude (mort du héros).
func cancel() -> void:
	pass


func _on_activate() -> void:
	pass
