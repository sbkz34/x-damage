extends SceneTree
# Capture des 7 héros pendant leur ultime (aura, particules), au lancement (colonne de lumière) puis
# en cours, et quelques animations (tir, coup encaissé, roulade, danse).
var Hero
var frame := 0; var cam: Camera3D; var heroes := []
const IDS := ["brikk", "bosco", "zip", "gong", "mira", "doc_fizz", "bulle"]

class Idle extends Node:
	func get_move() -> Vector2: return Vector2.ZERO
	func is_fire_held() -> bool: return false

func _initialize():
	Hero = load("res://scripts/player/hero.gd")
	var world := Node3D.new(); root.add_child(world)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.2, 0.24, 0.36)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.75, 0.8, 0.95); env.environment.ambient_light_energy = 0.55
	world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 150, 0); world.add_child(sun)
	var floor := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 20); floor.mesh = pm; world.add_child(floor)
	var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(30, 1, 20); cs.shape = bs; cs.position.y = -0.5; body.add_child(cs); world.add_child(body)
	var i := 0
	for f in IDS:
		var h = Hero.new(); h.data = load("res://heroes/%s.tres" % f)
		var c := Idle.new(); h.controller = c; h.add_child(c)
		h.position = Vector3((i - 3) * 1.7, 0, 0); h.rotation.y = PI
		world.add_child(h); heroes.append(h); i += 1
	cam = Camera3D.new(); cam.fov = 42; world.add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(0, 1.6, -11.0), Vector3(0, 1.1, 0))
func _process(_d):
	frame += 1
	for h in heroes: h.rotation.y = PI
	match frame:
		20:
			for h in heroes: h.ult_fx.start(6.0); h.model.play_power()
		27: root.get_viewport().get_texture().get_image().save_png("user://ult_lancement.png")
		70: root.get_viewport().get_texture().get_image().save_png("user://ult_aura.png")
		80:
			for h in heroes: h.ult_fx.stop()
			heroes[0].model.play_shot(); heroes[1].model.play_hit(50); heroes[2].model.play_roll()
			heroes[3].model.play_punch(); heroes[4].model.play_shot(); heroes[5].model.play_throw(); heroes[6].model.play_dance()
		86: root.get_viewport().get_texture().get_image().save_png("user://anims.png"); quit()
	return false
