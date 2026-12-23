extends CanvasLayer
## Menu des options (Start en partie, bouton OPTIONS au menu principal). Met le jeu en pause.
## Onglets (LB / RB) : Visée, Tactile, Caméra, Graphismes, Son, Jeu. Chaque réglage a une ligne
## avec un curseur ou une liste de choix, et un panneau à droite qui l'explique (avec un aperçu
## pour certains : courbe de visée, champ de vision, couleur des ennemis).
## Chaque changement est appliqué et sauvegardé immédiatement. X : réinitialiser l'onglet.
## Au doigt : toucher un onglet, faire glisser un curseur, toucher ◀ / ▶ pour un choix.

const Sfx := preload("res://scripts/core/sfx.gd")
const Teams := preload("res://scripts/core/teams.gd")
const SettingsScript := preload("res://scripts/core/settings.gd")
const REPEAT_DELAY := 0.35
const REPEAT_RATE := 0.08
const YELLOW := Color(1.0, 0.8, 0.0)
const PANEL_BG := Color(0.07, 0.06, 0.12, 0.97)
const INK := Color(0.08, 0.06, 0.12)
const PANEL_SIZE := Vector2(1180, 640)
const CONFIRM_TIME := 3.0

## En partie : boutons « Reprendre » et « Quitter la partie » ; au menu principal : « Retour ».
var in_game := false

var _tabs: Array[Dictionary] = []
var _tab := 0
var _selected := 0 ## ligne choisie ; au-delà des lignes : boutons du bas
var _held := ""
var _held_t := 0.0
var _confirm := "" ## bouton en attente de confirmation (« reset » ou « quit »)
var _confirm_t := 0.0

var _root: Control
var _tab_bar: HBoxContainer
var _tab_items: Array[TabItem] = []
var _list: VBoxContainer
var _rows_ui: Array[OptionRow] = []
var _buttons: Array[FooterButton] = []
var _detail_name: Label
var _detail_value: Label
var _detail_desc: Label
var _preview: Preview
var _hints: Label


