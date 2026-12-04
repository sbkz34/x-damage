extends Control
## Menu principal : partie 4v4 contre des bots (Point de contrôle ou Convoi), entraînement, difficulté
## des bots, options.
## Navigable à la manette (croix ou stick, A pour valider) et au doigt.

const OptionsMenu := preload("res://scripts/ui/options_menu.gd")
const HeroSelect := preload("res://scripts/ui/hero_select.gd")
const Sfx := preload("res://scripts/core/sfx.gd")
const YELLOW := Color(1.0, 0.8, 0.0)
const PINK := Color(1.0, 0.24, 0.43)
const DIFFICULTIES := ["Facile", "Normale", "Difficile"]

var _difficulty_button: Button
var _options: CanvasLayer
var _select: Control
var _pending_mode := ""
var _first_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var box := VBoxContainer.new()
	box.position = Vector2(110, 236)
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	var play := _button("PARTIE 4v4  ·  POINT DE CONTRÔLE", func() -> void: _choose_hero("match", "point"))
	box.add_child(play)
	_first_button = play
	box.add_child(_button("PARTIE 4v4  ·  CONVOI", func() -> void: _choose_hero("match", "convoy")))
	box.add_child(_button("ENTRAÎNEMENT", func() -> void: _choose_hero("training")))
	_difficulty_button = _button("", _cycle_difficulty)
	box.add_child(_difficulty_button)
	box.add_child(_button("OPTIONS", func() -> void: _options.call("_toggle")))
	_refresh_difficulty()

	var hint := Label.new()
	hint.text = "Croix : choisir  ·  A : valider  ·  Start : options"
	hint.add_theme_font_size_override("font_size", 16)
	hint.modulate = Color(1, 1, 1, 0.6)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position += Vector2(110, -48)
	add_child(hint)

	_options = OptionsMenu.new()
	add_child(_options)

	_select = HeroSelect.new()
	_select.visible = false
	add_child(_select)
	_select.chosen.connect(func(id: String) -> void:
		Game.player_hero = id
		Game.start(_pending_mode))
	_select.cancelled.connect(func() -> void:
		_select.visible = false
		_first_button.grab_focus())
	play.grab_focus.call_deferred()
	# Petit son à chaque changement de bouton (on ignore la toute première prise de focus)
	var startup := Time.get_ticks_msec()
	get_viewport().gui_focus_changed.connect(func(_c: Control) -> void:
		if Time.get_ticks_msec() - startup > 300 and visible:
			Sfx.play_2d(self, "ui_move", -10.0))


func _draw() -> void:
	var s := size
	# Fond : dégradé violet sombre et bandes inclinées
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.07, 0.05, 0.12))
	for i in 6:
		var x := s.x * 0.55 + i * 120.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 70, 0),
			Vector2(x - 160, s.y), Vector2(x - 230, s.y)]), Color(1, 1, 1, 0.025 + i * 0.008))
	draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.62, s.y), Vector2(s.x, s.y * 0.35),
		Vector2(s.x, s.y)]), Color(YELLOW, 0.08))
	# Titre
	var font := ThemeDB.fallback_font
	var title_pos := Vector2(104, 150)
	draw_string(font, title_pos + Vector2(6, 6), "X DAMAGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 96, PINK)
	draw_string(font, title_pos, "X DAMAGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 96, YELLOW)
	draw_string(font, title_pos + Vector2(4, 40), "PROTOTYPE · PHASE 3", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.55))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _choose_hero(mode: String, match_mode := "") -> void:
	_pending_mode = mode
	if match_mode != "":
		Game.match_mode = match_mode
	_select.visible = true
	var focused := get_viewport().gui_get_focus_owner()
	if focused:
		focused.release_focus()


func _cycle_difficulty() -> void:
	Settings.bot_difficulty = (Settings.bot_difficulty + 1) % DIFFICULTIES.size()
	Settings.save_settings()
	_refresh_difficulty()


func _refresh_difficulty() -> void:
	_difficulty_button.text = "DIFFICULTÉ DES BOTS  < %s >" % DIFFICULTIES[clampi(Settings.bot_difficulty, 0, 2)].to_upper()


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(520, 58)
	b.add_theme_font_size_override("font_size", 26)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1, 1, 1, 0.05)
	normal.set_content_margin_all(14)
	normal.skew = Vector2(0.18, 0)
	var focus := normal.duplicate()
	focus.bg_color = Color(YELLOW, 0.92)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", focus)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("pressed", focus)
	b.add_theme_color_override("font_focus_color", Color(0.07, 0.05, 0.12))
	b.add_theme_color_override("font_hover_color", Color(0.07, 0.05, 0.12))
	b.add_theme_color_override("font_pressed_color", Color(0.07, 0.05, 0.12))
	b.pressed.connect(func() -> void: Sfx.play_2d(self, "ui_ok", -6.0))
	b.pressed.connect(action)
	return b
