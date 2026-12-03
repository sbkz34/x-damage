extends SceneTree
# Le bot Doc Fizz soigne-t-il ses alliés en partie ? Compte les soins par l'arme et la part de tirs sur des alliés.
var frame := 0; var main; var healed := {}; var damage := {}; var heal_time := {}; var start := 0
func _initialize():
	root.get_node("Game").mode = "match"; root.get_node("Game").player_hero = "zip"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 2:
		main.hero.global_position = Vector3(0, -50, 0) # le joueur reste hors jeu
		for h in main.mode.heroes:
			if h.data.display_name == "Doc Fizz":
				healed[h] = 0.0; damage[h] = 0
				h.heal_confirmed.connect(func(_t, amount): healed[h] += amount)
				h.damage_dealt.connect(func(_t, amount): damage[h] += amount)
	if frame % 2400 == 0:
		for h in healed:
			print("t=%3d s  Doc Fizz équipe %d : soins %d · dégâts %d" % [frame / 120, h.team, healed[h], damage[h]])
	if frame >= 120 * 120:
		quit()
	return false
