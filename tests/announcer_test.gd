extends SceneTree
# Annonces vocales et répliques d'ultimes : quelles voix partent pendant une partie simulée ?
var frame := 0; var main; var heard := []; var ults := 0
func _initialize():
	root.get_node("Game").mode = "match"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 3:
		var ann = main.get_children().filter(func(c): return c.has_method("say"))[0]
	if frame > 3:
		var ann = main.get_children().filter(func(c): return c.has_method("say"))[0]
		var st = ann._player.stream
		if st != null and (heard.is_empty() or heard[-1] != st):
			heard.append(st)
			print("t=%3d s  annonce : %s" % [frame / 120, st.get_stream(0).resource_path.get_file()])
		elif st != null and ann._player.playing == false and ann._queue.size() > 0:
			pass
		for n in main.find_children("*", "AudioStreamPlayer3D", true, false) + main.find_children("*", "AudioStreamPlayer", true, false):
			if n.stream is AudioStreamRandomizer and n.playing and not n.has_meta("seen"):
				var s0 = n.stream.get_stream(0)
				if s0 and s0.resource_path.get_file().begins_with("ult_"):
					n.set_meta("seen", true)
					print("t=%3d s  réplique d'ultime : %s" % [frame / 120, s0.resource_path.get_file()])
	if frame >= 120 * 150:
		quit()
	return false
