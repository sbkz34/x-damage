extends SceneTree
# Partie de Point de contrôle entre bots (le joueur est remplacé par un bot) : où passent-ils leur temps,
# et combien de packs de santé ramassent-ils ? Mesure sur 120 s de jeu.
var main; var frame := 0; var m; var samples := {"point": 0, "poste": 0, "ailleurs": 0}
var pickups := 0; var was := {}; var posts_taken := {}
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "point"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _physics_process(_d):
	frame += 1
	if frame == 3:
		m = main.mode
		main.hero.queue_free() if false else null
		m.phase = m.Phase.PLAYING; m.phase_left = 999.0
	if frame < 30: return false
	for p in get_nodes_in_group("health_packs"):
		var av: bool = p.available()
		if was.get(p, true) and not av: pickups += 1
		was[p] = av
	if frame % 60 == 0:
		for h in m.heroes:
			if h == main.hero or not h.alive: continue
			if h.global_position.distance_to(Vector3.ZERO) < 5.5: samples["point"] += 1
			elif m.get("_posts") != null and m._posts.has(h): samples["poste"] += 1; posts_taken[h.data.display_name] = posts_taken.get(h.data.display_name, 0) + 1
			else: samples["ailleurs"] += 1
	if frame == 30 + 120 * 120:
		var total: int = samples.values().reduce(func(a, b): return a + b)
		for k in samples: print("%-9s %d %%" % [k, roundi(100.0 * samples[k] / total)])
		print("packs ramassés : ", pickups, "   postes tenus (échantillons) : ", posts_taken)
		print("score : ", m.percent)
		quit()
	return false
