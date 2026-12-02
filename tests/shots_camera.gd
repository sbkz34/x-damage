extends SceneTree
# Captures : vue de jeu avec la nouvelle caméra par défaut, puis menu d'options ouvert.
var frame := 0; var main
func _shot(name):
	root.get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
func _btn(b, p := true):
	var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b; e.pressed = p
	Input.parse_input_event(e)
func _initialize():
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	frame += 1
	match frame:
		5: main.hero.global_position = Vector3(1.5, 0, 12); main.rig.yaw = 0.0; main.rig.pitch = -0.05
		40: _shot("cam_jeu")
		41: _btn(JOY_BUTTON_START)
		42: _btn(JOY_BUTTON_START, false)
		60:
			_shot("cam_options")
			quit()
	return false
