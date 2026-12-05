extends SceneTree
# Menu des options : onglets, modification d'un réglage (appliqué et sauvegardé), réinitialisation
# de l'onglet (avec confirmation), volumes appliqués aux bus, couleur du contour ennemi appliquée,
# et ouverture depuis le menu principal (bouton Retour, pas de « Quitter la partie »).
# Le fichier de réglages est restauré à la fin.
var main; var frame := 0; var ok := true; var opts; var S; var backup := ""
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	if FileAccess.file_exists("user://settings.cfg"): backup = FileAccess.get_file_as_string("user://settings.cfg")
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "point"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func find_opts(n: Node) -> Node:
	for c in n.get_children():
		if c.get_script() and String(c.get_script().resource_path).ends_with("options_menu.gd"): return c
	return null
func _process(_d):
	frame += 1
	match frame:
		10:
			S = root.get_node("Settings"); opts = find_opts(main)
			opts._toggle()
			check("ouvert et jeu en pause", opts.visible and paused)
			check("en partie : Reprendre / Réinitialiser / Quitter", opts._buttons.map(func(b): return b.id) == ["resume", "reset", "quit"])
			check("6 onglets", opts._tabs.size() == 6)
			S.sens_x_deg = 240.0
			opts._navigate("menu_right")
			check("Sensibilité horizontale +20 (%d)" % S.sens_x_deg, S.sens_x_deg == 260.0)
			var cfg := ConfigFile.new(); cfg.load("user://settings.cfg")
			check("sauvegardée", cfg.get_value("settings", "sens_x_deg") == 260.0)
			opts._press_button("reset")
			check("réinitialiser : demande de confirmation", opts._confirm == "reset" and S.sens_x_deg == 260.0)
			opts._press_button("reset")
			check("réinitialiser confirmé : valeur par défaut (%d)" % S.sens_x_deg, S.sens_x_deg == 240.0)
			# Onglet Son : volume des effets
			opts._switch_tab(4); opts._selected = 1
			S.sfx_volume = 1.0
			for i in 5: opts._navigate("menu_left")
			check("volume des effets à 50 %% (%.1f)" % S.sfx_volume, is_equal_approx(S.sfx_volume, 0.5))
			check("bus Monde à -6 dB (%.1f)" % AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Monde")), absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Monde")) + 6.02) < 0.2)
			S.sfx_volume = 1.0; S.apply()
			# Onglet Jeu : couleur des ennemis
			opts._switch_tab(5); opts._selected = 1
			opts._navigate("menu_right")
			var foe = main.mode.heroes.filter(func(x): return x.team != main.hero.team)[0]
			var c: Color = foe.model._outline.get_shader_parameter("color")
			check("contour ennemi magenta", S.enemy_outline == 1 and c.is_equal_approx(Color(1.0, 0.25, 0.95)))
			S.enemy_outline = 0; S.apply()
			# Navigation : du bas de la liste aux boutons, puis retour en haut
			opts._selected = opts._rows().size() - 1
			opts._navigate("menu_down")
			check("bas de liste → boutons", opts._selected == opts._rows().size())
			opts._navigate("menu_down")
			check("boutons → haut de la liste", opts._selected == 0)
			opts._toggle()
			check("fermé et jeu repris", not opts.visible and not paused)
			change_scene_to_file("res://scenes/main_menu.tscn") if ResourceLoader.exists("res://scenes/main_menu.tscn") else change_scene_to_file(root.get_node("Game").MENU_SCENE)
		40:
			var mo = find_opts(current_scene)
			mo._toggle()
			check("menu principal : Retour / Réinitialiser (pas de Quitter la partie)", mo._buttons.map(func(b): return b.id) == ["back", "reset"])
			mo._toggle()
			if backup != "":
				var f := FileAccess.open("user://settings.cfg", FileAccess.WRITE); f.store_string(backup)
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
