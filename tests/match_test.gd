extends SceneTree
# Partie 4v4 simulée (bots contre bots, le joueur reste au spawn) : vérifie navigation, combats,
# capture, pourcentages et manches.
var main; var frame := 0; var kills := 0; var t0 := 0
const SECONDS := 140
func _initialize():
	root.get_node("Game").mode = "match"
	t0 = Time.get_ticks_msec()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 2:
		main.mode.kill_feed.connect(func(k, v): kills += 1)
		main.mode.round_over.connect(func(w): print("  -> manche gagnée par l'équipe ", w, " à ", frame / 120, " s"))
	if frame % 1200 == 0:
		var m = main.mode
		var alive := [0, 0]
		for h in m.heroes: if h.alive: alive[h.team] += 1
		var near := 0
		for h in m.heroes:
			if h != main.hero and h.alive and Vector2(h.global_position.x, h.global_position.z).length() < 8: near += 1
		print("t=", frame / 120, "s phase=", m.phase, " proprio=", m.owner_team, " %=", [snappedf(m.percent[0], 1), snappedf(m.percent[1], 1)],
			" manches=", m.rounds, " sur le point=", m.on_point, " près du point=", near, " vivants=", alive, " éliminations=", kills)
	if frame >= SECONDS * 120:
		print("durée réelle: ", (Time.get_ticks_msec() - t0) / 1000.0, " s pour ", SECONDS, " s de jeu")
		quit()
	return false
