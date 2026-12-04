extends SceneTree
# Capture du changement de héros en partie (nouvel écran de choix par-dessus le jeu).
var frame := 0
var main
func _initialize():
	root.get_node("Game").mode = "match"
	root.get_node("Game").player_hero = "gong"
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 40:
		main.hero_changer.open()
	if frame == 160:
		print("héros dans le groupe : ", get_nodes_in_group("heroes").size())
		root.get_texture().get_image().save_png("user://changer.png"); quit()
	return false
