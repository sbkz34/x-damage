extends SceneTree
# Captures de la Charge étincelle de Mira : charge, tir, explosion, étincelles au sol, HUD.
var main; var frame := 0; var m; var h; var f; var g
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "convoy"; root.get_node("Game").player_hero = "mira"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func aim_at(p: Vector3) -> void:
	var rig = main.rig
	for i in 4:
		var d: Vector3 = (p - rig.aim_origin()).normalized()
		rig.yaw = atan2(-d.x, -d.z); rig.pitch = asin(clampf(d.y, -1, 1)); rig._update_transform()
func snap(n: String) -> void:
	root.get_texture().get_image().save_png("user://spark_%s.png" % n)
func _process(_d):
	frame += 1
	if frame >= 68 and frame <= 86:
		snap("x%02d" % frame)
	match frame:
		3:
			m = main.mode; h = main.hero; m.phase = m.Phase.PLAYING
			for x in m.heroes:
				if x.team != h.team:
					x.controller.set_physics_process(false); x.controller.set_process(false); x.controller._move = Vector2.ZERO
			var foes: Array = m.heroes.filter(func(x): return x.team != h.team)
			f = foes[0]; g = foes[1]
			h.global_position = Vector3(-12, 0.1, 21)
			f.global_position = Vector3(-12, 0.1, 11); g.global_position = Vector3(-10.2, 0.1, 10)
			for x in m.heroes:
				if x.team == h.team and x != h: x.global_position = Vector3(-30, 0.1, 30)
		40:
			main.get_node_or_null("HUD")
			aim_at(f.aim_point() + Vector3(0, -0.6, 0))
			h.press(&"ability_3")
		56: snap("1_charge")
		67: snap("2_tir")
		74: snap("3_explosion")
		130:
			snap("4_etincelles"); quit()
	return false
