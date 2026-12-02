extends SceneTree
# Captures : écran de choix du héros, puis partie avec Brikk (mur déployé).
var frame := 0; var main; var menu
func _shot(name):
	root.get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
func _btn(b, p := true):
	var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b; e.pressed = p
	Input.parse_input_event(e)
func _motion(axis, value):
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = axis; e.axis_value = value
	Input.parse_input_event(e)
func _initialize():
	menu = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
func _process(_d):
	frame += 1
	match frame:
		10: menu._choose_hero("match")
		25: _shot("c1_choix")
		26:
			menu.queue_free()
			root.get_node("Game").mode = "match"
			root.get_node("Game").player_hero = "brikk"
			main = load("res://scenes/main.tscn").instantiate()
			root.add_child(main)
		40: _motion(JOY_AXIS_LEFT_Y, -1.0)
		170: _motion(JOY_AXIS_LEFT_Y, 0.0)
		175: _btn(JOY_BUTTON_LEFT_SHOULDER)
		176: _btn(JOY_BUTTON_LEFT_SHOULDER, false)
		200:
			_shot("c2_brikk_mur")
			quit()
	return false
