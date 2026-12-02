extends SceneTree
# Le joueur blesse un ennemi, un allié l'achève : le HUD doit afficher une assistance.
# Puis le joueur élimine lui-même un ennemi : icône d'élimination.
var main; var frame := 0
func _initialize():
	root.get_node("Game").mode = "match"
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	frame += 1
	if frame == 10:
		var enemies := []; var ally = null
		for h in main.mode.heroes:
			if h.team == 1: enemies.append(h)
			elif h != main.hero and ally == null: ally = h
		var hud = null
		for c in main.get_children():
			if c.get("_badges") != null: hud = c
		main.hero.deal_damage(enemies[0], 40, enemies[0].aim_point())
		ally.deal_damage(enemies[0], 9999, enemies[0].aim_point())
		main.hero.deal_damage(enemies[1], 9999, enemies[1].aim_point())
		ally.deal_damage(enemies[2], 9999, enemies[2].aim_point()) # sans participation du joueur
		for e in hud._badges.entries: print(e.kind, " : ", e.name)
		quit()
	return false
