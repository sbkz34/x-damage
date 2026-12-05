extends SceneTree
# Capture de l'écran de fin de partie avec la progression (XP gagnée, niveau, défi ou tenue).
var main; var frame := 0; var backup := ""
func _initialize():
	if FileAccess.file_exists("user://profile.cfg"): backup = FileAccess.get_file_as_string("user://profile.cfg")
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "point"; root.get_node("Game").player_hero = "mira"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 30:
		var P = root.get_node("Profile")
		P.account_xp = 4700; P.hero_xp = {"mira": 750}
		main.mode.phase = main.mode.Phase.PLAYING
		var t = main.get_node("MatchTracker")
		t._add("kills", 11); t._add("damage", 5400); t._add("objective", 70.0); t._add("time", 300.0); t._add("headshots", 6)
		main.stats.lines[main.hero].kills = 11; main.stats.lines[main.hero].damage = 5400
		main.mode.match_over.emit(main.hero.team)
		main.mode.winner = main.hero.team
		var r = load("res://scripts/ui/match_results.gd").new()
		r.stats = main.stats; r.mode = main.mode; r.viewer = main.hero
		main.add_child(r)
	if frame == 200:
		root.get_texture().get_image().save_png("user://results_xp.png")
		var f := FileAccess.open("user://profile.cfg", FileAccess.WRITE)
		if backup != "": f.store_string(backup)
		else: f = null; DirAccess.remove_absolute(ProjectSettings.globalize_path("user://profile.cfg"))
		quit()
	return false
