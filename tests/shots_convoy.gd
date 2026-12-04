extends SceneTree
# Captures de la carte Port des Mouettes et du convoi.
var frame := 0; var main; var cam: Camera3D
func _shot(name): root.get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").match_mode = "convoy"; root.get_node("Game").player_hero = "zip"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _view(pos: Vector3, at: Vector3):
	if cam == null:
		cam = Camera3D.new(); cam.fov = 70; main.add_child(cam)
	cam.current = true
	cam.global_position = pos; cam.look_at(at)
func _process(_d):
	frame += 1
	match frame:
		30: _shot("port_setup")
		40: _view(Vector3(0, 70, 30), Vector3(0, 0, 4))
		44: _shot("port_vue_haut")
		46: _view(Vector3(-24, 9, 34), Vector3(-6, 0, 12))
		50: _shot("port_parc")
		52: _view(Vector3(14, 6, -6), Vector3(0, 1, 18))
		56: _shot("port_centre")
		58:
			cam.current = false
			main.mode.phase = main.mode.Phase.PLAYING
			var att = main.mode.attacker
			main.mode.attacker = main.hero.team
			main.mode.progress = 20.0
			att = main.hero.team
			var d = main.mode.path_dir(att, 20.0)
			main.hero.global_position = main.mode.path_point(att, 20.0) - d * 8.0 + Vector3(0, 0.2, 0)
			main.rig.yaw = atan2(-d.x, -d.z)
		75: _shot("port_joueur")
		76:
			main.rig.yaw += PI
		90: _shot("port_joueur_dos")
		92:
			main.mode.progress = 47.0
			main.mode._end_attack(false)
		100: _shot("port_fin_attaque")
		102:
			main.scoreboard.touch_open = true
		108: _shot("port_scores"); quit()
	return false
