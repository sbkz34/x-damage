extends SceneTree
# Captures des nouveaux endroits de la Fête foraine et des packs de santé (caméra libre, HUD masqué).
var main; var frame := 0; var cam: Camera3D; var i := 0
const SHOTS := [
	["chamboule", Vector3(1.5, 2.6, 33.0), Vector3(10.5, 2.0, 24.0)],
	["perch", Vector3(10.0, 5.3, 23.0), Vector3(0.0, 1.0, 0.0)],
	["train_porte", Vector3(1.0, 2.2, 21.0), Vector3(-6.0, 1.5, 23.0)],
	["train_dedans", Vector3(-5.2, 1.8, 26.5), Vector3(-12.0, 0.8, 20.0)],
	["allee", Vector3(-24.0, 2.4, 21.0), Vector3(-24.0, 0.6, 15.0)],
	["piste", Vector3(24.0, 3.6, 1.5), Vector3(28.2, 1.8, 6.0)],
	["train_pack", Vector3(-5.0, 1.7, 20.6), Vector3(-12.0, 0.6, 19.7)],
]
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "point"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 10:
		for c in main.get_children():
			if c is CanvasLayer: c.visible = false
		for h in main.mode.heroes: h.global_position = Vector3(0, -30, 0) if h != main.hero else Vector3(0, 0.1, 44)
		main.mode.phase = main.mode.Phase.PLAYING
		cam = Camera3D.new(); root.add_child(cam); cam.fov = 70
	if frame >= 20 and (frame - 20) % 6 == 0 and i < SHOTS.size():
		if (frame - 20) % 12 == 0:
			var s: Array = SHOTS[i]
			cam.global_position = s[1]; cam.look_at(s[2]); cam.current = true
		else:
			root.get_texture().get_image().save_png("user://places_%s.png" % SHOTS[i][0]); i += 1
	if i >= SHOTS.size(): quit()
	return false
