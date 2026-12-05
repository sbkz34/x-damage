extends SceneTree
# Progression : niveaux (seuils), défis du jour stables pour une date, fin de partie (XP détaillée,
# défis comptés avec leur filtre, maîtrise répartie selon le temps joué, tenue débloquée), tenues
# verrouillées refusées ; puis une vraie partie courte : le suivi compte, l'écran de fin s'affiche.
# Le profil réel est sauvegardé puis restauré.
var frame := 0; var ok := true; var P; var backup := ""; var main
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _process(_d):
	frame += 1
	if frame == 2:
		if FileAccess.file_exists("user://profile.cfg"): backup = FileAccess.get_file_as_string("user://profile.cfg")
		P = root.get_node("Profile")
		P.account_xp = 0; P.hero_xp = {}; P.skins = {}; P.daily = {date = "", list = []}
		check("niveau 1 à 0 XP", P.level_info(0)[0] == 1)
		check("niveau 2 à 1 000 XP", P.level_info(1000)[0] == 2 and P.level_info(999)[0] == 1)
		check("maîtrise plafonnée au niveau 10", P.level_info(999999, true)[0] == 10)
		P.refresh_daily()
		var first: Array = P.daily.list.map(func(c): return c.id)
		P.daily.date = ""; P.refresh_daily()
		check("mêmes défis pour la même date (%s)" % ", ".join(first), P.daily.list.map(func(c): return c.id) == first)
		# Défis connus pour vérifier le comptage
		P.daily.list = [{id = "kills15", progress = 10, done = false}, {id = "dps_kills12", progress = 0, done = false},
			{id = "wins2", progress = 1, done = false}]
		var counters := {
			"gong": {kills = 6, assists = 2, damage = 3000, healing = 0, objective = 40.0, headshots = 0, packs = 1, ults = 1, time = 120.0},
			"mira": {kills = 3, assists = 0, damage = 2000, healing = 0, objective = 10.0, headshots = 2, packs = 0, ults = 0, time = 60.0},
		}
		var s: Dictionary = P.finish_match(counters, true)
		check("défi « 15 éliminations » réussi (10 + 9)", P.daily.list[0].done)
		check("défi dégâts : Gong + Mira (9/12)", P.daily.list[1].progress == 9 and not P.daily.list[1].done)
		check("défi « 2 victoires » réussi", P.daily.list[2].done)
		var expected := 200 + 150 + 9 * 25 + 2 * 10 + 5000 / 40 + 0 + 100 + 2 * 400
		check("XP gagnée %d (attendu %d)" % [s.gained, expected], s.gained == expected)
		check("maîtrise répartie 2/3 Gong, 1/3 Mira", P.hero_xp.gong == roundi(expected * 2.0 / 3.0) and P.hero_xp.mira == roundi(expected / 3.0))
		check("tenue Crépuscule débloquée pour Gong (niveau 2)", s.unlocked.has(["gong", "crepuscule"]) and P.skin_unlocked("gong", "crepuscule"))
		P.set_skin("gong", "or")
		check("tenue Or refusée (verrouillée)", P.skin_for("gong") == "classique")
		P.set_skin("gong", "crepuscule")
		check("tenue Crépuscule équipée", P.skin_for("gong") == "crepuscule")
		# Vraie partie (raccourcie) : fin forcée
		root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "point"; root.get_node("Game").player_hero = "gong"
		main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	if frame == 30:
		check("héros du joueur en tenue Crépuscule", main.hero.model._skinnable[0].albedo_color.is_equal_approx(P.SKINS.crepuscule.tint))
		main.mode.phase = main.mode.Phase.PLAYING
		var t = main.get_node("MatchTracker")
		t._add("kills", 2)
	if frame == 40:
		var xp0: int = P.account_xp
		main.mode.match_over.emit(main.hero.team)
		check("fin de partie : XP ajoutée (%d)" % (P.account_xp - xp0), P.account_xp > xp0 and P.last_summary.gained > 0)
		var f := FileAccess.open("user://profile.cfg", FileAccess.WRITE)
		if backup != "": f.store_string(backup)
		else: f = null; DirAccess.remove_absolute(ProjectSettings.globalize_path("user://profile.cfg"))
		print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
