extends SceneTree
# Son : bus, écho selon le lieu, sons étouffés derrière un mur, matière sous les pieds, musique qui suit
# la tension, répliques des héros. « -- port » : même chose sur la carte du convoi.
var main; var frame := 0; var ok := true; var h; var mode; var mix; var port := false; var music; var barks; var foe; var checks := 0
func check(label: String, cond: bool) -> void:
	checks += 1; print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	port = "port" in OS.get_cmdline_user_args()
	var g = root.get_node("Game"); g.mode = "match"; g.match_mode = "convoy" if port else "point"; g.player_hero = "gong"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func at(p: Vector3) -> void:
	h.global_position = p; h.velocity = Vector3.ZERO; h.reset_physics_interpolation()
func _physics_process(_d):
	frame += 1
	if frame == 5:
		h = main.hero; mode = main.mode; mix = root.get_node("AudioMix"); music = main.get_node("MatchMusic"); barks = main.get_node("Barks")
		for x in mode.heroes:
			if x != h: x.controller.set_physics_process(false); x.controller.set_process(false)
		foe = mode.heroes.filter(func(x): return x.team != h.team)[0]
		for b in ["Monde", "Derriere", "Voix", "Ambiance", "Musique", "Clair"]: check("bus " + b, AudioServer.get_bus_index(b) > 0)
		check("ambiance lancée", main.get_node("Ambience").get_children().any(func(c): return c.playing))
		for s in ["pierre", "bois", "metal", "herbe"]:
			for w in ["step_", "step_lourd_"]: check("pas %s%s" % [w, s], ResourceLoader.exists("res://assets/sfx/%s%s_4.ogg" % [w, s]))
		var used := {}
		for c in main.get_node("Arena").find_child("Collisions", true, false).get_children(): used[c.get_meta("surface", "?")] = used.get(c.get_meta("surface", "?"), 0) + 1
		print("matières : ", used)
	if frame == 150: print("base : intérieur %.2f, écho %.2f" % [mix.indoor(), mix._wet]); if port: check("écho dans le hangar", mix.indoor() > 0.6 and mix._wet > 0.1)
	if frame == 151: print("toits : ", main.get_node("Arena").find_child("Toits", true, false).get_child_count())
	if frame == 160: mode.phase = mode.Phase.PLAYING; mode.phase_left = 9999.0; at(Vector3(0, 0.1, 17) if not port else Vector3(6, 0.1, 20))
	if frame == 170: check("matière au sol : " + h._ground_surface(), h._ground_surface() == "pierre")
	if frame == 420:
		check("presque pas d'écho dehors (%.2f)" % mix._wet, mix._wet < 0.08)
		var ear = root.get_viewport().get_camera_3d().global_position
		check("son proche et visible : net", mix.bus_at(ear + Vector3(0, 0, 4)) == &"Monde" or mix.bus_at(ear + Vector3(0, 0, -4)) == &"Monde")
		var hidden := 0; var seen := 0
		for a in 24:
			if mix.bus_at(Vector3(cos(a * TAU / 24) * 30, 0.5, sin(a * TAU / 24) * 44)) == &"Derriere": hidden += 1
			else: seen += 1
		check("autour de la carte : %d étouffés, %d nets" % [hidden, seen], hidden > 3 and seen > 0)
		check("musique muette au calme", not music._player.playing)
		if port: mode.time_left = 12.0
		else: mode.percent = [90.0, 20.0]; mode.owner_team = 0
	if frame > 810 and not port: mode.percent = [5.0, 5.0]; mode.capture = [0.0, 0.0]; mode.contested = false
	if frame == 800:
		check("musique montée en fin de manche (tension %.2f)" % music.tension, music.tension > 0.5 and music._player.playing and music._levels[1] > 0.3)
		if not port: mode.percent = [5.0, 5.0]
		else: mode.time_left = 80.0
	if frame == 1700:
		check("musique retombée (%.2f)" % music.tension, music.tension < 0.05 and not music._player.playing)
	if frame == 1710 and ResourceLoader.exists("res://assets/voix/gong_elim_0.ogg"):
		var said := 0
		for i in 12:
			barks._ready_at.clear(); barks._busy_until = 0.0
			barks._play(h, barks.stream("gong", "elim"), true); said += 1
		check("répliques jouées", barks.spoken >= said)
		barks._busy_until = 0.0; barks._ready_at.clear(); h.press(&"ultimate")
		barks._on_ability(&"ultimate", h)
		check("silence pendant l'ultime", not await barks.say(h, "elim"))
	if frame == 1760:
		print("RÉSULTAT : ", "tout est bon" if ok and checks > 20 else "des vérifications ont échoué"); quit()
	return false
