extends SceneTree
# Captures : compte à rebours, commandes tactiles, réapparition, choix du héros en partie, rideaux des bases.
var frame := 0; var main
func _shot(name): root.get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
func _initialize():
	root.get_node("Game").mode = "match"
	root.get_node("Game").player_hero = "zip"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	var c = root.get_node("Controls")
	if frame == 5:
		c.touch_mode = true; c.input_mode_changed.emit()
	if frame == 150: _shot("t1_compte_a_rebours")
	if frame == 160:
		main.hero.global_position = Vector3(0, 0.05, 31); main.rig.yaw = PI; main.rig.pitch = 0.05
	if frame == 175: _shot("t2_rideau_base_portes_fermees")
	if frame == 176: main.rig.yaw = 0.0; main.rig.pitch = -0.1
	if frame == 1500:
		main.mode.heroes.filter(func(h): return h.team == main.hero.team and h.data.role == 2)[0].change_hero(load("res://heroes/doc_fizz.tres"))
		main.hero.global_position = Vector3(-4, 0.05, 14)
	if frame == 1520: _shot("t3_tactile_en_jeu")
	if frame == 1530: main.hero.take_hit(5000, main.hero.global_position, null)
	if frame == 1540: _shot("t4_reapparition")
	if frame == 1545: main.hero_changer.open()
	if frame == 1555: _shot("t5_changer_de_heros"); quit()
	return false
