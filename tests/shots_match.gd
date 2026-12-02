extends SceneTree
# Captures : menu principal puis partie 4v4 (vue du joueur, qui avance vers le point).
var frame := 0; var main
func _shot(name):
	root.get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
func _motion(axis, value):
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = axis; e.axis_value = value
	Input.parse_input_event(e)
func _initialize():
	root.add_child(load("res://scenes/menu.tscn").instantiate())
func _process(_d):
	frame += 1
	match frame:
		20: _shot("s1_menu")
		21:
			for c in root.get_children():
				if c.name == "Menu": c.queue_free()
			root.get_node("Game").mode = "match"
			main = load("res://scenes/main.tscn").instantiate()
			root.add_child(main)
		30: _motion(JOY_AXIS_LEFT_Y, -1.0)
		200:
			_motion(JOY_AXIS_LEFT_Y, 0.0)
			main.rig.pitch = -0.05
			_shot("s2_partie")
		320: _shot("s3_partie")
		321: main.hero.take_hit(999, Vector3.ZERO, main.mode.heroes[5])
		360:
			_shot("s4_elimine")
			quit()
	return false
