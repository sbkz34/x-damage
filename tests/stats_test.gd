extends SceneTree
# Statistiques de partie, tableau des scores et écran de fin : partie simulée complète.
var frame := 0; var main
func _initialize():
	root.get_node("Game").mode = "match"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 2:
		main.hero.global_position = Vector3(0, 0.05, 40)
	if frame % 3600 == 0:
		var s = main.stats
		for h in s.lines:
			var l = s.lines[h]
			print("t=%d s  %-10s éq.%d  É %d  M %d  A %d  dégâts %d  soins %d  point %.0f s" % [frame / 120, h.display_name, h.team, l.kills, l.deaths, l.assists, l.damage, l.healing, l.point_time])
		print("meilleur : ", s.best().display_name)
	var res = main.get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("match_results.gd"))
	if not res.is_empty():
		print("écran de fin affiché à t=%d s, jeu en pause : %s" % [frame / 120, paused])
		quit()
	if frame > 120 * 640: print("pas de fin de partie"); quit()
	return false
