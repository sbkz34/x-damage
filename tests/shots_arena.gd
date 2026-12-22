extends SceneTree
var main; var frame := 0
func _initialize():
	root.get_node("Game").mode = "training"; root.get_node("Game").player_hero = "gong"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 40: root.get_texture().get_image().save_png("user://arena.png"); quit()
	return false
