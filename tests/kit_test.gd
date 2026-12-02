extends SceneTree
# Test du kit de Zip : tir à projectiles, chargeur/rechargement, double saut, dash, colis, ultime.
var main; var hero; var frame := 0; var hits := 0; var kills := 0; var log := []
func _initialize():
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _motion(axis, value):
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = axis; e.axis_value = value
	Input.parse_input_event(e)
func _tap(b, pressed := true):
	var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b; e.pressed = pressed
	Input.parse_input_event(e)
func _dummy_at(x):
	for n in main.get_children():
		if n.has_method("take_hit") and absf(n.position.x - x) < 0.01 and n.position.z == 0.0: return n
func _face(pos):
	hero.global_position = pos; hero.velocity = Vector3.ZERO
	main.rig.yaw = 0.0; main.rig.pitch = -0.08
func _process(_d):
	frame += 1
	match frame:
		2:
			hero = main.hero
			hero.hit_confirmed.connect(func(k): hits += 1; if k: kills += 1)
			root.get_node("Settings").aim_assist = 0
		5: _face(Vector3(2.4, 0, 8))
		10: _motion(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		50:
			print("munitions apres ~0,33 s de tir: ", hero.weapon.ammo, " / 32, touches: ", hits)
		360:
			print("munitions: ", hero.weapon.ammo, " rechargement: ", hero.weapon.is_reloading(), " touches: ", hits, " eliminations: ", kills)
			_motion(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		600: print("apres rechargement: ", hero.weapon.ammo)
		610: _face(Vector3(0, 0, 14)); _tap(JOY_BUTTON_A)
		611: _tap(JOY_BUTTON_A, false)
		640: _tap(JOY_BUTTON_A)
		641: _tap(JOY_BUTTON_A, false)
		645: print("double saut, vitesse verticale: ", snappedf(hero.velocity.y, 0.01))
		720: _tap(JOY_BUTTON_LEFT_SHOULDER)
		721: _tap(JOY_BUTTON_LEFT_SHOULDER, false)
		725: print("dash: vitesse ", snappedf(Vector2(hero.velocity.x, hero.velocity.z).length(), 0.1), " recharge ", snappedf(hero.abilities[&"ability_1"].cooldown_left, 0.01))
		800:
			_face(Vector3(-3, 0, 7))
			log.append(_dummy_at(-3.0).hp)
		805: _tap(JOY_BUTTON_RIGHT_SHOULDER)
		806: _tap(JOY_BUTTON_RIGHT_SHOULDER, false)
		810: print("colis lance, recharge: ", snappedf(hero.abilities[&"ability_2"].cooldown_left, 0.01))
		960: print("colis: PV mannequin ", log[0], " -> ", _dummy_at(-3.0).hp)
		1000:
			_face(Vector3(3, 0, 9))
			print("ultime avant: ", snappedf(hero.ult_ratio() * 100, 1), " %")
			hero.ult_charge = hero.data.ult_cost
			log.append(_dummy_at(3.0).hp)
		1005: _tap(JOY_BUTTON_Y)
		1006: _tap(JOY_BUTTON_Y, false)
		1010: print("ultime actif: ", hero.abilities[&"ultimate"].is_active(), " charge: ", hero.ult_charge)
		1200:
			print("ultime fini: ", not hero.abilities[&"ultimate"].is_active(), " heros z: ", snappedf(hero.global_position.z, 0.1), " PV mannequin ", log[1], " -> ", _dummy_at(3.0).hp)
			quit()
	return false
