extends SceneTree
var main; var frame := 0; var cam: Camera3D
func _initialize():
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _motion(axis, value):
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = axis; e.axis_value = value
	Input.parse_input_event(e)
func _tap(b, p := true):
	var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b; e.pressed = p
	Input.parse_input_event(e)
func _shot(name):
	root.get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
func _process(_d):
	frame += 1
	var h = main.hero
	match frame:
		3:
			h.global_position = Vector3(1.0, 0, 12); main.rig.yaw = 0.1; main.rig.pitch = -0.08
			h.ult_charge = h.data.ult_cost * 0.62
			_motion(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		10: _tap(JOY_BUTTON_LEFT_SHOULDER)
		11: _tap(JOY_BUTTON_LEFT_SHOULDER, false)
		30: _tap(JOY_BUTTON_RIGHT_SHOULDER)
		31: _tap(JOY_BUTTON_RIGHT_SHOULDER, false)
		45: _shot("h1_hud_combat")
		46:
			_motion(JOY_AXIS_TRIGGER_RIGHT, 0.0)
			cam = Camera3D.new(); main.add_child(cam); cam.fov = 35
			cam.global_position = h.global_position + Vector3(1.6, 1.0, -2.6)
			cam.look_at(h.global_position + Vector3(0, 0.85, 0)); cam.current = true
		70: _shot("h2_zip_3quarts")
		71:
			cam.global_position = h.global_position + Vector3(0.9, 0.35, -0.9)
			cam.look_at(h.global_position + Vector3(0, 0.12, 0))
		85: _shot("h3_rollers")
		86:
			cam.global_position = h.global_position + Vector3(0.4, 1.75, -0.9)
			cam.look_at(h.global_position + Vector3(0, 1.62, 0))
		100:
			_shot("h4_casque")
			quit()
	return false
