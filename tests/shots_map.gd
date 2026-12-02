extends SceneTree
# Captures de la carte Fête foraine depuis plusieurs points de vue (caméra libre), plus une vue en jeu.
var frame := 0; var main; var cam: Camera3D; var i := 0
const VIEWS := [
	["m1_vue_generale", Vector3(0, 48, 66), Vector3(0, 0, 4)],
	["m2_depuis_la_base", Vector3(0, 2.6, 33), Vector3(0, 1.8, 0)],
	["m3_allee_des_stands", Vector3(-23.5, 2.4, 29), Vector3(-23.5, 1.6, -8)],
	["m4_manege", Vector3(7.5, 2.4, 9.5), Vector3(0, 2.2, 0)],
	["m5_autos_tamponneuses", Vector3(9, 3.2, -15), Vector3(24, 2.4, 2)],
	["m6_grande_roue", Vector3(-14, 3.5, -6), Vector3(40, 12, 2)],
	["m7_train_fantome", Vector3(4, 2.2, 13), Vector3(-6, 3.0, 26)],
	["m8_plan", Vector3(0, 120, 0.01), Vector3(0, 0, 0)],
]
func _shot(name):
	root.get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
func _initialize():
	root.get_node("Game").mode = "match"
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 89:
		print("appels de dessin : ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" · objets : ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			" · triangles : ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			" · scripts : ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, " ms")
	if frame == 90:
		_shot("m0_en_jeu")
		for c in main.get_children():
			if c is CanvasLayer: c.visible = false
		cam = Camera3D.new(); cam.fov = 70; cam.far = 400
		main.add_child(cam); cam.current = true
	if frame >= 100 and (frame - 100) % 12 == 0:
		if i > 0: _shot(VIEWS[i - 1][0])
		if i >= VIEWS.size(): quit(); return false
		var v = VIEWS[i]
		if v[0] == "m8_plan":
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 112
			cam.look_at_from_position(v[1], v[2], Vector3.FORWARD)
		else:
			cam.look_at_from_position(v[1], v[2])
		i += 1
	return false
