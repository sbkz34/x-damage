extends SceneTree
# Planche des effets : tir et impact, explosion (3 instants), onde de choc, éclaboussure, élimination.
var main; var frame := 0; var cam: Camera3D; var fx; var n := 0
const T := [["tir", 0], ["explosion", 3], ["explosion", 9], ["choc", 8], ["gerbe", 8], ["elimination", 9]]
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "point"; root.get_node("Game").player_hero = "zip"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 10:
		fx = load("res://scripts/world/fx.gd")
		for c in main.get_children():
			if c is CanvasLayer: c.visible = false
		main.mode.phase = main.mode.Phase.PLAYING
		for x in main.mode.heroes:
			if x != main.hero: x.controller.set_physics_process(false); x.controller.set_process(false)
		main.mode.heroes[5].global_position = Vector3(1.5, 0.1, 13)
		cam = Camera3D.new(); root.add_child(cam); cam.fov = 60; cam.position = Vector3(-1, 2.2, 21); cam.look_at(Vector3(0.6, 1.0, 14)); cam.current = true
	if frame > 20:
		var f := (frame - 20) % 40
		if n >= T.size(): quit(); return false
		var at := Vector3(0.5, 0.9, 14.5)
		if f == 1:
			match T[n][0]:
				"tir":
					fx.muzzle(Vector3(-2, 1.3, 16), Vector3(0.6, 0, -0.8), Color(1, 0.8, 0.3), 0.9); fx.body_hit(Vector3(1.5, 1.2, 13.5), Vector3(0, 0, 1), Color(1, 0.7, 0.2), true); fx.wall_hit(Vector3(-0.2, 0.0, 16), Vector3.UP, Color(1, 0.8, 0.4), 1.5)
				"explosion": fx.explosion(at, 3.0, Color(1.0, 0.55, 0.15))
				"choc": fx.shockwave(Vector3(0.5, 0, 14.5), 4.0, Color(1, 0.7, 0.3))
				"gerbe": fx.splash(at, 2.5, Color(0.5, 0.85, 1.0))
				"elimination": fx.elimination(at, Color(1, 0.8, 0.1))
		if f == 2 + T[n][1]:
			root.get_texture().get_image().save_png("user://fx_%d.png" % n); n += 1; frame = 20 + 40 * n - 1
	return false
