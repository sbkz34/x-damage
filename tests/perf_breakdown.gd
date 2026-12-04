extends SceneTree
# Répartition des appels de dessin (interface, héros, carte) dans une vue de partie chargée.
var frame := 0; var main
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = OS.get_environment("XD_MODE") if OS.get_environment("XD_MODE") != "" else "point"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _info() -> String:
	return "draw %d · objets %d · tris %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
func _process(_d):
	frame += 1
	if frame == 60:
		main.hero.global_position = Vector3(0, 0.05, 14)
		main.rig.yaw = 0.0
		seed(3)
		for h in main.mode.heroes:
			if h != main.hero: h.global_position = Vector3(randf_range(-6, 6), 0.5, randf_range(-6, 6))
	if frame == 75: print("tout            : ", _info())
	if frame == 76:
		for c in main.get_children():
			if c is CanvasLayer: c.visible = false
	if frame == 80: print("sans interface  : ", _info())
	if frame == 81:
		for h in main.mode.heroes: h.visible = false
	if frame == 85: print("sans héros      : ", _info())
	if frame == 86:
		main.get_node("Arena").visible = false
	if frame == 90: print("sans carte      : ", _info()); quit()
	return false
