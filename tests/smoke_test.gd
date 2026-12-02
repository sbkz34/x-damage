extends SceneTree
# Test de fumée : charge la scène, simule manette (stick, A, LB, RT) et vérifie les effets.
var main
var frame := 0
var start_pos
var hits := 0
var yaw0 := 0.0
func _initialize():
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _motion(axis, value):
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = axis; e.axis_value = value
	Input.parse_input_event(e)
func _button(b, pressed):
	var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b; e.pressed = pressed
	Input.parse_input_event(e)
func _process(_d):
	frame += 1
	var hero = main.hero
	match frame:
		5:
			start_pos = hero.global_position
			hero.hit_confirmed.connect(func(k): hits += 1)
			yaw0 = main.rig.yaw
		10: _motion(JOY_AXIS_LEFT_Y, -1.0)          # avancer
		60:
			_motion(JOY_AXIS_LEFT_Y, 0.0)
			print("deplacement z: ", start_pos.z, " -> ", hero.global_position.z)
			_button(JOY_BUTTON_A, true)
		61: _button(JOY_BUTTON_A, false)
		70: print("vitesse verticale apres saut: ", hero.velocity.y)
		120:
			_button(JOY_BUTTON_LEFT_SHOULDER, true)
		121: _button(JOY_BUTTON_LEFT_SHOULDER, false)
		125: print("dash cooldown: ", hero.abilities[&"ability_1"].cooldown_left, " vitesse: ", Vector2(hero.velocity.x, hero.velocity.z).length())
		200:
			# viser un mannequin immobile en (3,0,0) : placer le heros et orienter la camera
			hero.global_position = Vector3(2.4, 0, 8)
			hero.velocity = Vector3.ZERO
			main.rig.yaw = 0.0
			main.rig.pitch = -0.15
		220:
			_motion(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		260:
			_motion(JOY_AXIS_TRIGGER_RIGHT, 0.0)
			print("tirs ayant touche: ", hits)
		270:
			_motion(JOY_AXIS_RIGHT_X, 1.0)
		300:
			_motion(JOY_AXIS_RIGHT_X, 0.0)
			print("yaw avant/apres stick droit: ", main.rig.yaw)
		305:
			_button(JOY_BUTTON_START, true)
		306: _button(JOY_BUTTON_START, false)
		310:
			print("pause: ", paused)
			_button(JOY_BUTTON_DPAD_RIGHT, true)
		311: _button(JOY_BUTTON_DPAD_RIGHT, false)
		315:
			print("sens_x apres reglage: ", root.get_node("Settings").sens_x_deg)
			quit()
	return false
