extends SceneTree
# Capture des héros côte à côte (vue de face et de dos).
var Hero
var frame := 0; var cam: Camera3D; var heroes := []

class Idle extends Node:
	func get_move() -> Vector2: return Vector2.ZERO
	func is_fire_held() -> bool: return false

func _initialize():
	Hero = load("res://scripts/player/hero.gd")
	var world := Node3D.new(); root.add_child(world)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.72, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.75, 0.8, 0.95); env.environment.ambient_light_energy = 0.55
	world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 150, 0); world.add_child(sun)
	var floor := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); floor.mesh = pm; world.add_child(floor)
	var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(20, 1, 20); cs.shape = bs; cs.position.y = -0.5; body.add_child(cs); world.add_child(body)
	var i := 0
	for f in ["brikk", "zip", "gong", "doc_fizz", "bulle"]:
		var h = Hero.new(); h.data = load("res://heroes/%s.tres" % f)
		var c := Idle.new(); h.controller = c; h.add_child(c)
		h.position = Vector3((i - 2) * 1.35, 0, 0); h.rotation.y = PI
		world.add_child(h); heroes.append(h); i += 1
	cam = Camera3D.new(); cam.fov = 40; world.add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(0, 1.3, -8.0), Vector3(0, 1.0, 0))
func _process(_d):
	frame += 1
	for h in heroes: h.rotation.y = PI
	if frame == 30: root.get_viewport().get_texture().get_image().save_png("user://lineup_face.png")
	if frame == 31: cam.look_at_from_position(Vector3(0, 1.4, 8.0), Vector3(0, 1.0, 0))
	if frame == 50:
		root.get_viewport().get_texture().get_image().save_png("user://lineup_dos.png")
		quit()
	return false
