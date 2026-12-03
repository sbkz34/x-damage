extends SceneTree
# Garde de Gong : réduction des dégâts, bouclier gagné, 2 s maximum, recharge, pas de coup en garde.
var frame := 0; var main; var ok := true; var hp0 := 0; var controls; var start_frame := 0
func check(label: String, cond: bool) -> void:
	print(("OK    " if cond else "ÉCHEC ") + label); if not cond: ok = false
func _initialize():
	root.get_node("Game").mode = "training"; root.get_node("Game").player_hero = "gong"
	controls = root.get_node("Controls")
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = index; e.position = root.get_final_transform() * pos; e.pressed = pressed
	root.push_input(e)
func _process(_d):
	frame += 1
	var h = main.hero
	match frame:
		20:
			check("Gong a une garde", h.data.guard and not h.is_guarding())
			controls.touch_guard = true
		22:
			start_frame = frame
			check("garde active en maintenant", h.is_guarding())
			check("pas de coup de poing en garde", not h.can_shoot())
			hp0 = h.hp
			h.take_hit(100, h.global_position, null)
			check("dégâts réduits de 75 %% (%d -> %d)" % [hp0, h.hp], h.hp == hp0 - 25)
			check("dégâts parés -> bouclier (%.0f)" % h.shield, is_equal_approx(h.shield, 75.0))
			h.take_hit(400, h.global_position, null)
			check("bouclier plafonné à 150 par garde (%.0f)" % h.shield, h.shield <= 150.0)
			h.hp = h.data.max_hp
		230:
			check("toujours en garde à 1,75 s", h.is_guarding())
		270:
			check("garde terminée après 2 s", not h.is_guarding())
			check("recharge en cours (%.1f s)" % h.guard_cooldown_left(), h.guard_cooldown_left() > 2.0)
			check("le bouclier tient après la garde (%.0f)" % h.shield, h.shield >= 74.0)
		700:
			check("touche toujours maintenue : pas de reprise automatique", not h.is_guarding())
			controls.touch_guard = false
		705:
			controls.touch_guard = true
		708:
			check("nouvelle garde après relâchement", h.is_guarding())
			h.press(&"ability_2")
		712:
			check("une aptitude met fin à la garde", not h.is_guarding())
			controls.touch_guard = false
		760:
			controls.touch_mode = true
			controls.input_mode_changed.emit()
			h.end_guard(); h._guard_cd = 0.0
		762:
			var touch = main.get_children().filter(func(c): return c.has_signal("hero_change_requested"))[0]
			check("bouton de garde tactile", touch._buttons().has("guard"))
			_touch(3, touch._buttons()["guard"][0], true)
			start_frame = frame
		765:
			check("garde au doigt maintenu", h.is_guarding())
			var touch = main.get_children().filter(func(c): return c.has_signal("hero_change_requested"))[0]
			_touch(3, touch._buttons()["guard"][0], false)
		768:
			check("garde relâchée avec le doigt", not h.is_guarding())
		775:
			print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