func _ready() -> void:
	layer = 110 # au-dessus de l'overlay de mesure
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tabs = [
		{title = "VISÉE", rows = [
			_numeric("sens_x_deg", "Sensibilité horizontale", 100, 400, 20, "%d °/s",
				"Vitesse de rotation à gauche et à droite quand le stick droit est poussé à fond.", "curve"),
			_numeric("sens_y_deg", "Sensibilité verticale", 60, 300, 20, "%d °/s",
				"Vitesse de rotation vers le haut et le bas. Souvent un peu plus basse que l'horizontale pour viser la tête sans trembler.", "curve"),
			_choice("curve", "Courbe de visée", [0, 1, 2], ["Linéaire", "Expo douce", "Expo forte"],
				"Réponse du stick. Linéaire : la vitesse suit le stick. Expo : les petits mouvements sont plus lents (précision), les grands plus rapides (demi-tours).", "curve"),
			_percent("deadzone_look", "Zone morte du stick droit", 0.02, 0.25, 0.01,
				"Petite course du stick ignorée au centre. Augmente-la si la caméra bouge toute seule (manette usée).", "curve"),
			_percent("deadzone_move", "Zone morte du stick gauche", 0.02, 0.25, 0.01,
				"Petite course du stick ignorée au centre pour les déplacements."),
			_choice("invert_y", "Inverser l'axe vertical", [false, true], ["Non", "Oui"],
				"Pousser le stick vers le haut fait regarder vers le bas, comme dans un avion."),
			_choice("aim_assist", "Aide à la visée", [0, 1, 2, 3], ["Désactivée", "Faible", "Moyenne", "Forte"],
				"À la manette, la visée ralentit et suit légèrement l'ennemi sous le réticule. Sans effet au tactile."),
		]},
		{title = "TACTILE", rows = [
			_choice("touch_controls", "Commandes tactiles", [0, 1, 2], ["Automatiques", "Toujours", "Jamais"],
				"Automatiques : les boutons apparaissent dès que tu touches l'écran et disparaissent quand tu prends la manette."),
			_numeric("touch_sens", "Sensibilité tactile", 8, 50, 2, "%d",
				"Vitesse de la caméra quand tu fais glisser le doigt sur la moitié droite de l'écran."),
			_percent("touch_scale", "Taille des boutons", 0.8, 1.4, 0.1,
				"Taille des boutons tactiles. Plus grands : plus faciles à toucher, mais cachent plus l'écran."),
			_choice("touch_left_fire", "Bouton de tir à gauche", [false, true], ["Non", "Oui"],
				"Un second bouton de tir sous le pouce gauche, pour tirer tout en visant avec le pouce droit."),
		]},
		{title = "CAMÉRA", rows = [
			_numeric("fov", "Champ de vision", 65, 100, 5, "%d°",
				"Angle de vue horizontal. Plus large : on voit plus de choses sur les côtés, mais les ennemis paraissent plus petits.", "fov"),
			_percent("cam_distance", "Distance de la caméra", 0.5, 1.3, 0.05,
				"Distance entre la caméra et ton héros. Plus proche : plus immersif ; plus loin : meilleure vue d'ensemble."),
			_percent("cam_shake", "Secousses de caméra", 0.0, 1.0, 0.1,
				"Mouvements de caméra aux explosions, aux tirs et aux dégâts. La visée n'est jamais déviée. 0 % si tu es sensible au mal des transports."),
			_choice("cam_shoulder", "Décalage d'épaule", [0.0, 0.2, 0.4, 0.6, 0.8], ["Centrée", "Léger", "Moyen", "Normal", "Fort"],
				"Place le héros sur la gauche de l'écran pour dégager le réticule au centre."),
		]},
		{title = "GRAPHISMES", rows = [
			_choice("fps_cap", "Limite d'images", [60, 90, 120, 0], ["60 FPS", "90 FPS", "120 FPS", "Illimitée"],
				"Nombre maximal d'images par seconde. 120 : plus fluide et plus réactif, mais le téléphone chauffe et consomme plus."),
			_choice("vsync", "Synchronisation verticale", [0, 1, 2], ["Désactivée", "Activée", "Mailbox"],
				"Évite les déchirures de l'image, au prix d'un peu de latence. Désactivée : le plus réactif."),
			_percent("render_scale", "Échelle de rendu", 0.7, 1.0, 0.05,
				"Résolution de la scène 3D (l'interface reste nette). En dessous de 100 % : image plus douce, mais plus de FPS."),
			_choice("graphics", "Qualité graphique", [0, 1, 2], ["Performance", "Équilibrée", "Ultra"],
				"Performance : le plus léger. Équilibrée : ombres douces, ombres de tous les héros, anticrénelage. Ultra : lumières qui irradient, anticrénelage ×4, davantage de particules."),
			_choice("dynamic_res", "Résolution dynamique", [false, true], ["Non", "Oui"],
				"Baisse un peu la résolution de la scène 3D quand le téléphone ne tient plus la cadence, puis la remonte. Garde le jeu fluide dans les grosses mêlées."),
			_percent("hud_scale", "Taille de l'interface", 0.8, 1.3, 0.05,
				"Taille des éléments affichés en jeu : barre de vie, capacités, munitions."),
			_choice("perf_display", "Mesure des performances", [0, 1, 2], ["Masquée", "Compacte", "Détaillée"],
				"Affiche les images par seconde et le temps de calcul en haut à droite."),
			_choice("latency_flash", "Flash de test de latence", [false, true], ["Non", "Oui"],
				"Flash blanc à chaque tir, pour mesurer la latence de l'écran avec une caméra au ralenti."),
		]},
		{title = "SON", rows = [
			_percent("master_volume", "Volume général", 0.0, 1.0, 0.1, "Volume de tout le jeu."),
			_percent("sfx_volume", "Volume des effets", 0.0, 1.0, 0.1,
				"Armes, impacts, pas et capacités."),
			_percent("voice_volume", "Volume des voix", 0.0, 1.0, 0.1, "Annonceuse et répliques des héros."),
			_percent("ambience_volume", "Volume de l'ambiance", 0.0, 1.0, 0.1,
				"Fond sonore des cartes : foule et orgue de la fête foraine, mer et mouettes du port."),
			_percent("music_volume", "Volume de la musique", 0.0, 1.0, 0.1, "Musique de l'intro, du menu et des parties."),
			_choice("match_music", "Musique en partie", [false, true], ["Non", "Oui"],
				"La musique monte quand la manche se joue : fin de contrôle, dernières secondes, prolongation."),
		]},
		{title = "JEU", rows = [
			_choice("bot_difficulty", "Difficulté des bots", [0, 1, 2], ["Facile", "Normale", "Difficile"],
				"Précision et réactivité des bots. S'applique à la partie suivante."),
			_choice("enemy_outline", "Couleur des ennemis", [0, 1, 2], ["Rouge", "Magenta", "Jaune"],
				"Couleur du contour des ennemis. Magenta ou jaune si tu distingues mal le rouge (daltonisme), ou si le rouge se perd dans le décor.", "enemy"),
			_choice("low_health_fx", "Alerte PV bas", [false, true], ["Non", "Oui"],
				"Bords de l'écran rouges, battement de cœur et son étouffé quand il te reste peu de PV."),
			_choice("play_of_game", "Action de la partie", [false, true], ["Non", "Oui"],
				"Rejoue la plus belle action de la partie, au ralenti, juste avant les résultats."),
			_choice("intro_on_launch", "Intro au lancement", [false, true], ["Non", "Oui"],
				"Joue l'intro cinématique au démarrage du jeu. Elle se revoit depuis le menu principal."),
		]},
	]
	_build_ui()
	visible = false


