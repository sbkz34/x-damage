extends SceneTree
# Capture : un ennemi mort au sol (sans contour) à côté d'un ennemi vivant (contour rouge).
var main; var frame := 0; var a; var b
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "point"; root.get_node("Game").player_hero = "zip"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 10:
		var m = main.mode; m.phase = m.Phase.PLAYING
		for x in m.heroes:
			if x != main.hero:
				x.controller.set_physics_process(false); x.controller.set_process(false)
		var foes: Array = m.heroes.filter(func(x): return x.team != main.hero.team)
		a = foes[0]; b = foes[1]
		main.hero.global_position = Vector3(0, 0.1, 16)
		a.global_position = Vector3(-3.2, 0.1, 11.5); b.global_position = Vector3(1.4, 0.1, 10.5)
		a.safe = false
		main.rig.yaw = 0.0; main.rig.pitch = -0.12
	if frame == 20:
		a.global_position = Vector3(-3.2, 0.1, 11.5); b.global_position = Vector3(1.4, 0.1, 10.5)
		main.hero.global_position = Vector3(0, 0.1, 16)
	if frame == 30:
		main.hero.deal_damage(a, 9999, a.aim_point())
	if frame == 140:
		b.velocity = Vector3.ZERO; b.global_position = Vector3(1.6, 0.1, 11.0); b.reset_physics_interpolation()
	if frame == 149:
		print("a ", a.global_position, " vivant ", a.alive, "  b ", b.global_position, "  joueur ", main.hero.global_position)
	if frame == 150:
		root.get_texture().get_image().save_png("user://dead_outline.png"); quit()
	return false
