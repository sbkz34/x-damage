extends SceneTree
# Capture du menu principal.
var frame := 0
func _initialize():
	root.add_child(load("res://scenes/menu.tscn").instantiate())
func _process(_d):
	frame += 1
	if frame == 20:
		root.get_viewport().get_texture().get_image().save_png("user://menu.png"); quit()
	return false
