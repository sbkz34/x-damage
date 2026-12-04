extends SceneTree
# Captures de l'intro à quelques instants clés (temps forcé, sans attendre la musique).
var frame := 0; var intro; var times := [3.0, 6.2, 11.4, 16.0, 21.2, 24.0, 29.5, 31.4]; var i := 0
func _initialize():
	intro = load("res://scenes/intro.tscn").instantiate(); root.add_child(intro)
	(func(): root.get_node("Music").stop(0.0)).call_deferred()
func _process(_d):
	frame += 1
	if frame < 20: return false
	if i >= times.size(): quit(); return false
	var t: float = times[i]
	# Avance le temps de l'intro sans la musique
	intro._t = t
	intro.set_process(false)
	for k in 12:
		intro._update_camera(1.0 / 30.0)
		intro._update_ui()
	if frame % 12 == 0:
		root.get_viewport().get_texture().get_image().save_png("user://intro_%02d.png" % i)
		i += 1
	return false
