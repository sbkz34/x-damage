extends SceneTree
# Fabrique assets/portraits/<héros>.png (buste, fond transparent) à partir des modèles du jeu.
# À relancer si un modèle change :  --rendering-driver vulkan --script tests/render_portraits.gd
const IDS := ["zip", "gong", "mira", "bosco", "doc_fizz", "bulle", "brikk"]
# Centre du visage dans l'image (0 à 1)
const FACE := {zip = Vector2(0.44, 0.37), gong = Vector2(0.36, 0.45), mira = Vector2(0.45, 0.39), bosco = Vector2(0.46, 0.52), doc_fizz = Vector2(0.47, 0.38), bulle = Vector2(0.49, 0.33), brikk = Vector2(0.48, 0.53)}
const HALF := 0.25
var i := -1; var t := 0; var show
func _process(_d):
	t += 1
	if i < 0 or t == 50:
		if i >= 0:
			var img: Image = show._viewport.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			var c: Vector2 = FACE[IDS[i]] * 1024.0
			img = img.get_region(Rect2i(Vector2i(c - Vector2.ONE * HALF * 1024.0), Vector2i.ONE * int(HALF * 2048.0)))
			img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
			img.save_png("res://assets/portraits/%s.png" % IDS[i])
			show.queue_free()
		i += 1; t = 0
		if i >= IDS.size(): quit(); return false
		show = load("res://scripts/ui/hero_showcase.gd").new()
		show.size = Vector2(1024, 1024); root.add_child(show)
		show.show_hero(IDS[i], false); show.turn_speed = 0.0; show._yaw = -0.45
		show._ring_mat.albedo_color.a = 0
	var h = show._hero; var tall: float = h.data.body_height * h.data.model_scale
	show._cam.fov = 26.0
	show._cam.position = Vector3(0, tall * 0.86, 2.75 * tall / 1.8); show._cam.look_at(Vector3(0, tall * 0.80, 0))
	return false
