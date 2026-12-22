extends SceneTree
# Compte à rebours, portes, zones protégées, changement de héros et commandes tactiles.
var frame := 0
var main
var ok := true

func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label)
	if not cond: ok = false

func _initialize():
	root.get_node("Game").mode = "match"
	root.get_node("Game").player_hero = "zip"
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	# Positions données en coordonnées de l'interface : converties en coordonnées de la fenêtre
	var e := InputEventScreenTouch.new(); e.index = index; e.position = root.get_final_transform() * pos; e.pressed = pressed
	root.push_input(e)

func _drag(index: int, pos: Vector2, rel: Vector2) -> void:
	var xf := root.get_final_transform()
	var e := InputEventScreenDrag.new(); e.index = index; e.position = xf * pos; e.relative = xf.basis_xform(rel)
	root.push_input(e)

func _process(_d):
	frame += 1
	var hero = main.hero
	var mode = main.mode
	match frame:
		60:
			check("compte à rebours au départ (phase SETUP)", mode.phase == mode.Phase.SETUP)
			check("joueur dans sa base, protégé", hero.safe)
			check("changement de héros permis", main.hero_changer.can_change())
			var hp: int = hero.hp
			var enemy = mode.heroes.filter(func(h): return h.team == 1)[0]
			enemy.deal_damage(hero, 80, hero.global_position)
			check("aucun dégât dans la base", hero.hp == hp)
			# Portes fermées : on pousse le joueur vers la sortie centrale
			hero.global_position = Vector3(0, 0.05, 37.5)
		61:
			main.hero_changer.open()
			check("menu de héros ouvert, contrôle bloqué", hero.input_locked)
			main.hero_changer._on_chosen("brikk")
			check("héros changé sur place en Brikk", hero.data.display_name == "Brikk" and hero.hp == hero.data.max_hp)
			check("arme de Brikk en main", hero.weapon.data.display_name == hero.data.weapon.display_name)
			check("contrôle rendu", not hero.input_locked)
		62:
			check("icônes du HUD mises à jour", main.get_children().filter(func(c): return c.has_method("icon_rect"))[0]._icons[&"ability_1"].ability_name == hero.data.ability_1.display_name)
		300:
			# 2,5 s à marcher contre la porte fermée
			pass
		1300:
			check("compte à rebours fini (phase LOCKED)", mode.phase == mode.Phase.LOCKED)
			# Un ennemi téléporté dans la base bleue est repoussé et blessé
			var enemy = mode.heroes.filter(func(h): return h.team == 1 and h.alive)[0]
			enemy.set_meta("hp0", enemy.hp)
			enemy.global_position = Vector3(0, 0.05, 44)
			set_meta("enemy", enemy)
		1360:
			var enemy = get_meta("enemy")
			check("ennemi repoussé hors de la base (z=%.1f)" % enemy.global_position.z, enemy.global_position.z < 44.0 - 3.0)
			check("ennemi blessé (%d -> %d)" % [enemy.get_meta("hp0"), enemy.hp], enemy.hp < enemy.get_meta("hp0") or not enemy.alive)
		1400:
			# Commandes tactiles
			root.get_node("Controls").touch_mode = true
			root.get_node("Controls").input_mode_changed.emit()
			hero.global_position = Vector3(0, 0.05, 20)
			hero.weapon.refill()
			var mate = mode.heroes.filter(func(h): return h.team == hero.team and h.data.role == 2)[0]
			mate.change_hero(load("res://heroes/bulle.tres")) # combo : une 4e icône à l'écran
		1402:
			var touch = main.get_children().filter(func(c): return c.has_signal("hero_change_requested"))[0]
			check("commandes tactiles affichées", touch.visible)
			var ammo: int = hero.weapon.ammo
			var fire_pos: Vector2 = touch._buttons()["fire"][0]
			_touch(0, fire_pos, true)
			check("tir au doigt immédiat", hero.weapon.ammo < ammo)
			var yaw: float = main.rig.yaw
			_drag(0, fire_pos + Vector2(-60, 0), Vector2(-60, 0))
			check("visée en glissant sur le bouton de tir", absf(main.rig.yaw - yaw) > 0.1)
			_touch(0, fire_pos, false)
			check("tir relâché", not root.get_node("Controls").touch_fire)
			_touch(1, Vector2(200, 500), true)
			_drag(1, Vector2(200, 420), Vector2(0, -80))
			check("joystick vers l'avant", root.get_node("Controls").get_move().y < -0.9)
			_touch(1, Vector2(200, 420), false)
			check("joystick relâché", root.get_node("Controls").get_move() == Vector2.ZERO)
			var rect: Rect2 = touch.hud.icon_rect(&"ability_1")
			check("icône d'aptitude touchable", rect.has_area())
			_touch(2, rect.get_center(), true)
			_touch(2, rect.get_center(), false)
		1410:
			check("aptitude 1 lancée au doigt", hero.abilities[&"ability_1"].cooldown_left > 0.0)
		1420:
			# Mort, puis choix d'un héros appliqué à la réapparition
			hero.take_hit(5000, hero.global_position, null)
			check("joueur mort", not hero.alive)
			check("changement permis mort", main.hero_changer.can_change())
			main.hero_changer.open()
			main.hero_changer._on_chosen("doc_fizz")
			check("choix mémorisé pour la réapparition", hero.pending_data != null and hero.data.display_name == "Brikk")
		2500:
			check("réapparu en Doc Fizz", hero.alive and hero.data.display_name == "Doc Fizz" and hero.pending_data == null)
			check("réapparu dans sa base", hero.safe)
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué")
			quit()
	if frame > 61 and frame < 1290:
		# marche vers la sortie (-z)
		root.get_node("Controls").touch_move = Vector2(0, -1)
	if frame == 1290:
		root.get_node("Controls").touch_move = Vector2.ZERO
	if frame == 1150:
		check("bloqué par la porte pendant le compte à rebours (z=%.1f)" % hero.global_position.z, hero.global_position.z > 36.0)
	return false