# --- ouverture / fermeture -------------------------------------------------------------------

func _toggle() -> void:
	visible = not visible
	Sfx.play_2d(self, "ui_ok" if visible else "ui_back", -6.0)
	get_tree().paused = visible
	_confirm = ""
	if visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_selected = 0
		_refresh()


func _switch_tab(index: int) -> void:
	_tab = wrapi(index, 0, _tabs.size())
	_selected = 0
	_confirm = ""
	_fill_rows()
	_refresh()


# --- entrées ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("pause") or (visible and Input.is_action_just_pressed("menu_back")):
		_toggle()
		return
	if not visible:
		return
	if _confirm != "":
		_confirm_t -= delta
		if _confirm_t <= 0.0:
			_confirm = ""
			_refresh()
	if Input.is_action_just_pressed("ability_1"):
		Sfx.play_2d(self, "ui_move", -8.0)
		_switch_tab(_tab - 1)
		return
	if Input.is_action_just_pressed("ability_2"):
		Sfx.play_2d(self, "ui_move", -8.0)
		_switch_tab(_tab + 1)
		return
	if Input.is_action_just_pressed("reload"):
		_press_button("reset")
		return
	if Input.is_action_just_pressed("jump") and _selected >= _rows().size():
		_press_button(_buttons[_selected - _rows().size()].id)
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


func _rows() -> Array:
	return _tabs[_tab].rows


func _navigate(action: String) -> void:
	var n_rows := _rows().size()
	var total := n_rows + _buttons.size()
	match action:
		"menu_up":
			# Des boutons on remonte à la dernière ligne ; de la première ligne on passe aux boutons
			if _selected >= n_rows:
				_selected = n_rows - 1
			elif _selected == 0:
				_selected = n_rows
			else:
				_selected -= 1
		"menu_down":
			if _selected >= n_rows:
				_selected = 0
			elif _selected == n_rows - 1:
				_selected = n_rows
			else:
				_selected += 1
		"menu_left":
			if _selected >= n_rows:
				_selected = maxi(n_rows, _selected - 1)
			else:
				_change(-1)
		"menu_right":
			if _selected >= n_rows:
				_selected = mini(total - 1, _selected + 1)
			else:
				_change(1)
	Sfx.play_2d(self, "ui_move", -10.0)
	_refresh()


func _change(step: int) -> void:
	var row: Dictionary = _rows()[_selected]
	_set_index(row, clampi(_current_index(row) + step, 0, row.values.size() - 1))


func _set_index(row: Dictionary, i: int) -> void:
	if i == _current_index(row):
		return
	Settings.set(row.key, row.values[i])
	Settings.apply()
	Settings.save_settings()


func _press_button(id: String) -> void:
	match id:
		"resume":
			_toggle()
		"reset":
			if _confirm != "reset":
				_ask_confirm("reset")
				return
			for row in _rows():
				Settings.set(row.key, SettingsScript.default_value(row.key))
			Settings.apply()
			Settings.save_settings()
			_confirm = ""
			Sfx.play_2d(self, "ui_ok", -6.0)
			_refresh()
		"quit":
			if _confirm != "quit":
				_ask_confirm("quit")
				return
			get_tree().paused = false
			Game.back_to_menu()


func _ask_confirm(id: String) -> void:
	_confirm = id
	_confirm_t = CONFIRM_TIME
	Sfx.play_2d(self, "ui_move", -6.0)
	_refresh()


# --- affichage --------------------------------------------------------------------------------

