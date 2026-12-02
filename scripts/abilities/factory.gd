extends RefCounted
## Crée la brique d'aptitude correspondant à une fiche AbilityData.

const Dash := preload("res://scripts/abilities/dash.gd")
const Throwable := preload("res://scripts/abilities/throwable.gd")
const MultiDash := preload("res://scripts/abilities/multi_dash.gd")


static func create(data: AbilityData, hero: Node) -> RefCounted:
	if data == null:
		return null
	var ability: RefCounted
	match data.kind:
		AbilityData.Kind.DASH:
			ability = Dash.new()
		AbilityData.Kind.THROWABLE:
			ability = Throwable.new()
		AbilityData.Kind.MULTI_DASH:
			ability = MultiDash.new()
	ability.data = data
	ability.hero = hero
	return ability
