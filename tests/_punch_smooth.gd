extends SceneTree
# Mesure la fluidité des coups de Gong en frappe continue : recul maximal d'un poing d'une image à l'autre.
var main; var frame := 0; var h; var prev := {}; var max_back := 0.0; var max_fwd := 0.0; var punches := 0; var jumps := 0
func _initialize():
	root.get_node("Game").mode = "training"; root.get_node("Game").player_hero = "gong"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func ext(bone: String) -> float:
	var sk: Skeleton3D = h.model.skeleton
	var p := sk.get_bone_global_pose(sk.find_bone(bone)).origin
	var c := sk.get_bone_global_pose(sk.find_bone("spine_03")).origin
	return Vector2(p.x - c.x, p.z - c.z).length()
func _process(_d):
	frame += 1
	if frame == 5: h = main.hero
	if frame < 30: return false
	if frame < 30 + 240:
		if h.weapon._fire_cd <= 0.0 and h.weapon._try_fire(true): punches += 1
		for b in ["hand_l", "hand_r"]:
			var e := ext(b)
			if prev.has(b) and frame > 32:
				var d: float = e - prev[b]
				max_back = maxf(max_back, -d); max_fwd = maxf(max_fwd, d)
				if -d > 0.09: jumps += 1
			prev[b] = e
		return false
	print("coups : %d  recul max par image : %.3f m  avance max : %.3f m  sauts brusques (>9 cm) : %d" % [punches, max_back, max_fwd, jumps])
	quit()
	return false