func _refresh() -> void:
	for i in _tab_items.size():
		_tab_items[i].selected = i == _tab
		_tab_items[i].queue_redraw()
	var rows := _rows()
	for i in _rows_ui.size():
		var ui := _rows_ui[i]
		var row: Dictionary = rows[i]
		ui.index = _current_index(row)
		ui.count = row.values.size()
		ui.value_text = row.labels[ui.index]
		ui.selected = i == _selected
		ui.queue_redraw()
	for i in _buttons.size():
		var b := _buttons[i]
		b.selected = _selected == rows.size() + i
		b.text = b.base_text
		if b.id == _confirm:
			b.text = "CONFIRMER ?"
		b.queue_redraw()
	# Panneau de détail : réglage choisi (ou action du bouton)
	if _selected < rows.size():
		var row: Dictionary = rows[_selected]
		_detail_name.text = row.label
		_detail_value.text = row.labels[_current_index(row)]
		var default_i := _index_of(row, SettingsScript.default_value(row.key))
		_detail_desc.text = row.desc + ("\n\nPar défaut : %s" % row.labels[default_i])
		_preview.kind = row.get("preview", "")
	else:
		var b := _buttons[_selected - rows.size()]
		_detail_name.text = {"resume": "Reprendre", "back": "Retour", "reset": "Réinitialiser l'onglet",
			"quit": "Quitter la partie"}.get(b.id, "")
		_detail_value.text = ""
		_detail_desc.text = {
			"resume": "Ferme les options et reprend la partie.",
			"back": "Ferme les options.",
			"reset": "Remet tous les réglages de l'onglet %s à leur valeur par défaut. Appuie deux fois pour confirmer." % _tabs[_tab].title,
			"quit": "Quitte la partie en cours et revient au menu principal. Appuie deux fois pour confirmer.",
		}.get(b.id, "")
		_preview.kind = ""
	_preview.queue_redraw()
	var pad := "LB / RB : onglet   ·   ↑ ↓ : choisir   ·   ← → : modifier   ·   X : réinitialiser   ·   B : retour"
	_hints.text = Controls.hint(pad, "Touche un onglet, fais glisser un curseur, touche ◀ ▶ pour changer un choix")


func _current_index(row: Dictionary) -> int:
	return _index_of(row, Settings.get(row.key))


func _index_of(row: Dictionary, current: Variant) -> int:
	var values: Array = row.values
	var best := 0
	var best_diff := INF
	for i in values.size():
		var v: Variant = values[i]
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


# --- construction -----------------------------------------------------------------------------

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_CENTER)
	_root.size = PANEL_SIZE
	_root.position = -PANEL_SIZE * 0.5
	dim.add_child(_root)
	var bg := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.set_corner_radius_all(16)
	style.border_color = YELLOW
	style.set_border_width_all(2)
	bg.add_theme_stylebox_override("panel", style)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	# En-tête : titre et onglets
	var title := Label.new()
	title.text = "OPTIONS"
	title.add_theme_font_size_override("font_size", 34)
	title.modulate = YELLOW
	title.position = Vector2(30, 16)
	_root.add_child(title)
	_tab_bar = HBoxContainer.new()
	_tab_bar.add_theme_constant_override("separation", 6)
	_tab_bar.position = Vector2(210, 22)
	_root.add_child(_tab_bar)
	_tab_bar.add_child(ButtonGlyph.new("LB"))
	for i in _tabs.size():
		var t := TabItem.new()
		t.text = _tabs[i].title
		t.gui_input.connect(_on_tab_input.bind(i))
		_tab_bar.add_child(t)
		_tab_items.append(t)
	_tab_bar.add_child(ButtonGlyph.new("RB"))

	# Liste des réglages (à gauche)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.position = Vector2(26, 92)
	_list.size = Vector2(700, 440)
	_root.add_child(_list)

	# Détail (à droite)
	var detail := Panel.new()
	var ds := StyleBoxFlat.new()
	ds.bg_color = Color(1, 1, 1, 0.04)
	ds.set_corner_radius_all(12)
	detail.add_theme_stylebox_override("panel", ds)
	detail.position = Vector2(750, 92)
	detail.size = Vector2(404, 452)
	_root.add_child(detail)
	_detail_name = _label(22, YELLOW)
	_detail_name.position = Vector2(20, 14)
	_detail_name.size = Vector2(364, 30)
	detail.add_child(_detail_name)
	_detail_value = _label(30, Color.WHITE)
	_detail_value.position = Vector2(20, 44)
	_detail_value.size = Vector2(364, 40)
	detail.add_child(_detail_value)
	_detail_desc = _label(16, Color(1, 1, 1, 0.78))
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.position = Vector2(20, 92)
	_detail_desc.size = Vector2(364, 170)
	detail.add_child(_detail_desc)
	_preview = Preview.new()
	_preview.position = Vector2(20, 270)
	_preview.size = Vector2(364, 166)
	detail.add_child(_preview)

	# Bas : aide et boutons
	_hints = _label(14, Color(1, 1, 1, 0.55))
	_hints.position = Vector2(30, 600)
	_hints.size = Vector2(700, 24)
	_root.add_child(_hints)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	buttons.position = Vector2(26, 548)
	_root.add_child(buttons)
	var defs := [["resume", "REPRENDRE"]] if in_game else [["back", "RETOUR"]]
	defs.append(["reset", "RÉINITIALISER L'ONGLET"])
	if in_game:
		defs.append(["quit", "QUITTER LA PARTIE"])
	for d in defs:
		var b := FooterButton.new()
		b.id = d[0]
		b.base_text = d[1]
		b.text = d[1]
		b.gui_input.connect(_on_button_input.bind(b))
		buttons.add_child(b)
		_buttons.append(b)
	_fill_rows()


