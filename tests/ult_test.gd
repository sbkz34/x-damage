extends SceneTree
# Nouveaux effets d'ultimes : Zip (5 s de vitesse, dégâts, munitions illimitées), Brikk (PV au max),
# Doc Fizz (PV supplémentaires).
var frame := 0; var main; var ok := true; var dummy; var hp0 := 0; var ammo0 := 0; var speed_normal := 0.0
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	root.get_node("Game").mode = "training"; root.get_node("Game").player_hero = "zip"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _process(_d):
	frame += 1
	var h = main.hero
	match frame:
		20:
			root.get_node("Controls").touch_move = Vector2(0, -1)
		60:
			speed_normal = Vector2(h.velocity.x, h.velocity.z).length()
			h.ult_charge = h.data.ult_cost
			h.press(&"ultimate")
		62:
			check("ultime de Zip actif", h.abilities[&"ultimate"].is_active() and h.buff_left() > 4.5)
		100:
			var v := Vector2(h.velocity.x, h.velocity.z).length()
			check("plus rapide (%.1f -> %.1f m/s)" % [speed_normal, v], v > speed_normal * 1.4)
			root.get_node("Controls").touch_move = Vector2.ZERO
			ammo0 = h.weapon.ammo
			dummy = get_nodes_in_group("damageable").filter(func(n): return n != h)[0]
			hp0 = dummy.hp
			h.deal_damage(dummy, 100, dummy.global_position)
			check("dégâts augmentés (100 -> %d)" % (hp0 - dummy.hp), hp0 - dummy.hp == 140)
			for i in 40:
				h.weapon._fire_cd = 0.0
				h.weapon._try_fire(true)
			check("munitions illimitées (%d -> %d)" % [ammo0, h.weapon.ammo], h.weapon.ammo == ammo0)
		700:
			check("fin de l'ultime après 5 s", not h.abilities[&"ultimate"].is_active() and h.buff_left() == 0.0)
			hp0 = dummy.hp
			h.deal_damage(dummy, 100, dummy.global_position)
			check("dégâts normaux ensuite (%d)" % (hp0 - dummy.hp), hp0 - dummy.hp <= 100)
			h.change_hero(load("res://heroes/brikk.tres"))
		705:
			h.hp = 120
			h.ult_charge = h.data.ult_cost
			h.press(&"ultimate")
		707:
			check("Brikk : PV remis au maximum (%d)" % h.hp, h.hp == h.data.max_hp)
		900:
			h.change_hero(load("res://heroes/doc_fizz.tres"))
		905:
			h.ult_charge = h.data.ult_cost
			h.press(&"ultimate")
		907:
			check("Doc Fizz : +100 PV supplémentaires (bouclier %d)" % h.shield, h.shield >= 100.0)
		1500:
			check("bouclier encore là après 5 s (%d)" % h.shield, h.shield >= 90.0)
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
