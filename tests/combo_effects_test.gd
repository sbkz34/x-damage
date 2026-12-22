extends SceneTree
# Effet réel de chacun des combos d'équipe, lancé par le bouton R3, sur le vrai terrain.
var main; var frame := 0; var ok := true; var mode; var T; var i := -1; var t := 0; var h; var foe; var mate; var before := {}
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "point"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func start() -> void:
	i += 1; t = 0
	if i >= T.LIST.size():
		print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit(); return
	var c = T.LIST[i]
	for x in mode.heroes:
		x.controller.set_physics_process(false); x.controller.set_process(false); x.velocity = Vector3.ZERO
		x.global_position = Vector3(20 + randf(), 0.1, 20 + randf())
	var ours = mode.heroes.filter(func(x): return x.team == main.hero.team)
	h = main.hero; mate = ours.filter(func(x): return x != h)[0]; foe = mode.heroes.filter(func(x): return x.team != h.team)[0]
	h.change_hero(load("res://heroes/%s.tres" % c.star)); mate.change_hero(load("res://heroes/%s.tres" % c.anchor))
	h.global_position = Vector3(0, 0.1, 17); mate.global_position = Vector3(1.0, 0.1, 15.5); foe.global_position = Vector3(0, 0.1, 10.0)
	main.rig.yaw = 0.0; main.rig.pitch = -0.1
	for x in [h, mate, foe]: x.safe = false
func _physics_process(_d):
	frame += 1
	if frame == 10:
		T = load("res://scripts/core/team_ups.gd"); mode = main.mode; mode.phase = mode.Phase.PLAYING; mode.phase_left = 9999.0; start()
	if i < 0 or i >= T.LIST.size(): return false
	t += 1
	var c = T.LIST[i]
	foe.safe = false
	if t == 20:
		check("%s : aptitude présente" % c.name, h.combo.get("id", "") == c.id and h.abilities[&"ability_3"] != null)
		mate.hp = 80; h.hp = 100; foe.hp = foe.data.max_hp
		before = {mate = mate.hp, foe = foe.hp, me = h.hp, speed = h.global_position}
		if c.id == "canon": main.rig.pitch = -0.12
		h.press(&"ability_3")
	if t == 30:
		match c.id:
			"soda": check("munitions illimitées et vitesse +30 %", h.has_infinite_ammo() and is_equal_approx(h._buff_speed, 1.3))
			"bulle": check("150 de bouclier et vitesse +20 %% (%d)" % h.shield, h.shield > 140 and is_equal_approx(h._buff_speed, 1.2))
			"vigie": check("tous les ennemis repérés, aucun renfort sur Bosco", mode.heroes.all(func(x): return x.team == h.team or not x.alive or x.is_marked()) and h.buff_left() == 0.0)
	mate.global_position = Vector3(1.0, 0.1, 15.0); foe.global_position = Vector3(0, 0.1, 12.9 if c.id != "canon" else 5.6) # personne ne bouge
	if t == 260:
		match c.id:
			"canon": check("dégâts à l'impact (%d)" % (before.foe - foe.hp), before.foe - foe.hp >= 27)
			"mousse": check("allié soigné par la mousse (+%d)" % (mate.hp - before.mate), mate.hp > before.mate + 50)
			"colis": check("colis lancé : allié %d -> %d" % [before.mate, mate.hp], mate.hp >= before.mate + 60)
			"soda":
				h.abilities[&"ability_3"].cooldown_left = 0.0; h.end_buff(); h.ult_charge = h.data.ult_cost; h.press(&"ultimate")
	if t == 275 and c.id == "soda":
		var s = h._buff_speed; h.press(&"ability_3")
		check("le soda n'écrase pas l'ultime (×%.2f)" % h._buff_speed, h._buff_speed == s and s > 1.4)
	if t == 420: start()
	return false
