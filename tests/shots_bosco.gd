extends SceneTree
# Captures de Bosco : de face, de dos (HUD), grappin en vol, raz-de-marée.
var frame := 0; var main; var cam: Camera3D; var h; var foe
func _shot(name): root.get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "convoy"; root.get_node("Game").player_hero = "bosco"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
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
					x.global_position = Vector3(30, 0, 0) if x.data.role != 1 else x.global_position
			foe = main.mode.heroes.filter(func(x): return x.team != h.team and x.data.role == 1)[0]
			cam = Camera3D.new(); cam.fov = 40; main.add_child(cam)
			cam.global_position = Vector3(-12, 1.9, 21 - 4.2); cam.look_at(Vector3(-12, 1.25, 21)); cam.current = true
		40: _shot("bosco_face")
		42:
			cam.global_position = Vector3(-12 + 2.6, 1.7, 21 + 2.2); cam.look_at(Vector3(-12, 1.3, 21)); 
		55: _shot("bosco_dos")
		57:
			cam.current = false
			foe.global_position = Vector3(-12, 0.1, 9); foe.velocity = Vector3.ZERO
			aim_at(foe.aim_point())
			h.press(&"ability_1")
		66: _shot("bosco_grappin")
		100:
			for x in main.mode.heroes.filter(func(x): return x.team != h.team and x.data.role != 0):
				x.global_position = Vector3(-12 + randf_range(-2, 2), 0.1, randf_range(8, 13))
			aim_at(Vector3(-12, 1.0, 0))
			h.ult_charge = h.data.ult_cost
			h.press(&"ultimate")
		118: _shot("bosco_vague"); quit()
	return false
