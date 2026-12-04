extends SceneTree
# Ultimes en situation : le joueur (Gong) lance le sien, un allié et un ennemi aussi.
var frame := 0; var main; var h
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "convoy"; root.get_node("Game").player_hero = "gong"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	match frame:
		20:
			h = main.hero; main.mode.phase = main.mode.Phase.PLAYING
			h.global_position = Vector3(-12, 0.1, 21); main.rig.yaw = 0.0; main.rig.pitch = -0.1
			var others = main.mode.heroes.filter(func(x): return x != h)
			for x in others:
				x.controller.set_physics_process(false); x.controller.set_process(false); x.controller._move = Vector2.ZERO
			var ally = others.filter(func(x): return x.team == h.team)[0]
			var foe = others.filter(func(x): return x.team != h.team)[0]
			ally.global_position = Vector3(-9.5, 0.1, 17); foe.global_position = Vector3(-13.5, 0.1, 13)
			for x in [h, ally, foe]:
				x.ult_charge = x.data.ult_cost; x.press(&"ultimate")
		24: root.get_viewport().get_texture().get_image().save_png("user://ult_jeu_lancement.png")
		80: root.get_viewport().get_texture().get_image().save_png("user://ult_jeu.png"); quit()
	return false
