extends SceneTree
# Capture de l'écran de choix du héros.
var frame := 0
func _initialize():
	var hs = load("res://scripts/ui/hero_select.gd").new()
	root.add_child(hs)
func _process(_d):
	frame += 1
	if frame == 20:
		root.get_viewport().get_texture().get_image().save_png("user://choix_heros.png"); quit()
	return false
