extends SceneTree
# Planche de Gong qui frappe en continu, vu de face (une image toutes les 50 ms).
var main; var frame := 0; var h; var cam: Camera3D; var n := 0
func _initialize():
	root.get_node("Game").mode = "training"; root.get_node("Game").player_hero = "gong"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 5:
		h = main.hero
		cam = Camera3D.new(); root.add_child(cam)
	if frame < 40: return false
	if cam:
		var fwd: Vector3 = -h.global_basis.z
		cam.global_position = h.global_position + fwd * 2.6 + h.global_basis.x * 1.2 + Vector3.UP * 1.5
		cam.look_at(h.global_position + Vector3.UP * 1.1); cam.fov = 45; cam.current = true
	if frame < 60: return false
	if h.weapon._fire_cd <= 0.0: h.weapon._try_fire(true)
	if frame >= 50 and (frame - 50) % 2 == 0 and n < 16:
		root.get_texture().get_image().save_png("user://punch_%02d.png" % n); n += 1
	if n >= 16: quit()
	return false
