extends SceneTree
# Doc Fizz (joueur) blessé lance la Fontaine géante : ses propres PV doivent remonter.
var main; var frame := 0
func _initialize():
	var g = root.get_node("Game"); g.mode = "match"; g.player_hero = "doc_fizz"
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _btn(b, p := true):
	var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b; e.pressed = p
	Input.parse_input_event(e)
func _process(_d):
	frame += 1
	match frame:
		5:
			main.mode.set_physics_process(false)
			for h in main.mode.heroes:
				if h != main.hero:
					h.controller.set_physics_process(false)
					h.controller._move = Vector2.ZERO; h.controller._fire = false
					h.global_position = Vector3(20 + h.get_index() * 2, 0, -25)
			main.hero.hp = 60
			main.hero.ult_charge = main.hero.data.ult_cost
		10: _btn(JOY_BUTTON_Y)
		11: _btn(JOY_BUTTON_Y, false)
		20: print("ultime lancé : charge ", main.hero.ult_charge, " PV ", main.hero.hp)
		120: main.hero.global_position = Vector3(10, 0, 10) # Doc s'éloigne : la fontaine doit le suivre
		250:
			print("après ~2 s dans la fontaine : PV ", main.hero.hp, " / ", main.hero.data.max_hp, " bouclier ", main.hero.shield)
			quit()
	return false
