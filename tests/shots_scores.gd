extends SceneTree
# Captures : tableau des scores en partie, puis écran de fin.
var frame := 0; var main
func _shot(name): root.get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
func _initialize():
	root.get_node("Game").mode = "match"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 400:
		# statistiques d'exemple pour remplir les tableaux
		var i := 0
		for h in main.stats.lines:
			var l = main.stats.lines[h]
			l.kills = (i * 3) % 7; l.deaths = (i * 5) % 6; l.assists = (i * 2) % 9
			l.damage = 800 + i * 637 % 3000; l.healing = 2400 if h.data.display_name == "Doc Fizz" else 0
			l.point_time = 20 + i * 11
			i += 1
		main.scoreboard.touch_open = true
	if frame == 405: _shot("s1_tableau")
	if frame == 406:
		main.scoreboard.touch_open = false
		main.mode.winner = 0; main.mode.rounds = [2, 1]
		var r = load("res://scripts/ui/match_results.gd").new()
		r.stats = main.stats; r.mode = main.mode; r.viewer = main.hero
		main.add_child(r)
	if frame == 440: _shot("s2_fin_de_partie"); quit()
	return false
