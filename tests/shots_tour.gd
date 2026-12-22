extends SceneTree
# Visite en images d'une carte (« -- point » ou « -- convoy ») : vues d'ensemble et vue de jeu.
var main; var frame := 0; var cam: Camera3D; var i := 0; var mm := "point"
const SHOTS := {
	"point": [[Vector3(0, 3, 22), Vector3(0, 1.5, 0)], [Vector3(-26, 6, 26), Vector3(0, 1, 0)], [Vector3(22, 5, 14), Vector3(0, 2, -6)], [Vector3(-20, 2.2, 10), Vector3(-2, 1.5, -4)]],
	"convoy": [[Vector3(0, 4, 24), Vector3(0, 1, 0)], [Vector3(-24, 7, 20), Vector3(0, 1, 0)], [Vector3(20, 6, -18), Vector3(0, 1, 0)], [Vector3(6, 2.2, 30), Vector3(0, 1.5, 6)]],
}
func _initialize():
	for a in OS.get_cmdline_user_args(): mm = a
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = mm; root.get_node("Game").player_hero = "zip"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 60:
		root.get_texture().get_image().save_png("user://tour_%s_jeu.png" % mm)
		for c in main.get_children():
			if c is CanvasLayer: c.visible = false
		cam = Camera3D.new(); root.add_child(cam); cam.fov = 70
	if frame >= 62 and i < 4:
		if frame % 2 == 0:
			cam.global_position = SHOTS[mm][i][0]; cam.look_at(SHOTS[mm][i][1]); cam.current = true
		else:
			root.get_texture().get_image().save_png("user://tour_%s_%d.png" % [mm, i])
			i += 1
			print("draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if i >= 4: quit()
	return false
