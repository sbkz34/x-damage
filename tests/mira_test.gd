extends SceneTree
# Mira : lunette (zoom, +50 % de dégâts), fléchette (repère, +15 %, silhouette à travers les murs),
# ressort (bond vertical), ultime (tous les ennemis repérés, munitions illimitées).
var main; var frame := 0; var ok := true; var m; var h; var f; var controls; var hp0 := 0; var y0 := 0.0
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "convoy"; root.get_node("Game").player_hero = "mira"
	controls = root.get_node("Controls")
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func aim_at(p: Vector3) -> void:
	var rig = main.rig
	for i in 4:
		var d: Vector3 = (p - rig.aim_origin()).normalized()
		rig.yaw = atan2(-d.x, -d.z); rig.pitch = asin(clampf(d.y, -1, 1)); rig._update_transform()
func shoot() -> int:
	f.hp = f.data.max_hp; f.shield = 0.0
	hp0 = f.hp
	aim_at(f.aim_point())
	h.weapon._fire_cd = 0.0
	h.weapon._try_fire(false)
	return hp0 - f.hp
func _physics_process(_d):
	frame += 1
	match frame:
		3:
			m = main.mode; h = main.hero; m.phase = m.Phase.PLAYING
			check("Mira est une DPS avec lunette", h.data.role == 1 and h.data.scope_fov > 0.0)
			for x in m.heroes:
				if x.team != h.team:
					x.controller.set_physics_process(false); x.controller.set_process(false); x.controller._move = Vector2.ZERO
			f = m.heroes.filter(func(x): return x.team != h.team and x.data.frontal_armor == 0.0 and not x.data.guard)[0]
			h.global_position = Vector3(-12, 0.1, 21)
			f.global_position = Vector3(-12, 0.1, 9); f.velocity = Vector3.ZERO
		6:
			check("carabine sans lunette : 60 (%d)" % shoot(), hp0 - f.hp == 60)
			controls.touch_guard = true
		40:
			check("lunette active", h.is_scoped())
			check("zoom de la caméra (champ %.0f°)" % main.rig.camera.fov, main.rig.camera.fov < 45.0)
			check("carabine à la lunette : 90 (%d)" % shoot(), hp0 - f.hp == 90)
			controls.touch_guard = false
		44:
			f.hp = f.data.max_hp; hp0 = f.hp
			aim_at(f.aim_point())
			h.abilities[&"ability_2"].activate()
			check("fléchette : ennemi repéré", f.is_marked())
			check("fléchette : 20 dégâts + 15 %% (%d)" % (hp0 - f.hp), hp0 - f.hp == 23)
		46:
			check("repéré : silhouette à travers les murs", f.model._xray != null and f.model.find_children("*", "MeshInstance3D", true, false)[0].material_overlay != null)
			check("repéré : tir sans lunette 69 (%d)" % shoot(), hp0 - f.hp == 69)
		50:
			y0 = h.global_position.y
			h.abilities[&"ability_1"].activate()
		125:
			check("ressort : bond de %.1f m" % (h.global_position.y - y0), h.global_position.y - y0 > 3.0)
		200:
			for x in m.heroes: x._mark_t = 0.0
			h.ult_charge = h.data.ult_cost
			h.press(&"ultimate")
		204:
			var enemies = m.heroes.filter(func(x): return x.team != h.team and x.alive)
			check("ultime : %d ennemis repérés" % enemies.filter(func(x): return x.is_marked()).size(), enemies.all(func(x): return x.is_marked()))
			check("ultime : munitions illimitées", h.has_infinite_ammo())
		210:
			controls.touch_mode = true
			controls.input_mode_changed.emit()
		212:
			var touch = main.get_children().filter(func(c): return c.has_signal("hero_change_requested"))[0]
			check("bouton tactile de lunette", touch._buttons().has("guard"))
		1000:
			check("fin du repérage : silhouette retirée", not f.is_marked() and f.model.find_children("*", "MeshInstance3D", true, false)[0].material_overlay == null)
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
