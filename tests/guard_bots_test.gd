extends SceneTree
# 60 s de partie entre bots : les Gong bots utilisent-ils la garde, et parent-ils des coups ?
var main; var frame := 0; var guard_frames := 0; var parries := 0; var blocked := 0; var guards := 0
var was := {}
func _initialize():
	root.get_node("Game").mode = "match"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 2:
		for h in main.mode.heroes:
			h.parried.connect(func(b, _a): parries += 1; blocked += b)
	for h in main.mode.heroes:
		if h.data.guard and h != main.hero:
			if h.is_guarding():
				guard_frames += 1
				if not was.get(h, false): guards += 1
			was[h] = h.is_guarding()
	if frame >= 60 * 120:
		print("gardes : %d, durée moyenne %.2f s, coups parés : %d, dégâts parés : %d" % [guards, guard_frames / 120.0 / maxf(guards, 1), parries, blocked])
		quit()
	return false
