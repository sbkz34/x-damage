extends SceneTree
# Récap de mort : dégâts reçus par ennemi (sur 10 s), par source, tirs à la tête, coup fatal ; capture.
var main; var frame := 0; var ok := true; var me; var a; var b
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "point"; root.get_node("Game").player_hero = "zip"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 400 and main.rig.view != 2 and Time.get_ticks_msec() < 60000: frame -= 1 # attend la vue spectateur (60 s max)
	match frame:
		10:
			var m = main.mode; m.phase = m.Phase.PLAYING
			for x in m.heroes:
				if x != main.hero: x.controller.set_physics_process(false); x.controller.set_process(false)
			me = main.hero; me.safe = false
			me.global_position = Vector3(0, 0.1, 12)
			var foes: Array = m.heroes.filter(func(x): return x.team != me.team)
			a = foes[0]; b = foes[1]
			a.global_position = Vector3(-2, 0.1, 4); b.global_position = Vector3(2.5, 0.1, 5)
			main.rig.yaw = PI; main.rig.pitch = -0.1
			# b : une capacité puis deux tirs ; a : un tir à la tête fatal
			b.deal_damage(me, 70, me.aim_point(), false, "Charge étincelle")
			b.deal_damage(me, 18, me.aim_point(), false, "Pistolet")
			b.deal_damage(me, 18, me.aim_point(), false, "Pistolet")
			a.deal_damage(me, 40, me.aim_point(), false, a.data.weapon.display_name)
			a.deal_damage(me, 999, me.head_point(), true, a.data.weapon.display_name)
		12:
			var r: Dictionary = me.death_recap
			check("mort", not me.alive)
			check("tueur : %s" % a.display_name, r.killer == a)
			check("coup fatal : arme du tueur, tir à la tête", r.final_source == a.data.weapon.display_name and r.final_headshot)
			check("deux ennemis dans le récap", r.lines.size() == 2)
			var lb: Dictionary = r.lines.filter(func(l): return l.attacker == b)[0]
			check("%s : 106 dégâts (Charge 70, Pistolet 36)" % b.display_name, lb.total == 106 and lb.sources["Charge étincelle"] == 70 and lb.sources["Pistolet"] == 36)
			var la: Dictionary = r.lines.filter(func(l): return l.attacker == a)[0]
			check("%s : 1 tir à la tête" % a.display_name, la.heads == 1)
		24:
			if DisplayServer.get_name() == "headless":
				print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit(); return false
			root.get_texture().get_image().save_png("user://death_recap.png")
		400:
			root.get_texture().get_image().save_png("user://death_recap_spect.png")
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
