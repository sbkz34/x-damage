extends Node
## Combos d'équipe : quand deux héros précis jouent dans la même équipe, l'un (`star`) gagne une
## troisième aptitude (R3), et l'autre (`anchor`) charge son ultime une fois et demie plus vite.
## Recalculés à chaque changement de héros. Les bots s'en servent aussi.

signal activated(team: int, combo: Dictionary)

const LIST := [
	{id = "canon", name = "Boulet de canon", star = "gong", anchor = "bosco",
		desc = "Bosco catapulte Gong : bond vers l'endroit visé, 45 dégâts à l'impact.",
		fields = {icon = "leap", kind = 5, cooldown = 14.0, damage = 45, radius = 3.2, min_damage_ratio = 0.6, knockback = 5.0, stun = 0.3, sound = "charge", impact_sound = "slam"}},
	{id = "soda", name = "Soda turbo", star = "zip", anchor = "doc_fizz",
		desc = "Une canette de Doc Fizz : +30 % de vitesse et munitions illimitées pendant 4 s.",
		fields = {icon = "can", kind = 7, cooldown = 16.0, duration = 4.0, speed_mult = 1.3, infinite_ammo = true, sound = "fountain"}},
	{id = "bulle", name = "Armure de savon", star = "brikk", anchor = "bulle",
		desc = "Bulle enrobe Brikk : +150 de bouclier et +20 % de vitesse pendant 4 s.",
		fields = {icon = "bubble", kind = 7, cooldown = 15.0, duration = 4.0, speed_mult = 1.2, bonus_shield = 150, bonus_shield_hold = 4.0, sound = "barrier_up"}},
	{id = "vigie", name = "Vigie", star = "bosco", anchor = "mira",
		desc = "Mira guide Bosco : ennemis visibles à travers les murs et +15 % de dégâts reçus pendant 4 s.",
		fields = {icon = "scope", kind = 7, cooldown = 22.0, duration = 4.0, reveal = true, sound = "dart_throw"}},
	{id = "mousse", name = "Bain moussant", star = "doc_fizz", anchor = "bulle",
		desc = "Zone de mousse aux pieds de Doc Fizz : 30 PV/s pour l'équipe et ennemis ralentis de 30 % pendant 4 s.",
		fields = {icon = "fountain", kind = 6, cooldown = 18.0, radius = 4.5, heal = 30, slow = 0.3, zone_duration = 4.0, placed_on_self = true, object_color = Color(0.6, 0.9, 1.0), sound = "splash"}},
	{id = "colis", name = "Livraison surprise", star = "bulle", anchor = "zip",
		desc = "Zip confie un colis à Bulle : explosion de mousse qui rend 60 PV aux alliés touchés.",
		fields = {icon = "parcel", kind = 1, cooldown = 12.0, heal = 60, radius = 4.0, throw_speed = 20.0, throw_up = 3.0, fuse = 1.2, explode_on_impact = true, object_color = Color(0.45, 0.95, 0.7), sound = "throw", impact_sound = "bubble_pop"}},
]
const ANCHOR_CHARGE := 1.5

var heroes: Array = []
var _active := {} ## "équipe:combo" -> vrai


static func id_of(data: HeroData) -> String:
	return data.resource_path.get_file().get_basename()


static func ability_for(combo: Dictionary) -> AbilityData:
	var d := AbilityData.new()
	d.display_name = combo.name
	d.description = combo.desc
	for k in combo.fields:
		d.set(k, combo.fields[k])
	return d


## Combos possibles dans une liste d'identifiants de héros.
static func in_team(ids: Array) -> Array:
	return LIST.filter(func(c: Dictionary) -> bool: return c.star in ids and c.anchor in ids)


func setup(all: Array) -> void:
	heroes = all
	for h in heroes:
		h.hero_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var now := {}
	for team in 2:
		var mates := heroes.filter(func(h: Node) -> bool: return h.team == team)
		var combos := in_team(mates.map(func(h: Node) -> String: return id_of(h.data)))
		for h in mates:
			var id := id_of(h.data)
			var mine := combos.filter(func(c: Dictionary) -> bool: return c.star == id)
			h.set_combo(mine[0] if not mine.is_empty() else {})
			h.ult_passive_mult = ANCHOR_CHARGE if combos.any(func(c: Dictionary) -> bool: return c.anchor == id) else 1.0
		for c in combos:
			var key := "%d:%s" % [team, c.id]
			now[key] = true
			if not _active.has(key):
				activated.emit(team, c)
	_active = now


func active_for(team: int) -> Array:
	return LIST.filter(func(c: Dictionary) -> bool: return _active.has("%d:%s" % [team, c.id]))
