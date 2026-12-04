extends SceneTree
# L'intro se lance, ne plante pas, et un appui la passe vers le menu principal.
var frame := 0
func _initialize():
	change_scene_to_file("res://scenes/intro.tscn")
func _process(_d):
	frame += 1
	if frame == 240:
		print("intro en cours : ", current_scene.name, " héros sur scène : ", current_scene._heroes.size())
		var e := InputEventKey.new(); e.keycode = KEY_SPACE; e.pressed = true
		root.push_input(e)
	if frame == 300:
		print("après appui : ", current_scene.name)
		print("RÉSULTAT : ", "tout est bon" if current_scene.name == "Menu" else "échec"); quit()
	return false
