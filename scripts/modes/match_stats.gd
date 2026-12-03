extends Node
## Statistiques de la partie, par héros : éliminations, morts, assistances, dégâts infligés,
## soins prodigués, temps passé sur le point. Servent au tableau des scores et à l'écran de fin.

const Teams := preload("res://scripts/core/teams.gd")

var mode: Node
var lines := {} ## héros -> {kills, deaths, assists, damage, healing, point_time}


func setup(the_mode: Node) -> void:
	mode = the_mode
	for h in mode.heroes:
		lines[h] = {kills = 0, deaths = 0, assists = 0, damage = 0, healing = 0, point_time = 0.0}
		h.died.connect(_on_died)
		h.damage_dealt.connect(func(_target: Node, amount: int) -> void: lines[h].damage += amount)
		h.heal_confirmed.connect(func(_target: Node, amount: int) -> void: lines[h].healing += amount)


func _on_died(victim: Node, killer: Node) -> void:
	lines[victim].deaths += 1
	if killer and killer != victim and lines.has(killer):
		lines[killer].kills += 1
	for h in lines:
		if h != killer and h != victim and Teams.are_enemies(h, victim) and victim.assisted_by(h, killer):
			lines[h].assists += 1


func _physics_process(delta: float) -> void:
	if mode.phase != mode.Phase.PLAYING:
		return
	for h in lines:
		if h.alive:
			var flat: Vector3 = h.global_position - mode.POINT
			if Vector2(flat.x, flat.z).length() <= mode.RADIUS and absf(flat.y) < 3.0:
				lines[h].point_time += delta


## Score qui désigne le meilleur joueur de la partie.
func score(h: Node) -> float:
	var l: Dictionary = lines[h]
	return l.kills * 300 + l.assists * 150 + l.damage + l.healing * 1.1 + l.point_time * 25.0 - l.deaths * 100


func best() -> Node:
	var top: Node = null
	for h in lines:
		if top == null or score(h) > score(top):
			top = h
	return top


## Héros d'une équipe, triés par score décroissant.
func team_lines(team: int) -> Array:
	var list := lines.keys().filter(func(h: Node) -> bool: return h.team == team)
	list.sort_custom(func(a: Node, b: Node) -> bool: return score(a) > score(b))
	return list
