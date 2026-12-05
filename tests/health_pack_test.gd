extends SceneTree
# Packs de santé à l'entraînement : un héros blessé qui passe dessus est soigné (+75 / +150),
# un héros en pleine santé ne le prend pas, et le pack revient après 10 s / 15 s.
var main; var frame := 0; var ok := true; var h; var small; var big
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	root.get_node("Game").mode = "training"; root.get_node("Game").player_hero = "brikk"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _physics_process(_d):
	frame += 1
	match frame:
		5:
			h = main.hero
			for p in get_nodes_in_group("health_packs"):
				if p.big: big = p
				else: small = p
			h.global_position = small.global_position + Vector3(0, 0.1, 0); h.velocity = Vector3.ZERO
		20:
			check("pleine santé : petit pack laissé", small.available())
			h.hp = 100; h.global_position = small.global_position + Vector3(0.3, 0.1, 0)
		30:
			check("petit pack : +75 PV (%d)" % h.hp, h.hp == 175)
			check("petit pack en attente", not small.available())
			h.hp = 100; h.global_position = big.global_position + Vector3(0, 0.1, 0.3)
		40:
			check("grand pack : +150 PV (%d)" % h.hp, h.hp == 250)
			h.global_position = Vector3(0, 0.1, 22)
		30 + 120 * 10 + 10:
			check("petit pack revenu après 10 s", small.available())
		40 + 120 * 15 - 30:
			check("grand pack pas encore revenu à 14,7 s", not big.available())
		40 + 120 * 15 + 10:
			check("grand pack revenu après 15 s", big.available())
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
