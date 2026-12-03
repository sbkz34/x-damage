extends "res://scripts/abilities/ability.gd"
## Zone de soin ou de ralentissement : posée aux pieds du héros (Fontaine géante), ou lancée dans un
## objet qui la crée à l'impact (Gaz collant). Le lancer réutilise l'objet du Colis piégé.

const ZoneArea := preload("res://scripts/world/zone_area.gd")
const Throwable := preload("res://scripts/abilities/throwable.gd")


func _on_activate() -> void:
	if data.placed_on_self:
		spawn_zone(data, hero, hero.global_position)
	else:
		Throwable.throw_object(data, hero)


static func spawn_zone(d: AbilityData, owner_hero: Node, at: Vector3) -> void:
	var z := ZoneArea.new()
	z.owner_hero = owner_hero
	z.radius = d.radius
	z.duration = d.zone_duration
	z.heal_per_second = d.heal
	z.slow = d.slow
	z.shield_per_second = d.shield_rate
	z.shield_cap = d.bonus_shield
	z.dome = d.dome
	z.color = d.object_color
	if d.placed_on_self:
		z.follow = owner_hero
	owner_hero.get_parent().add_child(z)
	z.global_position = at
