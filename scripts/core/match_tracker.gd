extends Node
## Suivi du joueur pendant une partie 4v4, pour la progression (Profile) : par héros joué,
## éliminations, assistances, dégâts, soins, temps sur l'objectif, tirs à la tête, packs de santé
## ramassés, ultimes utilisés et temps de jeu. À la fin de la partie, le tout est transmis au profil.

var player: Node
var mode: Node
var stats: Node
var counters := {} ## identifiant de héros -> compteurs
var _assists_seen := 0
var _done := false


func setup(the_player: Node, the_mode: Node, the_stats: Node) -> void:
	player = the_player
	mode = the_mode
	stats = the_stats
	player.eliminated.connect(func(_t: Node) -> void: _add("kills", 1))
	player.headshot_hit.connect(func(_t: Node, _k: bool) -> void: _add("headshots", 1))
	player.damage_dealt.connect(func(_t: Node, amount: int) -> void: _add("damage", amount))
	player.heal_confirmed.connect(func(target: Node, amount: int) -> void:
		if target != player:
			_add("healing", amount))
	player.ability_used.connect(func(slot: StringName) -> void:
		if slot == &"ultimate":
			_add("ults", 1))
	for pack in get_tree().get_nodes_in_group("health_packs"):
		pack.picked.connect(func(h: Node) -> void:
			if h == player:
				_add("packs", 1))
	mode.match_over.connect(_on_match_over)


func hero_id() -> String:
	return player.data.resource_path.get_file().get_basename()


func _add(key: String, amount: float) -> void:
	var id := hero_id()
	if not counters.has(id):
		counters[id] = {kills = 0, assists = 0, damage = 0, healing = 0, objective = 0.0, headshots = 0, packs = 0, ults = 0, time = 0.0}
	counters[id][key] += amount


func _physics_process(delta: float) -> void:
	if _done or mode == null or mode.phase != mode.Phase.PLAYING:
		return
	_add("time", delta)
	if player.alive and mode.on_objective(player):
		_add("objective", delta)
	# Assistances : comptées par les statistiques de la partie, rattachées au héros du moment
	var a: int = stats.lines[player].assists
	if a > _assists_seen:
		_add("assists", a - _assists_seen)
		_assists_seen = a


func _on_match_over(winner: int) -> void:
	if _done:
		return
	_done = true
	if counters.is_empty():
		_add("time", 0.001)
	Profile.finish_match(counters, winner == player.team)
