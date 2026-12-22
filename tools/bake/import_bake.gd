extends SceneTree
# Assemble les sorties brutes de lightbake en ressources Godot : -- fete /tmp/fete_bake
func _process(_d):
	var a := OS.get_cmdline_user_args()
	var dst := "res://assets/bake/%s_" % a[0]
	for v in ["gi_a", "gi_b"]:
		var raw := FileAccess.get_file_as_bytes("%s/%s.u8" % [a[1], v])
		# Volume enregistré comme une bande d'image (les tranches les unes sous les autres), remonté en 3D au chargement
		ResourceSaver.save(Image.create_from_data(144, 24 * 208, false, Image.FORMAT_RGBA8, raw), dst + v + ".res", ResourceSaver.FLAG_COMPRESS)
	var sun := Image.create_from_data(2048, 2048, false, Image.FORMAT_RF, FileAccess.get_file_as_bytes(a[1] + "/sun.f32"))
	sun.convert(Image.FORMAT_RH)
	ResourceSaver.save(ImageTexture.create_from_image(sun), dst + "sun.res", ResourceSaver.FLAG_COMPRESS)
	var ao := Image.create_from_data(864, 1248, false, Image.FORMAT_R8, FileAccess.get_file_as_bytes(a[1] + "/ao.u8"))
	ResourceSaver.save(ImageTexture.create_from_image(ao), dst + "ao.res", ResourceSaver.FLAG_COMPRESS)
	print("dbg importé"); quit()
	return false
