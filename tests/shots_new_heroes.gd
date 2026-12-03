extends SceneTree
# Captures en jeu : Gong (corps à corps) puis Bulle (dôme de savon), dans la Fête foraine.
var frame := 0; var main
func _shot(name): root.get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").player_hero = "gong"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	var h = main.hero
	if frame == 60:
		h.global_position = Vector3(3, 0.5, 8); main.rig.yaw = 0.3
		var enemy = main.mode.heroes.filter(func(x): return x.team == 1)[0]
		enemy.global_position = Vector3(2.2, 0.5, 5.6)
	if frame == 70:
		h.press(&"fire")
	if frame == 74: _shot("g1_gong")
	if frame == 80:
		h.change_hero(load("res://heroes/bulle.tres"))
		h.model.set_outline_color(load("res://scripts/core/teams.gd").SELF_OUTLINE)
	if frame == 90:
		h.ult_charge = h.data.ult_cost; h.press(&"ultimate")
		main.rig.yaw = 0.0
	if frame == 110: _shot("g2_bulle_dome"); quit()
	return false