func _fill_rows() -> void:
	for r in _rows_ui:
		r.queue_free()
	_rows_ui.clear()
	var rows := _rows()
	for i in rows.size():
		var ui := OptionRow.new()
		ui.label = rows[i].label
		ui.slider = rows[i].get("slider", false)
		ui.gui_input.connect(_on_row_input.bind(i))
		_list.add_child(ui)
		_rows_ui.append(ui)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.modulate = color
	return l


# --- tactile / souris -------------------------------------------------------------------------

func _on_tab_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Sfx.play_2d(self, "ui_move", -8.0)
		_switch_tab(index)


func _on_button_input(event: InputEvent, b: FooterButton) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_selected = _rows().size() + _buttons.find(b)
		_press_button(b.id)
		_refresh()


func _on_row_input(event: InputEvent, i: int) -> void:
	var ui := _rows_ui[i]
	var pressed: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var dragging: bool = event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if not (pressed or dragging):
		return
	var row: Dictionary = _rows()[i]
	if _selected != i:
		_selected = i
		Sfx.play_2d(self, "ui_move", -10.0)
	var x: float = event.position.x
	if ui.slider and x >= ui.track_from() - 16.0:
		# Curseur : la valeur suit le doigt
		var k := clampf((x - ui.track_from()) / (ui.track_to() - ui.track_from()), 0.0, 1.0)
		_set_index(row, roundi(k * (row.values.size() - 1)))
	elif pressed and not ui.slider and x >= ui.value_from():
		_set_index(row, clampi(_current_index(row) + (-1 if x < ui.value_mid() else 1), 0, row.values.size() - 1))
		Sfx.play_2d(self, "ui_move", -10.0)
	_refresh()


# --- définitions des réglages -----------------------------------------------------------------

func _choice(key: String, label: String, values: Array, labels: Array, desc: String, preview := "") -> Dictionary:
	return {key = key, label = label, values = values, labels = labels, desc = desc, preview = preview}


func _numeric(key: String, label: String, from: int, to: int, step: int, fmt: String, desc: String,
		preview := "") -> Dictionary:
	var values := []
	var labels := []
	for v in range(from, to + 1, step):
		values.append(float(v))
		labels.append(fmt % v)
	var d := _choice(key, label, values, labels, desc, preview)
	d.slider = true
	return d


func _percent(key: String, label: String, from: float, to: float, step: float, desc: String,
		preview := "") -> Dictionary:
	var values := []
	var labels := []
	var n := roundi((to - from) / step)
	for i in n + 1:
		var v := snappedf(from + step * i, 0.001)
		values.append(v)
		labels.append("%d %%" % roundi(v * 100.0))
	var d := _choice(key, label, values, labels, desc, preview)
	d.slider = true
	return d


# --- éléments dessinés ------------------------------------------------------------------------

