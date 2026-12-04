extends SceneTree
# Captures de Mira : de face et de dos (sans interface), vue à la lunette, ennemi repéré derrière un mur.
var frame := 0; var main; var cam: Camera3D; var h; var foe; var controls
func _shot(name): root.get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "convoy"; root.get_node("Game").player_hero = "mira"
	controls = root.get_node("Controls")
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
var _ui_state := {}
func _ui(on: bool):
	for c in main.get_children():
		if c is CanvasLayer:
			if not on: _ui_state[c] = c.visible; c.visible = false
			else: c.visible = _ui_state.get(c, true)
func aim_at(p: Vector3) -> void:
	var rig = main.rig
	for i in 4:
		var d: Vector3 = (p - rig.aim_origin()).normalized()
		rig.yaw = atan2(-d.x, -d.z); rig.pitch = asin(clampf(d.y, -1, 1)); rig._update_transform()
func _process(_d):
	frame += 1
	match frame:
		20:
			h = main.hero; main.mode.phase = main.mode.Phase.PLAYING
			h.global_position = Vector3(-12, 0.1, 21); main.rig.yaw = 0.0
			for x in main.mode.heroes:
				if x.team != h.team:
					x.controller.set_physics_process(false); x.controller.set_process(false); x.controller._move = Vector2.ZERO
			foe = main.mode.heroes.filter(func(x): return x.team != h.team)[0]
			_ui(false)
			cam = Camera3D.new(); cam.fov = 30; main.add_child(cam)
			cam.global_position = Vector3(-12 + 0.8, 1.9, 21 - 4.0); cam.look_at(Vector3(-12, 1.15, 21)); cam.current = true
		30: _shot("mira_face")
		32: cam.global_position = Vector3(-12 + 1.4, 1.8, 21 + 3.4); cam.look_at(Vector3(-12, 1.2, 21))
		40: _shot("mira_dos")
		42:
			cam.current = false; _ui(true)
			foe.global_position = Vector3(-12, 0.1, 2); foe.velocity = Vector3.ZERO
			aim_at(foe.aim_point())
			controls.touch_guard = true
		70: _shot("mira_lunette")
		72:
			controls.touch_guard = false
			# Ennemi derrière l'entrepôt, repéré
			foe.global_position = Vector3(22.5, 0.1, 22); foe.mark(10.0)
			h.global_position = Vector3(6, 0.1, 30)
			aim_at(foe.aim_point())
		90: _shot("mira_repere"); quit()
	return false
