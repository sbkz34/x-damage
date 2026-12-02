extends SceneTree
# Capture : tir sur un mannequin (chiffres de dégâts) + icônes d'élimination et d'assistance.
var main; var frame := 0
func _initialize():
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _motion(axis, value):
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = axis; e.axis_value = value
	Input.parse_input_event(e)
func _process(_d):
	frame += 1
	match frame:
		5: main.hero.global_position = Vector3(2.4, 0, 8); main.rig.yaw = 0.0; main.rig.pitch = -0.05
		10: _motion(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		30:
			for c in main.get_children():
				if c.get("_badges") != null:
					c._badges.add("assist", "Brikk")
					c._badges.add("kill", "Doc Fizz")
		34:
			root.get_viewport().get_texture().get_image().save_png("user://hitmarkers.png")
			quit()
	return false
