extends SceneTree
# Tirs à la tête : dégâts multipliés seulement si le tir passe par la tête (os « Head » du modèle),
# signal headshot_hit émis, rien pour les armes sans tir à la tête. Héros visé : argument après « -- »
# (mira par défaut ; essayer zip et bulle). Vérifie aussi le mannequin d'entraînement.
var main; var frame := 0; var ok := true; var h; var f; var hero_id := "mira"; var heads := 0; var hp0 := 0
var mode := "match"; var expected_mult := 1.0
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: hero_id = args[0]
	if args.size() > 1: mode = args[1]
	root.get_node("Game").mode = mode; root.get_node("Game").match_mode = "point"; root.get_node("Game").player_hero = hero_id
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func aim_at(p: Vector3) -> void:
	var rig = main.rig
	for i in 4:
		var d: Vector3 = (p - rig.aim_origin()).normalized()
		rig.yaw = atan2(-d.x, -d.z); rig.pitch = asin(clampf(d.y, -1, 1)); rig._update_transform()
func fire() -> void:
	h.weapon._fire_cd = 0.0; h.weapon.ammo = maxi(h.weapon.ammo, 5); h.weapon._try_fire(true)
func _physics_process(_d):
	frame += 1
	match frame:
		5:
			h = main.hero
			h.weapon.data.spread_deg = 0.0
			expected_mult = h.weapon.data.headshot_mult
			h.headshot_hit.connect(func(_t, _k): heads += 1)
			if mode == "match":
				var m = main.mode; m.phase = m.Phase.PLAYING
				for x in m.heroes:
					if x != h:
						x.controller.set_physics_process(false); x.controller.set_process(false)
				f = m.heroes.filter(func(x): return x.team != h.team and x.data.frontal_armor == 0.0 and not x.data.guard)[0]
				h.global_position = Vector3(0, 0.1, 16); f.global_position = Vector3(0, 0.1, 6); f.safe = false
			else:
				f = main.find_children("*", "AnimatableBody3D", true, false).filter(func(n): return n.has_method("is_head_hit"))[0]
				h.global_position = f.global_position + Vector3(0, 0.1, 9)
		20:
			hp0 = f.hp; aim_at(f.head_point()); fire()
		50:
			var dmg: int = hp0 - f.hp
			var base: int = h.data.weapon.damage * maxi(h.data.weapon.pellets, 1)
			if expected_mult > 1.0:
				check("%s, tête : %d dégâts (attendu %d)" % [h.data.display_name, dmg, roundi(h.data.weapon.damage * expected_mult) * maxi(h.data.weapon.pellets, 1)], dmg == roundi(h.data.weapon.damage * expected_mult) * maxi(h.data.weapon.pellets, 1))
				check("signal tir à la tête", heads >= 1)
			else:
				check("%s, tête : dégâts normaux (%d)" % [h.data.display_name, dmg], dmg == base)
				check("pas de tir à la tête pour cette arme", heads == 0)
			f.hp = f.get("MAX_HP") if mode == "training" else f.data.max_hp
			hp0 = f.hp; aim_at(f.aim_point()); fire()
		80:
			check("%s, torse : %d dégâts normaux" % [h.data.display_name, hp0 - f.hp], hp0 - f.hp == h.data.weapon.damage * maxi(h.data.weapon.pellets, 1))
			check("torse : pas de tir à la tête", heads == (maxi(h.data.weapon.pellets, 1) if expected_mult > 1.0 else 0))
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
