extends SceneTree
# Captures : mannequins d'entraînement avec cercle de tête, puis tir à la tête de Mira (marqueur du
# réticule, chiffre orange, cercle qui s'allume) et tir à la tête qui élimine (badge « TIR À LA TÊTE »).
var main; var frame := 0; var h; var f
func _initialize():
	root.get_node("Game").mode = "training"; root.get_node("Game").player_hero = "mira"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func aim_at(p: Vector3) -> void:
	var rig = main.rig
	for i in 4:
		var d: Vector3 = (p - rig.aim_origin()).normalized()
		rig.yaw = atan2(-d.x, -d.z); rig.pitch = asin(clampf(d.y, -1, 1)); rig._update_transform()
func _process(_d):
	frame += 1
	if frame == 5:
		h = main.hero
		h.weapon.data.spread_deg = 0.0
		var dummies: Array = main.find_children("*", "AnimatableBody3D", true, false).filter(func(n): return n.has_method("is_head_hit") and n.strafe_amplitude == 0.0)
		dummies.sort_custom(func(a, b): return a.global_position.distance_to(h.global_position) < b.global_position.distance_to(h.global_position))
		f = dummies[0]
		print("mannequin ", f.global_position, " joueur ", h.global_position)
	if frame == 12:
		h.global_position = f.global_position + Vector3(-1.2, 0.1, 7.5); h.velocity = Vector3.ZERO
	if frame == 20:
		aim_at(f.head_point())
	if frame == 40:
		root.get_texture().get_image().save_png("user://hs_1_cible.png")
		aim_at(f.head_point()); h.weapon._fire_cd = 0.0; h.weapon._try_fire(true)
	if frame == 52:
		root.get_texture().get_image().save_png("user://hs_2_tete.png")
	if frame == 90:
		f.hp = 100; aim_at(f.head_point()); h.weapon._fire_cd = 0.0; h.weapon._try_fire(true)
	if frame == 104:
		root.get_texture().get_image().save_png("user://hs_3_elimination.png"); quit()
	return false
