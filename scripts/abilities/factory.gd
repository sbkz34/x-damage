extends RefCounted
## Crée la brique d'aptitude correspondant à une fiche AbilityData.

const Dash := preload("res://scripts/abilities/dash.gd")
const Throwable := preload("res://scripts/abilities/throwable.gd")
const MultiDash := preload("res://scripts/abilities/multi_dash.gd")
const Barrier := preload("res://scripts/abilities/barrier.gd")
const Charge := preload("res://scripts/abilities/charge.gd")
const LeapSlam := preload("res://scripts/abilities/leap_slam.gd")
const Zone := preload("res://scripts/abilities/zone.gd")
const Buff := preload("res://scripts/abilities/buff.gd")
const ShieldAlly := preload("res://scripts/abilities/shield_ally.gd")
const Hook := preload("res://scripts/abilities/hook.gd")
const Wave := preload("res://scripts/abilities/wave.gd")
const Mark := preload("res://scripts/abilities/mark.gd")
const Spring := preload("res://scripts/abilities/spring.gd")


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
		AbilityData.Kind.BARRIER:
			ability = Barrier.new()
		AbilityData.Kind.CHARGE:
			ability = Charge.new()
		AbilityData.Kind.LEAP_SLAM:
			ability = LeapSlam.new()
		AbilityData.Kind.ZONE:
			ability = Zone.new()
		AbilityData.Kind.BUFF:
			ability = Buff.new()
		AbilityData.Kind.SHIELD_ALLY:
			ability = ShieldAlly.new()
		AbilityData.Kind.HOOK:
			ability = Hook.new()
		AbilityData.Kind.WAVE:
			ability = Wave.new()
		AbilityData.Kind.MARK:
			ability = Mark.new()
		AbilityData.Kind.SPRING:
			ability = Spring.new()
	ability.data = data
	ability.hero = hero
	return ability
