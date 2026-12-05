extends SceneTree
# Captures : menu principal (bouton Progression) et écran Progression avec un profil d'exemple.
# Le profil réel est sauvegardé puis restauré.
var frame := 0; var backup := ""; var screen
func _initialize():
	if FileAccess.file_exists("user://profile.cfg"): backup = FileAccess.get_file_as_string("user://profile.cfg")
func _process(_d):
	frame += 1
	if frame == 2:
		var P = root.get_node("Profile")
		P.account_xp = 7400; P.hero_xp = {"mira": 5200, "gong": 1500, "zip": 15000, "bosco": 300}
		P.refresh_daily()
		P.daily.list[0].progress = 1; P.daily.list[1].progress = int(P.challenge_def(P.daily.list[1].id)[2]); P.daily.list[1].done = true
		P.skins = {"mira": "bronze"}
		change_scene_to_file(root.get_node("Game").MENU_SCENE)
	if frame == 40:
		root.get_texture().get_image().save_png("user://prog_menu.png")
		current_scene._open_progression()
	if frame == 60:
		for c in current_scene.get_children():
			if c is CanvasLayer and c.has_method("_select_skin"): screen = c
		screen._select_hero(5)
	if frame == 90:
		root.get_texture().get_image().save_png("user://prog_1.png")
		screen._select_skin(3)
	if frame == 120:
		root.get_texture().get_image().save_png("user://prog_2.png")
		var f := FileAccess.open("user://profile.cfg", FileAccess.WRITE)
		if backup != "": f.store_string(backup)
		else: f = null; DirAccess.remove_absolute(ProjectSettings.globalize_path("user://profile.cfg"))
		quit()
	return false
