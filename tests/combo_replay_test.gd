extends SceneTree
# Combos d'équipe (gagnés, perdus au changement de héros, utilisables) puis action de la partie :
# une vraie mêlée est enregistrée, la série de Gong est retenue, le rejeu se joue sans infliger de
# dégâts, finit seul et affiche les résultats. « -- images » : enregistre aussi des captures.
var main; var frame := 0; var ok := true; var h; var foes: Array; var mode; var r; var shots := false; var T; var seen := 0; var hp := []
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func snap(n: String) -> void:
	if shots: root.get_texture().get_image().save_png("user://%s.png" % n)
func _initialize():
	shots = "images" in OS.get_cmdline_user_args()
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "point"; root.get_node("Game").player_hero = "gong"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _physics_process(_d):
	frame += 1
	if frame == 5:
		T = load("res://scripts/core/team_ups.gd")
		h = main.hero; mode = main.mode; r = main.replay
		var tank = mode.heroes.filter(func(x): return x.team == h.team and x.data.role == 0)[0]
		tank.change_hero(load("res://heroes/brikk.tres"))
		check("Gong sans Bosco : pas de combo", h.combo.is_empty() and h.abilities[&"ability_3"] == null)
		tank.change_hero(load("res://heroes/bosco.tres"))
		check("Gong + Bosco : Boulet de canon sur R3", h.combo.get("id", "") == "canon" and h.abilities[&"ability_3"] != null)
		check("Bosco charge son ultime plus vite", tank.ult_passive_mult > 1.0)
		for c in T.LIST:
			var a = T.ability_for(c); check("fiche %s" % c.id, a.display_name == c.name and a.cooldown > 5.0 and [a.sound, a.impact_sound].all(func(x): return x == "" or ResourceLoader.exists("res://assets/sfx/%s_0.ogg" % x)))
	if frame == 40: snap("combo")
	if frame == 60:
		mode.phase = mode.Phase.PLAYING; mode.phase_left = 999.0
		for x in mode.heroes:
			if x != h: x.controller.set_physics_process(false); x.controller.set_process(false)
		foes = mode.heroes.filter(func(x): return x.team != h.team)
		h.global_position = Vector3(0, 0.1, 17); main.rig.yaw = 0.0; main.rig.pitch = 0.0
		for i in 3: foes[i].global_position = Vector3(-1.4 + i * 1.4, 0.1, 11.0 - i * 0.6); foes[i].safe = false
	if frame == 300: h.press(&"ability_3")
	if frame == 310: check("bond du combo lancé", h.abilities[&"ability_3"].cooldown_left > 10.0)
	if frame in [420, 470, 520]:
		var f = foes[(frame - 420) / 50]
		if f.alive:
			f.safe = false; h.global_position = f.global_position + Vector3(0, 0, 1.6); h.weapon._fire_cd = 0.0; h.weapon._try_fire(true); f.safe = false; f.hp = 1
			h.deal_damage(f, 60, f.aim_point(), false, "Gants")
	if frame == 760:
		check("action retenue : Gong, série de %d" % r.best.get("kills", 0), r.has_play() and r.best.hero == h and r.best.kills == 3)
		check("extrait de %.1f s, %d images" % [r.best.frames[-1][0] - r.best.frames[0][0], r.best.frames.size()], r.best.frames.size() > 60)
		mode.rounds = [1, 0]; mode._end_round(0)
	if frame > 760 and r._playing:
		seen += 1
		if seen == 5: hp = mode.heroes.map(func(x): return x.hp)
	return false
var last_t := 0.0; var pics := 0
func _process(_d):
	if frame > 760 and r and r._playing:
		var marks := [0.8, 1.6, 3.4, 5.2, 6.4]
		if pics < 5 and r._real > marks[pics]: snap("potg_%d" % pics); pics += 1
	if frame > 760 and seen > 5 and not r._playing:
		check("personne blessé pendant le rejeu", mode.heroes.all(func(x): return x.hp == x.data.max_hp))
		check("vitesse du temps rétablie", Engine.time_scale == 1.0)
		check("résultats affichés", main.get_children().any(func(c): return c.get_script() and String(c.get_script().resource_path).ends_with("match_results.gd")))
		print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	if frame > 760 + 120 * 40: print("ÉCHEC : le rejeu ne finit pas ", r._play_t, " ", r._end); quit()
	return false
