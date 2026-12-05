extends SceneTree
# Capture du menu des options ouvert en partie (onglet par défaut, puis un autre onglet).
var main; var frame := 0; var opts
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "point"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 20:
		for c in main.get_children():
			if c.get_script() and String(c.get_script().resource_path).ends_with("options_menu.gd"): opts = c
		opts._toggle()
	if frame == 40:
		root.get_texture().get_image().save_png("user://options_1.png")
		if opts.has_method("_switch_tab"): opts._switch_tab(1)
		else: for i in 4: opts._navigate("menu_down")
	if frame == 60:
		root.get_texture().get_image().save_png("user://options_2.png")
		if opts.has_method("_switch_tab"): opts._switch_tab(5); opts._selected = 1; root.get_node("Settings").enemy_outline = 1; opts._refresh()
	if frame == 80:
		root.get_texture().get_image().save_png("user://options_3.png")
		opts._switch_tab(2); opts._refresh()
	if frame == 100:
		root.get_node("Settings").enemy_outline = 0
		opts._selected = opts._rows().size() + 2; opts._press_button("quit")
	if frame == 110:
		root.get_texture().get_image().save_png("user://options_4.png"); quit()
	return false
