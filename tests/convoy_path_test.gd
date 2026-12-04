extends SceneTree
# Le parcours du convoi est-il dégagé (aucun décor sur la trajectoire de la locomotive) dans les deux sens ?
# Et les bases, sorties et rampes sont-elles accessibles par la navigation des bots ?
var main; var frame := 0
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "convoy"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _physics_process(_d):
	frame += 1
	if frame != 5: return false
	var m = main.mode
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new(); box.size = Vector3(2.4, 1.6, 4.2)
	q.shape = box; q.collision_mask = 1
	q.exclude = [main.payload._body.get_rid()]
	var hits := 0
	for team in 2:
		var d := 0.0
		while d <= m.length:
			var p: Vector3 = m.path_point(team, d); var dir: Vector3 = m.path_dir(team, d)
			q.transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), p + Vector3(0, 1.2, 0))
			var r := space.intersect_shape(q, 4)
			if not r.is_empty():
				hits += 1
				print("obstacle sur le parcours (équipe %d) à %.1f m, en %s" % [team, d, p])
			d += 0.5
	# Navigation : chemin de chaque base jusqu'à des points clés
	var nav_map: RID = main.get_world_3d().navigation_map
	var keys := [Vector3(0, 0, 30), Vector3(-12, 0, 14), Vector3(0, 0, 0), Vector3(11.5, 1.5, 22.5), Vector3(-25.5, 0, 22), Vector3(12, 0, -14)]
	var nav_ok := true
	for team in 2:
		var from: Vector3 = m.spawn_point(team, 1)
		for k in keys:
			var path := NavigationServer3D.map_get_path(nav_map, from, k, true)
			var end: Vector3 = path[path.size() - 1] if path.size() > 0 else from
			var okk := end.distance_to(k) < 1.5
			if not okk:
				nav_ok = false
				print("navigation : base %d → %s inaccessible (arrivée %s)" % [team, k, end])
	print("RÉSULTAT : ", "tout est bon" if hits == 0 and nav_ok else "problèmes : %d obstacles" % hits)
	quit()
	return false
