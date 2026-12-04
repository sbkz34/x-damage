extends SceneTree
# Captures de l'écran de choix du héros (Gong, puis Mira).
var frame := 0; var hs
func _initialize():
	root.get_node("Game").player_hero = "gong"
	hs = load("res://scripts/ui/hero_select.gd").new()
	root.add_child(hs)
func _process(_d):
	frame += 1
	if frame == 40:
		root.get_viewport().get_texture().get_image().save_png("user://choix_heros.png")
		hs._selected = 4; hs._refresh()
	if frame == 80:
		root.get_viewport().get_texture().get_image().save_png("user://choix_heros2.png"); quit()
	return false
