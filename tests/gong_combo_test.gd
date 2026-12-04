extends SceneTree
# Gong : enchaînement gauche (44), droite (44), crochet (70, repousse) ; Uppercut à 60, guidé vers
# un ennemi un peu décalé du réticule.
var main; var frame := 0; var ok := true; var m; var h; var f; var hp0 := 0
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "convoy"; root.get_node("Game").player_hero = "gong"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func aim_at(p: Vector3) -> void:
	var rig = main.rig
	for i in 4:
		var d: Vector3 = (p - rig.aim_origin()).normalized()
		rig.yaw = atan2(-d.x, -d.z); rig.pitch = asin(clampf(d.y, -1, 1)); rig._update_transform()
func punch() -> int:
	f.hp = f.data.max_hp; f.shield = 0.0; hp0 = f.hp
	f.global_position = h.global_position + Vector3(0, 0, -2.0); f.velocity = Vector3.ZERO; f.safe = false
	aim_at(f.aim_point())
	h.weapon._fire_cd = 0.0
	h.weapon._try_fire(false)
	return hp0 - f.hp
func _physics_process(_d):
	frame += 1
	match frame:
		3:
			m = main.mode; h = main.hero; m.phase = m.Phase.PLAYING
			for x in m.heroes:
				if x != h: # tous figés (les bots alliés tireraient aussi sur la cible)
					x.controller.set_physics_process(false); x.controller.set_process(false); x.controller._move = Vector2.ZERO
			f = m.heroes.filter(func(x): return x.team != h.team and x.data.frontal_armor == 0.0 and not x.data.guard and not x.data.steady)[0]
			h.global_position = Vector3(-12, 0.1, 21)
		10:
			var dd := punch()
			check("1er coup (gauche) : 44 (%d)" % dd, dd == 44 and h.weapon.combo_step == 0)
		20: check("2e coup (droite) : 44 (%d)" % punch(), hp0 - f.hp == 44 and h.weapon.combo_step == 1)
		35:
			check("3e coup (crochet) : 70 (%d)" % punch(), hp0 - f.hp == 70 and h.weapon.combo_step == 2)
		37: check("le crochet repousse", f.velocity.length() > 3.0)
		200: check("enchaînement remis à zéro après une pause : 44 (%d)" % punch(), hp0 - f.hp == 44 and h.weapon.combo_step == 0)
		210:
			# Uppercut : ennemi à 4 m, décalé de 25° du réticule
			h.global_position = Vector3(-12, 0.1, 21); h.velocity = Vector3.ZERO
			f.hp = f.data.max_hp; f.shield = 0.0; hp0 = f.hp
			f.global_position = Vector3(-12 + 4.0 * sin(deg_to_rad(25)), 0.1, 21 - 4.0 * cos(deg_to_rad(25))); f.velocity = Vector3.ZERO
			main.rig.yaw = 0.0; main.rig.pitch = 0.0; main.rig._update_transform()
			h.abilities[&"ability_2"].activate()
		260:
			check("Uppercut guidé : 60 dégâts (%d)" % (hp0 - f.hp), hp0 - f.hp == 60)
			# Riposte : une garde sans coup paré ne donne rien
			root.get_node("Controls").touch_guard = true
		264:
			check("en garde", h.is_guarding())
			root.get_node("Controls").touch_guard = false
		268:
			check("garde sans coup paré : pas de riposte", h.riposte_ratio() == 0.0 and h.fire_interval_mult() == 1.0)
			h._guard_cd = 0.0
			root.get_node("Controls").touch_guard = true
		272:
			f.deal_damage(h, 40, h.global_position)
		276:
			root.get_node("Controls").touch_guard = false
		280:
			check("coup paré puis garde relâchée : riposte active", h.riposte_ratio() > 0.9)
			h.weapon._last_melee_ms = -100000
			punch()
			check("intervalle pendant la riposte : %.3f s (normal %.3f s)" % [h.weapon.last_interval, h.data.weapon.fire_interval * 0.92],
				absf(h.weapon.last_interval - h.data.weapon.fire_interval * 0.92 / 1.5) < 0.001)
		280 + 250:
			check("riposte terminée au bout de 2 s", h.riposte_ratio() == 0.0)
			h.weapon._last_melee_ms = -100000
			punch()
			check("cadence normale ensuite", absf(h.weapon.last_interval - h.data.weapon.fire_interval * 0.92) < 0.001)
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
