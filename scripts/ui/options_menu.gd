extends CanvasLayer
## Menu d'options (Start) navigable à la manette. Met le jeu en pause.
## Chaque changement est appliqué et sauvegardé immédiatement.

const Sfx := preload("res://scripts/core/sfx.gd")
const REPEAT_DELAY := 0.35
const REPEAT_RATE := 0.1

var _rows: Array[Dictionary] = []
var _labels: Array[Label] = []
var _selected := 0
var _panel: PanelContainer
var _held := ""
var _held_t := 0.0
var _footer: Label


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rows = [
		_numeric("sens_x_deg", "Sensibilité horizontale", 100, 400, 20, "%d °/s"),
		_numeric("sens_y_deg", "Sensibilité verticale", 60, 300, 20, "%d °/s"),
		_percent("deadzone_look", "Zone morte stick droit", 0.02, 0.25, 0.01),
		_percent("deadzone_move", "Zone morte stick gauche", 0.02, 0.25, 0.01),
		_choice("curve", "Courbe de visée", [0, 1, 2], ["Linéaire", "Expo douce", "Expo forte"]),
		_choice("invert_y", "Inverser l'axe vertical", [false, true], ["Non", "Oui"]),
		_percent("cam_distance", "Distance de la caméra", 0.5, 1.3, 0.05),
		_choice("cam_shoulder", "Décalage d'épaule", [0.0, 0.2, 0.4, 0.6, 0.8], ["Centrée", "Léger", "Moyen", "Normal", "Fort"]),
		_numeric("fov", "Champ de vision", 65, 100, 5, "%d°"),
		_choice("aim_assist", "Aide à la visée", [0, 1, 2, 3], ["Désactivée", "Faible", "Moyenne", "Forte"]),
		_choice("touch_controls", "Commandes tactiles", [0, 1, 2], ["Automatiques", "Toujours", "Jamais"]),
		_numeric("touch_sens", "Sensibilité tactile", 8, 50, 2, "%d"),
		_percent("touch_scale", "Taille des boutons tactiles", 0.8, 1.4, 0.1),
		_choice("touch_left_fire", "Bouton de tir à gauche", [false, true], ["Non", "Oui"]),
		_choice("bot_difficulty", "Difficulté des bots (partie suivante)", [0, 1, 2], ["Facile", "Normale", "Difficile"]),
		_choice("fps_cap", "Limite d'images", [60, 90, 120, 0], ["60 FPS", "90 FPS", "120 FPS", "Illimitée"]),
		_choice("vsync", "Synchronisation verticale", [0, 1, 2], ["Désactivée", "Activée", "Mailbox"]),
		_percent("render_scale", "Échelle de rendu", 0.7, 1.0, 0.05),
		_choice("shadows", "Ombres", [false, true], ["Non", "Oui"]),
		_percent("hud_scale", "Échelle du HUD", 0.8, 1.3, 0.05),
		_choice("show_perf", "Overlay de mesure", [false, true], ["Masqué", "Affiché"]),
		_choice("latency_flash", "Flash test de latence", [false, true], ["Non", "Oui"]),
		_percent("music_volume", "Volume de la musique", 0.0, 1.0, 0.1),
		_choice("intro_on_launch", "Intro au lancement", [false, true], ["Non", "Oui"]),
		_choice("low_health_fx", "Alerte PV bas (écran et son)", [false, true], ["Non", "Oui"]),
		{key = "", label = "Reprendre la partie", action = _toggle},
		{key = "", label = "Quitter vers le menu principal", action = Game.back_to_menu},
	]
	_build_ui()
	visible = false


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("pause") or (visible and Input.is_action_just_pressed("menu_back")):
		_toggle()
		return
	if not visible:
		return
	if Input.is_action_just_pressed("jump") and _rows[_selected].has("action"):
		Sfx.play_2d(self, "ui_ok", -6.0)
		_rows[_selected].action.call()
		return
	for action in ["menu_up", "menu_down", "menu_left", "menu_right"]:
		if Input.is_action_just_pressed(action):
			_held = action
			_held_t = REPEAT_DELAY
			_navigate(action)
		elif action == _held and Input.is_action_pressed(action):
			_held_t -= delta
			if _held_t <= 0.0:
				_held_t = REPEAT_RATE
				_navigate(action)
		elif action == _held:
			_held = ""


func _toggle() -> void:
	visible = not visible
	Sfx.play_2d(self, "ui_ok" if visible else "ui_back", -6.0)
	get_tree().paused = visible
	if visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_refresh()


