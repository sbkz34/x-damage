extends SceneTree
# Alerte PV bas : rien en pleine santé ; bords rouges et son étouffé sous 35 % ; battement de cœur
# sous 25 % ; flash à chaque coup ; tout s'efface après un soin ; musique et annonces restent nettes ;
# désactivable dans les options.
var main; var frame := 0; var ok := true; var h; var fx; var mix
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	root.get_node("Game").mode = "training"; root.get_node("Game").player_hero = "zip"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func level() -> float: return fx._mat.get_shader_parameter("intensity")
func _process(_d):
	frame += 1
	match frame:
		5:
			h = main.hero; mix = root.get_node("AudioMix")
			fx = main.find_children("*", "ColorRect", true, false).filter(func(n): return n.get_script() and String(n.get_script().resource_path).ends_with("low_health_fx.gd"))[0]
			check("lecteurs du jeu sur le bus Monde", h.find_children("*", "AudioStreamPlayer3D", true, false).all(func(p): return p.bus == &"Monde"))
			check("musique hors du bus étouffé", root.get_node("Music")._player.bus == &"Musique")
		30:
			check("pleine santé : pas d'effet", not fx.visible and mix.muffle() == 0.0)
			h.hp = int(h.data.max_hp * 0.3)
		90:
			check("30 %% des PV : bords rouges (%.2f)" % level(), fx.visible and level() > 0.2)
			check("30 %% des PV : son étouffé (coupure %d Hz)" % mix._filter.cutoff_hz, mix.muffle() > 0.3 and mix._filter.cutoff_hz < 9000)
			check("30 % des PV : pas encore de battement", not fx._heart.playing)
			h.hp = int(h.data.max_hp * 0.1)
		150:
			check("10 % des PV : battement de cœur", fx._heart.playing or fx._beat_left > 0.0)
			check("10 %% des PV : son très étouffé (%d Hz)" % mix._filter.cutoff_hz, mix._filter.cutoff_hz < 2500)
			check("battement sur le bus Clair", fx._heart.bus == &"Clair")
			h.hp = h.data.max_hp
		300:
			check("soigné : effet effacé", not fx.visible and mix.muffle() == 0.0)
			fx._on_damaged(30, null)
		302:
			check("coup reçu : flash rouge (%.2f)" % level(), fx.visible and level() > 0.1)
			root.get_node("Settings").low_health_fx = false
			h.hp = int(h.data.max_hp * 0.1)
		400:
			check("option désactivée : aucun effet", not fx.visible and mix.muffle() == 0.0)
			root.get_node("Settings").low_health_fx = true
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