## Ligne de réglage : nom à gauche ; à droite un curseur (valeurs numériques) ou ◀ choix ▶.
class OptionRow extends Control:
	const VALUE_W := 300.0
	var label := ""
	var slider := false
	var index := 0
	var count := 1
	var value_text := ""
	var selected := false

	func _init() -> void:
		custom_minimum_size = Vector2(700, 56)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func value_from() -> float:
		return size.x - VALUE_W

	func value_mid() -> float:
		return size.x - VALUE_W * 0.5

	func track_from() -> float:
		return value_from() + 4.0

	func track_to() -> float:
		return size.x - 92.0

	func _draw() -> void:
		var font := get_theme_default_font()
		var h := size.y
		# Fond : plus marqué et liseré jaune pour la ligne choisie
		draw_rect(Rect2(0, 0, size.x, h), Color(1, 1, 1, 0.1) if selected else Color(1, 1, 1, 0.035))
		if selected:
			draw_rect(Rect2(0, 0, 6, h), YELLOW)
		draw_string(font, Vector2(22, h * 0.5 + 8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 21,
			Color.WHITE if selected else Color(1, 1, 1, 0.82))
		var accent := YELLOW if selected else Color(1, 1, 1, 0.75)
		if slider:
			var x0 := track_from()
			var x1 := track_to()
			var y := h * 0.5
			var k := float(index) / maxf(count - 1, 1)
			draw_rect(Rect2(x0, y - 4, x1 - x0, 8), Color(1, 1, 1, 0.14))
			draw_rect(Rect2(x0, y - 4, (x1 - x0) * k, 8), accent)
			draw_circle(Vector2(x0 + (x1 - x0) * k, y), 11.0 if selected else 9.0, accent)
			draw_circle(Vector2(x0 + (x1 - x0) * k, y), 4.0, INK)
			draw_string(font, Vector2(x1 + 14, y + 7), value_text, HORIZONTAL_ALIGNMENT_LEFT, 80, 19, accent)
		else:
			var x0 := value_from()
			var mid := value_mid()
			var y := h * 0.5
			var arrow := Color(1, 1, 1, 0.9 if selected else 0.4)
			draw_string(font, Vector2(x0 + 6, y + 8), "◀", HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
				arrow if index > 0 else Color(1, 1, 1, 0.12))
			draw_string(font, Vector2(size.x - 30, y + 8), "▶", HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
				arrow if index < count - 1 else Color(1, 1, 1, 0.12))
			draw_string(font, Vector2(x0 + 34, y + 4), value_text, HORIZONTAL_ALIGNMENT_CENTER, VALUE_W - 68, 20, accent)
			# Repères : un point par valeur possible
			var dots_w := (count - 1) * 14.0
			for i in count:
				var p := Vector2(mid - dots_w * 0.5 + i * 14.0, y + 17)
				draw_circle(p, 3.5 if i == index else 2.5, accent if i == index else Color(1, 1, 1, 0.22))


## Onglet de la barre du haut.
class TabItem extends Control:
	var text := ""
	var selected := false

	func _init() -> void:
		custom_minimum_size = Vector2(132, 44)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		var font := get_theme_default_font()
		var r := Rect2(Vector2.ZERO, size)
		var skew := 10.0
		var pts := PackedVector2Array([r.position + Vector2(skew, 0), r.position + Vector2(r.size.x, 0),
			r.position + Vector2(r.size.x - skew, r.size.y), r.position + Vector2(0, r.size.y)])
		draw_colored_polygon(pts, YELLOW if selected else Color(1, 1, 1, 0.07))
		draw_string(font, Vector2(0, size.y * 0.5 + 7), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18,
			INK if selected else Color(1, 1, 1, 0.75))


## Pastille de bouton de manette (LB, RB) à côté des onglets.
class ButtonGlyph extends Control:
	var text := ""

	func _init(t: String) -> void:
		text = t
		custom_minimum_size = Vector2(46, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if Controls.touch_active():
			return
		var font := get_theme_default_font()
		var r := Rect2(4, 10, 38, 24)
		draw_style_box(_pill(), r)
		draw_string(font, Vector2(r.position.x, r.position.y + 17), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, INK)

	static func _pill() -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.92, 0.92, 0.95)
		s.set_corner_radius_all(12)
		return s


## Bouton du bas (Reprendre, Réinitialiser, Quitter).
class FooterButton extends Control:
	var id := ""
	var base_text := ""
	var text := ""
	var selected := false

	func _init() -> void:
		custom_minimum_size = Vector2(230, 40)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		var font := get_theme_default_font()
		var danger := id == "quit"
		var col := (Color(1.0, 0.35, 0.4) if danger else YELLOW) if selected else Color(1, 1, 1, 0.08)
		var skew := 8.0
		draw_colored_polygon(PackedVector2Array([Vector2(skew, 0), Vector2(size.x, 0), Vector2(size.x - skew, size.y),
			Vector2(0, size.y)]), col)
		draw_string(font, Vector2(0, size.y * 0.5 + 6), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16,
			INK if selected else Color(1, 1, 1, 0.8))


## Aperçu du réglage choisi : courbe de visée, champ de vision ou couleur des ennemis.
class Preview extends Control:
	var kind := ""

	func _draw() -> void:
		match kind:
			"curve":
				_draw_curve()
			"fov":
				_draw_fov()
			"enemy":
				_draw_enemy()

	func _draw_curve() -> void:
		var font := get_theme_default_font()
		var box := Rect2(34, 6, 200, 130)
		draw_rect(box, Color(1, 1, 1, 0.05))
		draw_rect(box, Color(1, 1, 1, 0.2), false, 1.0)
		var dz: float = Settings.deadzone_look
		draw_rect(Rect2(box.position.x, box.position.y, box.size.x * dz, box.size.y), Color(1.0, 0.35, 0.4, 0.25))
		var pts := PackedVector2Array()
		for i in 41:
			var x := i / 40.0
			var y := 0.0
			if x > dz:
				y = pow((x - dz) / (1.0 - dz), Settings.curve_exponent())
			pts.append(box.position + Vector2(x * box.size.x, (1.0 - y) * box.size.y))
		draw_polyline(pts, YELLOW, 3.0, true)
		draw_string(font, Vector2(box.position.x, box.end.y + 20), "Stick poussé →", HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			Color(1, 1, 1, 0.5))
		draw_string(font, Vector2(box.end.x + 12, box.position.y + 14), "Vitesse", HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			Color(1, 1, 1, 0.5))
		draw_string(font, Vector2(box.end.x + 12, box.position.y + 34), "%d °/s" % roundi(Settings.sens_x_deg),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, YELLOW)
		draw_string(font, Vector2(box.end.x + 12, box.end.y - 4), "zone morte", HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
			Color(1.0, 0.5, 0.55, 0.8))

	func _draw_fov() -> void:
		var font := get_theme_default_font()
		var apex := Vector2(size.x * 0.5, size.y - 14)
		var half := deg_to_rad(Settings.fov * 0.5)
		var r := 130.0
		var pts := PackedVector2Array([apex])
		for i in 25:
			var a := -half + 2.0 * half * i / 24.0
			pts.append(apex + Vector2(sin(a), -cos(a)) * r)
		draw_colored_polygon(pts, Color(1.0, 0.8, 0.0, 0.18))
		draw_polyline(pts + PackedVector2Array([apex]), YELLOW, 2.0, true)
		draw_circle(apex, 7.0, Color.WHITE)
		draw_string(font, Vector2(0, apex.y - r * 0.5), "%d°" % roundi(Settings.fov), HORIZONTAL_ALIGNMENT_CENTER,
			size.x, 22, Color.WHITE)

	func _draw_enemy() -> void:
		# Silhouette d'ennemi avec le contour choisi, sur un fond de fête foraine (rouge et orange)
		var c := Vector2(size.x * 0.5, size.y * 0.5 + 6)
		var bg := Rect2(c.x - 150, 4, 300, size.y - 8)
		draw_rect(bg, Color(0.98, 0.72, 0.45))
		for i in 6:
			draw_rect(Rect2(bg.position.x + i * 50, bg.position.y, 25, bg.size.y * 0.45), Color(0.92, 0.2, 0.22))
		var col := Teams.enemy_outline()
		for pass_i in 2:
			var grow := 4.0 if pass_i == 0 else 0.0
			var fill := col if pass_i == 0 else Color(0.25, 0.45, 0.75)
			draw_circle(c + Vector2(0, -46), 17.0 + grow, fill)
			var body := Rect2(c.x - 24 - grow, c.y - 28 - grow, 48 + grow * 2.0, 70 + grow * 2.0)
			draw_rect(body, fill)
			draw_rect(Rect2(c.x - 22 - grow, c.y + 40 - grow, 18 + grow * 2.0, 34 + grow), fill)
			draw_rect(Rect2(c.x + 4 - grow, c.y + 40 - grow, 18 + grow * 2.0, 34 + grow), fill)