func _navigate(action: String) -> void:
	Sfx.play_2d(self, "ui_move", -10.0)
	match action:
		"menu_up":
			_selected = wrapi(_selected - 1, 0, _rows.size())
		"menu_down":
			_selected = wrapi(_selected + 1, 0, _rows.size())
		"menu_left":
			_change(-1)
		"menu_right":
			_change(1)
	_refresh()


func _change(step: int) -> void:
	var row := _rows[_selected]
	if row.has("action"):
		return
	var values: Array = row.values
	var i := clampi(_current_index(row) + step, 0, values.size() - 1)
	Settings.set(row.key, values[i])
	Settings.apply()
	Settings.save_settings()


func _current_index(row: Dictionary) -> int:
	var current = Settings.get(row.key)
	var values: Array = row.values
	var best := 0
	var best_diff := INF
	for i in values.size():
		var v = values[i]
		var diff := INF
		if _is_number(v) and _is_number(current):
			diff = absf(float(v) - float(current))
		elif typeof(v) == typeof(current) and v == current:
			diff = 0.0
		if diff < best_diff:
			best_diff = diff
			best = i
	return best


static func _is_number(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


func _refresh() -> void:
	_footer.text = Controls.hint("Haut/Bas : choisir · Gauche/Droite : modifier · Start ou B : reprendre",
		"Touche la moitié gauche d'une ligne pour diminuer, la moitié droite pour augmenter")
	for i in _rows.size():
		var row := _rows[i]
		var selected := i == _selected
		if row.has("action"):
			_labels[i].text = (">  " if selected else "    ") + row.label
		else:
			var value_text: String = row.labels[_current_index(row)]
			_labels[i].text = (">  " if selected else "    ") + "%s   < %s >" % [row.label, value_text]
		_labels[i].modulate = Color(1.0, 0.85, 0.2) if selected else Color(1, 1, 1, 0.85)


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.12, 0.92)
	style.set_content_margin_all(28)
	style.set_corner_radius_all(14)
	style.border_color = Color(1.0, 0.8, 0.0)
	style.set_border_width_all(2)
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)

	var title := Label.new()
	title.text = "OPTIONS"
	title.add_theme_font_size_override("font_size", 32)
	title.modulate = Color(1.0, 0.8, 0.0)
	box.add_child(title)
	# Deux colonnes, pour tenir sur l'écran d'un téléphone
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 36)
	box.add_child(columns)
	var half := ceili(_rows.size() / 2.0)
	var col: VBoxContainer
	for i in _rows.size():
		if i % half == 0:
			col = VBoxContainer.new()
			col.add_theme_constant_override("separation", 1)
			col.custom_minimum_size.x = 520
			columns.add_child(col)
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 18)
		label.custom_minimum_size.y = 30
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.gui_input.connect(_on_row_input.bind(i, label))
		col.add_child(label)
		_labels.append(label)
	_footer = Label.new()
	_footer.add_theme_font_size_override("font_size", 15)
	_footer.modulate = Color(1, 1, 1, 0.6)
	box.add_child(_footer)


## Au doigt (ou à la souris) : toucher une ligne la choisit ; moitié gauche = diminuer, moitié droite = augmenter.
func _on_row_input(event: InputEvent, index: int, label: Label) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	label.accept_event()
	_selected = index
	var row := _rows[index]
	if row.has("action"):
		Sfx.play_2d(self, "ui_ok", -6.0)
		row.action.call()
		return
	Sfx.play_2d(self, "ui_move", -10.0)
	_change(-1 if event.position.x < label.size.x * 0.5 else 1)
	_refresh()


func _choice(key: String, label: String, values: Array, labels: Array) -> Dictionary:
	return {key = key, label = label, values = values, labels = labels}


func _numeric(key: String, label: String, from: int, to: int, step: int, fmt: String) -> Dictionary:
	var values := []
	var labels := []
	for v in range(from, to + 1, step):
		values.append(float(v))
		labels.append(fmt % v)
	return _choice(key, label, values, labels)


func _percent(key: String, label: String, from: float, to: float, step: float) -> Dictionary:
	var values := []
	var labels := []
	var n := roundi((to - from) / step)
	for i in n + 1:
		var v := snappedf(from + step * i, 0.001)
		values.append(v)
		labels.append("%d %%" % roundi(v * 100.0))
	return _choice(key, label, values, labels)
