extends SceneTree
# Compte, sur 90 s de partie entre bots, les aptitudes utilisées par chaque héros et les soins.
var main; var frame := 0; var uses := {}; var heals := {}
func _initialize():
	root.get_node("Game").mode = "match"
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 2:
		for h in main.mode.heroes:
			var hh = h
			h.ability_used.connect(func(slot): var k = "%s/%s" % [hh.data.display_name, hh.data.get(String(slot)).display_name]; uses[k] = uses.get(k, 0) + 1)
	if frame % 30 == 0:
		for h in main.mode.heroes:
			if h.data.display_name == "Doc Fizz":
				heals[h.display_name + " ult%"] = snappedf(h.ult_ratio() * 100, 1)
	if frame >= 90 * 120:
		var keys = uses.keys(); keys.sort()
		for k in keys: print(k, " : ", uses[k])
		print(heals)
		quit()
	return false
