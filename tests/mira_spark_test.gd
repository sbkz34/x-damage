extends SceneTree
# Mira, Charge étincelle (R3) : charge de 0,45 s sans pouvoir tirer, tir tendu qui explose à l'impact,
# dégâts dégressifs en zone (70 au centre), étincelles au sol qui ralentissent, recharge de 10 s.
var main; var frame := 0; var ok := true; var m; var h; var f; var g; var hp_f := 0; var hp_g := 0; var t0 := 0
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "convoy"; root.get_node("Game").player_hero = "mira"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func aim_at(p: Vector3) -> void:
	var rig = main.rig
	for i in 4:
		var d: Vector3 = (p - rig.aim_origin()).normalized()
		rig.yaw = atan2(-d.x, -d.z); rig.pitch = asin(clampf(d.y, -1, 1)); rig._update_transform()
func _physics_process(_d):
	frame += 1
	match frame:
		3:
			m = main.mode; h = main.hero; m.phase = m.Phase.PLAYING
			check("Mira a une 3e aptitude (R3)", h.abilities.get(&"ability_3") != null and h.data.ability_3.display_name == "Charge étincelle")
			for x in m.heroes:
				if x.team != h.team:
					x.controller.set_physics_process(false); x.controller.set_process(false); x.controller._move = Vector2.ZERO
			var foes: Array = m.heroes.filter(func(x): return x.team != h.team and x.data.frontal_armor == 0.0 and not x.data.guard and not x.data.steady)
			f = foes[0]; g = foes[1]
			h.global_position = Vector3(-12, 0.1, 21)
			f.global_position = Vector3(-12, 0.1, 5); f.velocity = Vector3.ZERO
			g.global_position = Vector3(-9.5, 0.1, 5); g.velocity = Vector3.ZERO
			for x in [f, g]: x.safe = false
		8:
			for x in [f, g]:
				x.hp = x.data.max_hp; x.shield = 0.0; x.velocity = Vector3.ZERO
			hp_f = f.hp; hp_g = g.hp
			aim_at(f.aim_point())
			h.press(&"ability_3"); t0 = frame
		10:
			check("charge en cours", h.abilities[&"ability_3"].is_active())
			check("pas de tir pendant la charge", not h.can_shoot())
			check("aucun dégât pendant la charge", f.hp == hp_f)
		100:
			var df: int = hp_f - f.hp; var dg: int = hp_g - g.hp
			check("touché direct : environ 70 dégâts (%d)" % df, df >= 62 and df <= 70)
			print("voisin : ", g.data.display_name, " pos ", g.global_position.snapped(Vector3.ONE*0.1), " f ", f.global_position.snapped(Vector3.ONE*0.1), " hp ", g.hp, " bouclier ", g.shield)
			check("voisin à 2,5 m : dégâts réduits (%d)" % dg, dg > 25 and dg < df)
			check("tir à nouveau possible", h.can_shoot())
			check("recharge lancée (%.1f s)" % h.abilities[&"ability_3"].cooldown_left, h.abilities[&"ability_3"].cooldown_left > 8.5)
			check("ennemi ralenti par les étincelles", f._slow_t > 0.0 and f._slow >= 0.34)
			var zones: Array = root.find_children("*", "", true, false).filter(func(n): return n.get_script() != null and String(n.get_script().resource_path).ends_with("zone_area.gd"))
			check("zone d'étincelles au sol", zones.size() >= 1)
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
