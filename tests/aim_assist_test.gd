extends SceneTree
# Compare l'écart angulaire au mannequin mobile avec et sans aide (le joueur recule doucement).
var main
var frame := 0
var errors := {}
var level := 0
func _initialize():
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _motion(axis, value):
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = axis; e.axis_value = value
	Input.parse_input_event(e)
func _err() -> float:
	var d = null
	for n in main.get_children():
		if n.has_method("aim_point") and n.get("strafe_amplitude") == 3.5: d = n
	var cam = main.rig.camera
	return rad_to_deg((-cam.global_basis.z).angle_to((d.aim_point() - cam.global_position).normalized()))
func _process(_d):
	frame += 1
	var s = root.get_node("Settings")
	var f := frame % 200
	if f == 1:
		level = [0, 3][int(frame / 200)]
		s.aim_assist = level
		main.hero.global_position = Vector3(-0.6, 0, 6)
		main.rig.yaw = 0.0; main.rig.pitch = -0.02
		errors[level] = []
		_motion(JOY_AXIS_LEFT_Y, 0.4)
	elif f > 20 and f < 150:
		errors[level].append(_err())
	if frame == 400:
		for k in errors:
			var a = errors[k]; var m := 0.0
			for v in a: m += v
			print("aide niveau ", k, " : ecart moyen ", snappedf(m / a.size(), 0.01), " deg, max ", snappedf(a.max(), 0.01))
		quit()
	return false
