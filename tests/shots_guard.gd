extends SceneTree
# Captures : garde de Gong vue de dos (joueur, HUD manette) puis de face (Gong ennemie en garde).
var frame := 0; var main; var enemy
func _shot(name): root.get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").player_hero = "gong"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	var h = main.hero
	var controls = root.get_node("Controls")
	if frame == 60:
		main.mode.set("phase", main.mode.get("phase")) 
		h.global_position = Vector3(3, 0.5, 8); main.rig.yaw = 0.3
		controls.touch_guard = true
	if frame == 75:
		h.take_hit(60, h.global_position, null)
	if frame == 78: _shot("guard1_back")
	if frame == 80:
		controls.touch_guard = false
		h.change_hero(load("res://heroes/zip.tres"))
		h.global_position = Vector3(3, 0.5, 8); main.rig.yaw = 0.0
		enemy = main.mode.heroes.filter(func(x): return x.team == 1 and x.data.guard)[0]
		enemy.global_position = Vector3(3, 0.5, 4.5)
		enemy.controller.set_process(false); enemy.controller.set_physics_process(false)
		enemy.controller._guard = true
		enemy.controller._move = Vector2.ZERO
		enemy.rig.yaw = 0.0 + PI
	if frame == 95:
		enemy.rig.yaw = PI
		h.deal_damage(enemy, 40, enemy.global_position)
	if frame == 100: _shot("guard2_front")
	if frame == 102:
		controls.touch_mode = true
		controls.input_mode_changed.emit()
		h.change_hero(load("res://heroes/gong.tres"))
		h.global_position = Vector3(3, 0.5, 8)
	if frame == 104: controls.touch_guard = true
	if frame == 130: _shot("guard3_touch"); quit()
	return false
