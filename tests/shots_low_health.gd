extends SceneTree
# Captures de l'alerte PV bas en partie : 30 % des PV, puis 10 % au moment d'un battement de cœur.
var main; var frame := 0; var h; var fx
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "point"; root.get_node("Game").player_hero = "zip"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 5:
		h = main.hero
		main.mode.phase = main.mode.Phase.PLAYING
		h.global_position = Vector3(2, 0.1, 14)
		main.rig.yaw = 0.0; main.rig.pitch = -0.05
		fx = main.find_children("*", "ColorRect", true, false).filter(func(n): return n.get_script() and String(n.get_script().resource_path).ends_with("low_health_fx.gd"))[0]
		h.hp = int(h.data.max_hp * 0.3)
	if frame == 90:
		root.get_texture().get_image().save_png("user://lowhp_30.png")
		h.hp = int(h.data.max_hp * 0.1)
	if frame > 160 and fx._pulse > 0.9:
		root.get_texture().get_image().save_png("user://lowhp_10.png"); quit()
	if frame > 400: quit()
	return false
