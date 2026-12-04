extends SceneTree
# Partie complète en Convoi entre bots (le joueur reste dans sa base) : progression du convoi,
# points de passage, fin des manches, vainqueur.
var main; var frame := 0; var m
var events := []
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "convoy"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 1:
		m = main.mode
		m.checkpoint_reached.connect(func(t, i): events.append("t=%d s : point de passage %d franchi par l'équipe %d" % [frame / 120, i + 1, t]))
		m.attack_over.connect(func(t, d, full): events.append("t=%d s : fin de l'attaque de l'équipe %d : %.1f m / %.1f%s" % [frame / 120, t, d, m.length, " (livré)" if full else ""]))
		m.match_over.connect(func(w): events.append("t=%d s : victoire de l'équipe %d" % [frame / 120, w]))
		print("parcours : %.1f m, points de passage : %s, premier attaquant : %d" % [m.length, m.checkpoints, m.first_attacker])
	if frame % (120 * 15) == 0:
		print("t=%3d s phase=%d manche=%d attaque=%d convoi=%.1f m temps=%.0f s pousseurs=%d bloqueurs=%d vivants=%s" % [frame / 120, m.phase, m.round_number, m.attacker, m.progress, m.time_left, m.pushers, m.blockers,
			[m.heroes.filter(func(h): return h.team == 0 and h.alive).size(), m.heroes.filter(func(h): return h.team == 1 and h.alive).size()]])
	if m == null or m.phase == m.Phase.MATCH_END or frame > 120 * 600:
		for e in events: print(e)
		print("durée : %d s, résultat : %s / %s" % [frame / 120, m.reached, m.duration])
		quit()
	return false
