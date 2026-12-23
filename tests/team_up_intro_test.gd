extends SceneTree
# Présentation des team-ups pendant le compte à rebours. « -- images [convoy] » : captures.
var main; var f := 0; var ok := true; var n := 0; var h; var intro; var mode; var shots := false; var said := false; var done := false
const CASES := [[Vector2i(1560, 720), 1.0], [Vector2i(1280, 720), 1.0], [Vector2i(1560, 720), 1.4], [Vector2i(1280, 720), 1.4], [Vector2i(1560, 720), 0.8]]
var case := 0; var wait := 0; var clash := ""
func check(l: String, c: bool) -> void:
	n += 1; print(("OK    " if c else "ÉCHEC ") + l); if not c: ok = false
func snap(s: String) -> void:
	if shots: root.get_texture().get_image().save_png("user://tu_%s.png" % s)
func _initialize():
	var a := OS.get_cmdline_user_args(); shots = "images" in a
	var g = root.get_node("Game"); g.mode = "match"; g.match_mode = "convoy" if "convoy" in a else "point"; g.player_hero = "gong"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	if main == null or main.get_node_or_null("TeamUps") == null or done: return false
	f += 1
	if f == 1:
		h = main.hero; mode = main.mode; intro = main.find_child("TeamUpIntro", true, false)
		var mates = mode.heroes.filter(func(x): return x.team == h.team and x != h)
		for i in 3: mates[i].change_hero(load("res://heroes/%s.tres" % ["bosco", "zip", "bulle"][i]))
		mates[1].change_hero(load("res://heroes/mira.tres")) ; mates[2].change_hero(load("res://heroes/doc_fizz.tres"))
	if f > 1:
		if intro._t > 1.15 and intro._t < 1.3 and n == 0: check("cartes en route", intro._born.size() == 2); snap("1")
		if intro._t > 1.5 and n == 1: check("choc joué", intro._hit.has("canon")); snap("2")
		if intro._t > 3.0 and n == 2:
			check("Gong + Bosco en premier", intro._cards[0].id == "canon" and intro.is_mine(intro._cards[0]))
			check("Bosco + Mira aussi", intro._cards.any(func(c): return c.id == "vigie") and not intro.is_mine(intro._cards[1]))
			check("annonce vocale demandée", intro._said); check("pas de doublon à droite", main.find_children("*", "CanvasLayer", true, false).filter(func(c): return c.get("_combos") != null)[0]._combos.is_empty())
			snap("3"); h.change_hero(load("res://heroes/zip.tres"))
		if n == 6 and intro._t > 4.2:
			# En tactile : rien ne se recouvre, quelle que soit la forme de l'écran et la taille des boutons
			if case == 0: root.get_node("Controls").touch_mode = true; root.get_node("Controls").input_mode_changed.emit()
			if wait == 0:
				if case < CASES.size():
					root.size = CASES[case][0]; root.get_node("Settings").touch_scale = CASES[case][1]
			wait += 1; intro._t = 4.5; mode.phase_left = 6.0
			if wait < 8: return false
			var bad := ""; var spots: Array = intro.touch.occupied()
			for r in intro.placed:
				for o in spots:
					if r.intersects(o): bad += " carte %s / bouton %s" % [r, o]
				if r.position.x < 0 or r.end.x > intro.size.x: bad += " hors écran %s" % r
			if intro.placed.is_empty() or not intro.touch._hero_button_visible(): bad += " rien d'affiché"
			if bad != "": clash += "\n   %s ×%.1f :%s" % [intro.size, CASES[case][1], bad]
			snap("tactile_%d" % case)
			case += 1; wait = 0
			if case == CASES.size():
				check("tactile : aucune superposition" + clash, clash == ""); intro._t = 5.1; root.get_node("Settings").touch_scale = 1.0
		if intro._t > 5.0 and n == 7:
			check("changement de héros suivi : Soda turbo", intro._cards[0].id == "soda" and not intro._born.has("canon")); snap("4")
			mode.phase_left = 0.05
		if n == 8 and intro._leave >= intro.OUT:
			check("disparaît au départ", not intro.visible); print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); done = true; quit()
	if f > 4000: print("ÉCHEC : trop long"); quit()
	return false
