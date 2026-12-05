extends SceneTree
# Fête foraine et Port des Mouettes : packs de santé accessibles à pied depuis chaque base,
# nouveaux endroits atteints par les bots (toit du chamboule-tout, intérieur du train fantôme),
# un bot blessé va chercher un pack et se soigne, et le pack réapparaît ensuite.
var main; var frame := 0; var ok := true; var m; var a; var b; var hp_b0 := 0; var pack: Node3D
var match_mode := "point"
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg == "convoy": match_mode = "convoy"
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = match_mode
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _physics_process(_d):
	frame += 1
	if frame == 30:
		m = main.mode
		var packs := get_nodes_in_group("health_packs")
		check("%d packs de santé sur la carte (dont %d grands)" % [packs.size(), packs.filter(func(p): return p.big).size()],
			packs.size() == 8 and packs.filter(func(p): return p.big).size() == 2)
		var nav_map: RID = main.get_world_3d().navigation_map
		for team in 2:
			var from: Vector3 = m.spawn_point(team, 1)
			for p in packs:
				var path := NavigationServer3D.map_get_path(nav_map, from, p.global_position, true)
				var end: Vector3 = path[path.size() - 1] if path.size() > 0 else from
				check("base %d → pack %s accessible (fin %s)" % [team, p.global_position, end], end.distance_to(p.global_position) < 0.9)
		if match_mode == "convoy":
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit(); return false
		# Postes des bots accessibles aussi
		for team in 2:
			for kind in m.bot_posts[team]:
				for p in m.bot_posts[team][kind]:
					var path := NavigationServer3D.map_get_path(nav_map, m.spawn_point(team, 1), p, true)
					var end: Vector3 = path[path.size() - 1] if path.size() > 0 else Vector3.INF
					check("base %d → poste %s %s accessible" % [team, kind, p], end.distance_to(p) < 0.9)
		# Deux bots bleus : l'un va au poste en hauteur, l'autre (blessé) va au grand pack du train fantôme
		m.phase = m.Phase.PLAYING
		var bots: Array = m.heroes.filter(func(x): return x.team == 0 and x != main.hero)
		a = bots[0]; b = bots[1]
		for x in m.heroes:
			if x != a and x != b:
				x.controller.set_physics_process(false); x.controller.set_process(false)
				if x.controller.get("_move") != null: x.controller._move = Vector2.ZERO
		a.global_position = Vector3(6, 0.1, 30); b.global_position = Vector3(-1.5, 0.1, 24)
		m._posts[a] = [Vector3(9.0, 3.4, 21.0), 999.0]
		b.hp = 60; hp_b0 = b.hp
		for p in packs:
			if p.big and p.global_position.z > 0: pack = p
	if frame == 30 + 120 * 14:
		check("bot sur le toit du chamboule-tout (y = %.2f, à %.1f m du poste)" % [a.global_position.y,
			a.global_position.distance_to(Vector3(9, 3.4, 21))], a.global_position.y > 3.2 and a.global_position.distance_to(Vector3(9, 3.4, 21)) < 2.5)
		check("bot blessé passé par le train fantôme et soigné (%d → %d PV)" % [hp_b0, b.hp], b.hp >= hp_b0 + 149 or b.hp == b.data.max_hp)
		check("grand pack pris : en attente de réapparition", not pack.available())
	if frame == 30 + 120 * 30:
		check("grand pack réapparu après 15 s", pack.available())
		print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
