extends SceneTree
# Bosco : tromblon (plombs), grappin (tire l'ennemi, pas un autre Bosco), ciré (bouclier + vitesse),
# raz-de-marée (blesse, emporte, ralentit, continue après la mort du héros), passif pied marin.
var main; var frame := 0; var ok := true; var m; var h; var foes := []; var hp0 := {}
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "convoy"; root.get_node("Game").player_hero = "bosco"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func aim_at(p: Vector3) -> void:
	var rig = main.rig
	for i in 4:
		var d: Vector3 = (p - rig.aim_origin()).normalized()
		rig.yaw = atan2(-d.x, -d.z); rig.pitch = asin(clampf(d.y, -1, 1))
		rig._update_transform()
func place(f, pos: Vector3) -> void:
	f.global_position = pos; f.velocity = Vector3.ZERO
	hp0[f] = f.hp
func _physics_process(_d):
	frame += 1
	match frame:
		3:
			m = main.mode; h = main.hero
			m.phase = m.Phase.PLAYING
			check("Bosco est un tank avec pied marin", h.data.role == 0 and h.data.steady)
			for x in m.heroes:
				if x.team != h.team:
					foes.append(x)
					x.controller.set_physics_process(false); x.controller.set_process(false)
					x.controller._move = Vector2.ZERO; x.controller._fire = false
			h.global_position = Vector3(-12, 0.1, 21)
			h.hp = h.data.max_hp
		10:
			var f = foes.filter(func(x): return not x.data.steady)[0]
			place(f, Vector3(-12, 0.1, 15.5))
			aim_at(f.aim_point())
		14:
			var f = foes.filter(func(x): return not x.data.steady)[0]
			hp0[f] = f.hp
			h.weapon._try_fire(false)
			check("tromblon : %d dégâts à 5,5 m (8 plombs × 9)" % (hp0[f] - f.hp - 0), hp0[f] - f.hp >= 36)
			place(f, Vector3(-12, 0.1, 8.0))
			f.hp = f.data.max_hp
			hp0[f] = f.hp
		18:
			var f = foes.filter(func(x): return not x.data.steady)[0]
			aim_at(f.aim_point())
			h.abilities[&"ability_1"].activate()
		130:
			var f = foes.filter(func(x): return not x.data.steady)[0]
			var d: float = f.global_position.distance_to(h.global_position)
			check("grappin : ennemi tiré devant Bosco (%.1f m)" % d, d < 3.6)
			check("grappin : dégâts (%d)" % (hp0[f] - f.hp), hp0[f] - f.hp >= 25)
			check("grappin : l'ancre est revenue", not h.abilities[&"ability_1"].is_active())
			# Ciré de tempête

			h.press(&"ability_2")
		134:
			check("ciré : bouclier de 200 (%.0f) et vitesse x1,25" % h.shield, h.shield >= 199.0 and h.buff_left() > 0.0)

		140:
			# Passif : ni projection ni ralentissement
			var v: Vector3 = h.velocity
			h.knockback(Vector3(0, 8, 20))
			h.apply_slow(0.5, 3.0)
			check("pied marin : pas de projection", h.velocity.distance_to(v) < 0.01)
			check("pied marin : pas de ralentissement", h._slow_t <= 0.0)
		150:
			# Vague : deux ennemis devant
			var pair = foes.filter(func(x): return not x.data.steady and x.data.role != 0).slice(0, 2)
			place(pair[0], Vector3(-12, 0.1, 15.0))
			place(pair[1], Vector3(-10.5, 0.1, 11.0))
			for x in pair: x.hp = x.data.max_hp; hp0[x] = x.hp
			aim_at(Vector3(-12, 1.2, 0))
			h.abilities[&"ultimate"].activate()
		152:
			h.take_hit(5000, h.global_position, null) # Bosco meurt : la vague doit continuer
		290:
			var pair = foes.filter(func(x): return not x.data.steady and x.data.role != 0).slice(0, 2)
			for x in pair:
				check("vague : %s touché (%d dégâts), ralenti" % [x.display_name, hp0[x] - x.hp], hp0[x] - x.hp >= 85 and x._slow_t > 0.0)
			check("vague : %s emporté loin (z=%.1f)" % [pair[0].display_name, pair[0].global_position.z], pair[0].global_position.z < 13.5)
		300:
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
