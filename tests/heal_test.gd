extends SceneTree
# Doc Fizz (joueur) tire sur un allié blessé immobile : ses PV doivent remonter.
var main; var frame := 0; var ally
func _initialize():
	var g = root.get_node("Game"); g.mode = "match"; g.player_hero = "doc_fizz"
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _motion(axis, value):
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = axis; e.axis_value = value
	Input.parse_input_event(e)
func _process(_d):
	frame += 1
	match frame:
		5:
			main.mode.set_physics_process(false)
			for h in main.mode.heroes:
				if h != main.hero and h.team == 0 and ally == null: ally = h
			for h in main.mode.heroes:
				if h != main.hero:
					h.controller.set_physics_process(false)
					h.controller._move = Vector2.ZERO; h.controller._fire = false
					if h.team == 1: h.global_position = Vector3(20 + h.get_index(), 0, -25)
			ally.global_position = Vector3(0, 0, 6); ally.hp = 100
			main.hero.global_position = Vector3(-0.6, 0, 14); main.rig.yaw = 0.0; main.rig.pitch = -0.05
			print("allié : ", ally.display_name, " PV ", ally.hp, "/", ally.data.max_hp)
		20: _motion(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		140:
			_motion(JOY_AXIS_TRIGGER_RIGHT, 0.0)
			print("après 1 s de tir : PV ", ally.hp, " bouclier ", ally.shield, " munitions ", main.hero.weapon.ammo)
			quit()
	return false
