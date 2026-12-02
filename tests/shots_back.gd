extends SceneTree
var main; var frame := 0
func _initialize():
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _motion(axis, value):
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = axis; e.axis_value = value
	Input.parse_input_event(e)
func _shot(name):
	root.get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
func _process(_d):
	frame += 1
	match frame:
		3: main.hero.global_position = Vector3(1.0, 0, 13); main.rig.yaw = 0.0; main.rig.pitch = -0.05
		30: _shot("b1_dos_visee")
		31: main.rig.pitch = 0.6
		45: _shot("b2_vise_haut")
		46: main.rig.pitch = -0.05; _motion(JOY_AXIS_LEFT_X, 1.0)
		75: _shot("b3_strafe_droite")
		76: _motion(JOY_AXIS_LEFT_X, 0.0); _motion(JOY_AXIS_LEFT_Y, -1.0)
		105:
			_shot("b4_avance")
			quit()
	return false
