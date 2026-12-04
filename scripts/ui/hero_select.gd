extends Control
## Écran de choix du héros : trois cartes (rôle, PV, kit). Gauche/Droite pour choisir, A pour valider,
## B pour revenir. Utilisable aussi au doigt (toucher une carte la choisit, la toucher à nouveau valide).

signal chosen(hero_id: String)
signal cancelled

const Sfx := preload("res://scripts/core/sfx.gd")
const HEROES := ["brikk", "bosco", "zip", "gong", "mira", "doc_fizz", "bulle"]
const ROLE_NAMES := ["TANK", "DPS", "SOUTIEN"]
const ROLE_COLORS := [Color(0.95, 0.55, 0.15), Color(1.0, 0.3, 0.4), Color(0.35, 0.95, 0.55)]
const YELLOW := Color(1.0, 0.8, 0.0)

var in_game := false ## ouvert pendant une partie (changement de héros)
var _selected := 1
var _cards: Array[PanelContainer] = []
var _styles: Array[StyleBoxFlat] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.04, 0.09, 0.9 if in_game else 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var title := Label.new()
	title.text = "CHANGER DE HÉROS" if in_game else "CHOISIS TON HÉROS"
	title.add_theme_font_size_override("font_size", 40)
	title.modulate = YELLOW
	title.position = Vector2(80, 36)
	add_child(title)
	var hint := Label.new()
	hint.text = Controls.hint("Gauche / Droite : choisir  ·  A : jouer  ·  B : retour",
		"Touche une carte pour la choisir, touche-la à nouveau pour jouer")
	hint.add_theme_font_size_override("font_size", 16)
	hint.modulate = Color(1, 1, 1, 0.6)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position += Vector2(80, -44)
	add_child(hint)

	# Bouton retour (au doigt ou à la souris)
	var back := Button.new()
	back.text = "  RETOUR  "
	back.add_theme_font_size_override("font_size", 22)
	back.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	back.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	back.grow_vertical = Control.GROW_DIRECTION_BEGIN
	back.position += Vector2(-40, -30)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func() -> void:
		Sfx.play_2d(self, "ui_back", -6.0)
		cancelled.emit())
	add_child(back)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BOTH
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	for i in HEROES.size():
		var card := _card(load("res://heroes/%s.tres" % HEROES[i]), i)
		row.add_child(card)
		_cards.append(card)
	var idx := HEROES.find(Game.player_hero)
	_selected = idx if idx >= 0 else 1
	_refresh()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("menu_left"):
		_selected = wrapi(_selected - 1, 0, HEROES.size())
		Sfx.play_2d(self, "ui_move", -10.0)
		_refresh()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("menu_right"):
		_selected = wrapi(_selected + 1, 0, HEROES.size())
		Sfx.play_2d(self, "ui_move", -10.0)
		_refresh()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("jump"):
		Sfx.play_2d(self, "ui_ok", -4.0)
		chosen.emit(HEROES[_selected])
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu_back"):
		Sfx.play_2d(self, "ui_back", -6.0)
		cancelled.emit()
	else:
		return
	get_viewport().set_input_as_handled()


func _refresh() -> void:
	for i in _cards.size():
		var on := i == _selected
		_styles[i].border_color = YELLOW if on else Color(1, 1, 1, 0.15)
		_styles[i].bg_color = Color(0.14, 0.12, 0.2, 0.98) if on else Color(0.1, 0.09, 0.15, 0.9)
		_cards[i].modulate = Color.WHITE if on else Color(1, 1, 1, 0.65)


func _card(d: HeroData, index: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(200, 470)
	var style := StyleBoxFlat.new()
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", style)
	_styles.append(style)
	card.gui_input.connect(func(e: InputEvent) -> void:
		# Un toucher arrive aussi sous forme de clic (émulation de la souris) : on ne traite que le clic,
		# sinon un seul toucher choisirait puis validerait la carte.
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if _selected == index:
				Sfx.play_2d(self, "ui_ok", -4.0)
				chosen.emit(HEROES[index])
			else:
				_selected = index
				Sfx.play_2d(self, "ui_move", -10.0)
				_refresh())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	var role := Label.new()
	role.text = ROLE_NAMES[d.role]
	role.add_theme_font_size_override("font_size", 18)
	role.modulate = ROLE_COLORS[d.role]
	v.add_child(role)
	var name_label := Label.new()
	name_label.text = d.display_name.to_upper()
	name_label.add_theme_font_size_override("font_size", 32)
	name_label.modulate = d.color.lightened(0.2)
	v.add_child(name_label)
	var stats := Label.new()
	stats.text = "%d PV  ·  %s" % [d.max_hp, d.weapon.display_name]
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats.custom_minimum_size = Vector2(184, 0)
	stats.add_theme_font_size_override("font_size", 15)
	v.add_child(stats)
	var desc := Label.new()
	desc.text = d.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(184, 0)
	desc.add_theme_font_size_override("font_size", 14)
	desc.modulate = Color(1, 1, 1, 0.8)
	v.add_child(desc)
	var kit := Label.new()
	kit.text = "LB  %s\nRB  %s\nY   %s\n%sPassif : %s" % [d.ability_1.display_name, d.ability_2.display_name,
		d.ultimate.display_name, ("LT  %s (maintenir)\n" % d.guard_name) if d.guard else ("LT  Lunette (maintenir)\n" if d.scope_fov > 0.0 else ""), d.passive]
	kit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	kit.custom_minimum_size = Vector2(184, 0)
	kit.add_theme_font_size_override("font_size", 14)
	kit.add_theme_constant_override("line_spacing", 4)
	v.add_child(kit)
	return card
