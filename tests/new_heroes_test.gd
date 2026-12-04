extends SceneTree
# Gong (corps à corps, saut, uppercut, K.-O., soin à l'élimination) et Bulle (bulles qui ralentissent,
# bouclier sur allié, rebond, dôme de savon).
var frame := 0; var main; var ok := true; var dummy; var hp0 := 0
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	root.get_node("Game").mode = "training"; root.get_node("Game").player_hero = "gong"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _face(h, target_pos: Vector3):
	var from: Vector3 = h.global_position
	main.rig.yaw = atan2(-(target_pos.x - from.x), -(target_pos.z - from.z))
	main.rig.pitch = 0.0
func _process(_d):
	frame += 1
	var h = main.hero
	match frame:
		20:
			check("Gong chargée", h.data.display_name == "Gong" and h.model != null)
			dummy = get_nodes_in_group("damageable").filter(func(n): return n != h)[0]
			h.global_position = dummy.global_position + Vector3(0, 0, 2.2)
			h.global_position.y = 0.05
		24:
			_face(h, dummy.global_position)
			hp0 = dummy.hp
			h.press(&"fire")
		30:
			check("coup de poing au contact (%d -> %d)" % [hp0, dummy.hp], dummy.hp == hp0 - 44)
			h.global_position = dummy.global_position + Vector3(0, 0, 8)
			h.global_position.y = 0.05
		34:
			_face(h, dummy.global_position)
			hp0 = dummy.hp
			h.weapon._fire_cd = 0.0
			h.press(&"fire")
		40:
			check("pas de coup à 8 m", dummy.hp == hp0)
			h.hp = 100
			h.ult_charge = h.data.ult_cost
			h.press(&"ultimate")
		42:
			check("K.-O. technique actif", h.buff_left() > 5.0)
			hp0 = h.hp
			h.deal_damage(dummy, 100, dummy.global_position)
			check("vol de vie pendant l'ultime (PV %d -> %d)" % [hp0, h.hp], h.hp > hp0)
			h.global_position = dummy.global_position + Vector3(0, 0, 2.2)
			h.global_position.y = 0.05
		46:
			_face(h, dummy.global_position)
			dummy.hp = 150
			hp0 = dummy.hp
			h.weapon._fire_cd = 0.0
			h.weapon._last_melee_ms = -100000 # premier coup de l'enchaînement
			h.press(&"fire")
		50:
			check("frappe pendant l'ultime, dégâts x1,5 (%d)" % (hp0 - dummy.hp), hp0 - dummy.hp == 66)
		60:
			h.change_hero(load("res://heroes/bulle.tres"))
		62:
			check("Bulle chargé", h.data.display_name == "Bulle" and h.weapon.data.hit_slow > 0.0)
			h.hp = 120
			h.press(&"ability_1")
		64:
			check("Bulle protectrice sur soi faute d'allié (bouclier %d)" % h.shield, h.shield >= 120.0)
			h.shield = 0.0
			h.ult_charge = h.data.ult_cost
			h.press(&"ultimate")
		200:
			check("Dôme de savon : bouclier qui monte (%d)" % h.shield, h.shield > 40.0)
			var domes = main.find_children("*", "Node3D", true, false).filter(func(n): return n.get("dome") == true)
			check("dôme affiché", domes.size() > 0)
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
