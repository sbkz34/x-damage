extends SceneTree
# Contour retiré sur un corps au sol (et le liseré rouge des ennemis), remis au respawn.
var main; var frame := 0; var ok := true; var f
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func outlined(h) -> int:
	return h.model._outlined.filter(func(m): return m.next_pass != null).size()
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "point"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _physics_process(_d):
	frame += 1
	match frame:
		10:
			var m = main.mode; m.phase = m.Phase.PLAYING
			f = m.heroes.filter(func(x): return x.team != main.hero.team)[0]
			check("vivant : contour sur %d matériaux" % outlined(f), outlined(f) > 0 and outlined(f) == f.model._outlined.size())
			f.safe = false
			main.hero.deal_damage(f, 9999, f.aim_point())
		20:
			check("mort au sol : plus aucun contour", not f.alive and outlined(f) == 0)
		40:
			f.respawn(main.mode.spawn_point(f.team, 0), 0.0)
		50:
			check("respawn : contour revenu", f.alive and outlined(f) == f.model._outlined.size())
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
