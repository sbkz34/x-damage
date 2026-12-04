extends Node
## Entrées : actions manette (+ clavier/souris pour tester sur PC), lecture brute des sticks
## avec zone morte radiale et courbe de réponse. Aucun lissage n'est appliqué ici.

## Émis à l'instant où une touche est pressée, pour le test de latence filmé au ralenti.
signal press_flash

const TRIGGER_THRESHOLD := 0.3

## Manette active : la dernière qui a envoyé un événement.
var device := 0
## Commandes tactiles : dernier mode d'entrée utilisé (écran touché = vrai, manette ou clavier = faux).
var touch_mode := false
var touch_move := Vector2.ZERO ## joystick virtuel (même convention que le stick gauche)
var touch_fire := false ## bouton de tir tactile maintenu
var touch_guard := false ## bouton tactile de garde (Gong) ou de lunette (Mira) maintenu

signal input_mode_changed


func _ready() -> void:
	# Chaque événement manette est traité tel quel, sans regroupement d'une image à l'autre.
	Input.use_accumulated_input = false
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		device = pads[0]
	_setup_actions()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		device = event.device
	# Bascule automatique tactile <-> manette selon la dernière entrée franche
	if event is InputEventScreenTouch and event.pressed:
		_set_touch_mode(true)
	elif (event is InputEventJoypadButton and event.pressed) \
			or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.6) \
			or (event is InputEventKey and event.pressed):
		_set_touch_mode(false)
	if not Settings.latency_flash:
		return
	if (event is InputEventJoypadButton and event.pressed) \
			or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventKey and event.pressed and not event.echo) \
			or event.is_action_pressed("fire") or event.is_action_pressed("alt_fire"):
		press_flash.emit()


## Commandes tactiles affichées ? (réglage « automatique » : selon la dernière entrée utilisée)
func touch_active() -> bool:
	match Settings.touch_controls:
		1:
			return true
		2:
			return false
	return touch_mode


func _set_touch_mode(on: bool) -> void:
	if touch_mode != on:
		touch_mode = on
		input_mode_changed.emit()


## Texte d'un bouton selon le mode d'entrée (manette ou tactile).
func hint(pad: String, touch: String) -> String:
	return touch if touch_active() else pad


## Déplacement : x = droite, y = bas (stick vers l'avant = y négatif).
func get_move() -> Vector2:
	var stick := Vector2(
		Input.get_joy_axis(device, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
	var v := shape(stick, Settings.deadzone_move, 1.0)
	var keys := Input.get_vector("move_left", "move_right", "move_forward", "move_back", 0.0)
	if keys != Vector2.ZERO:
		v = keys
	if touch_move != Vector2.ZERO:
		v = touch_move
	return v.limit_length(1.0)


## Visée au stick droit, après zone morte et courbe (valeurs entre -1 et 1).
func get_look_stick() -> Vector2:
	var stick := Vector2(
		Input.get_joy_axis(device, JOY_AXIS_RIGHT_X),
		Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
	return shape(stick, Settings.deadzone_look, Settings.curve_exponent())


## Zone morte radiale + courbe de réponse sur l'amplitude (la direction est conservée).
static func shape(v: Vector2, deadzone: float, exponent: float) -> Vector2:
	var m := v.length()
	if m <= deadzone:
		return Vector2.ZERO
	var n := clampf((m - deadzone) / (1.0 - deadzone), 0.0, 1.0)
	return v / m * pow(n, exponent)


func _setup_actions() -> void:
	# Sur téléphone, Godot transforme aussi chaque toucher en clic de souris : on ne lie donc pas la souris
	# aux actions de jeu (sinon toucher l'écran tirerait).
	var mouse := not OS.has_feature("mobile")
	_action("jump", [_btn(JOY_BUTTON_A), _key(KEY_SPACE)])
	_action("ability_1", [_btn(JOY_BUTTON_LEFT_SHOULDER), _key(KEY_SHIFT)])
	_action("ability_2", [_btn(JOY_BUTTON_RIGHT_SHOULDER), _key(KEY_E)])
	_action("ability_3", [_btn(JOY_BUTTON_RIGHT_STICK), _key(KEY_F)])
	_action("ultimate", [_btn(JOY_BUTTON_Y), _key(KEY_Q)])
	_action("reload", [_btn(JOY_BUTTON_X), _key(KEY_R)])
	_action("crouch", [_btn(JOY_BUTTON_B), _key(KEY_C)])
	_action("fire", [_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)] + ([_mouse(MOUSE_BUTTON_LEFT)] if mouse else []), TRIGGER_THRESHOLD)
	_action("alt_fire", [_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)] + ([_mouse(MOUSE_BUTTON_RIGHT)] if mouse else []), TRIGGER_THRESHOLD)
	_action("hero_change", [_btn(JOY_BUTTON_DPAD_UP), _key(KEY_H)])
	_action("pause", [_btn(JOY_BUTTON_START), _key(KEY_ESCAPE)])
	_action("toggle_perf", [_key(KEY_F3)]) # l'affichage de performances se règle aussi dans les options
	_action("scoreboard", [_btn(JOY_BUTTON_BACK), _key(KEY_TAB)])
	# Touches physiques (position QWERTY) : WASD = ZQSD sur un clavier AZERTY.
	_action("move_forward", [_key(KEY_W)])
	_action("move_back", [_key(KEY_S)])
	_action("move_left", [_key(KEY_A)])
	_action("move_right", [_key(KEY_D)])
	# Navigation dans le menu d'options
	_action("menu_up", [_btn(JOY_BUTTON_DPAD_UP), _axis(JOY_AXIS_LEFT_Y, -1.0), _key(KEY_UP)], 0.6)
	_action("menu_down", [_btn(JOY_BUTTON_DPAD_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0), _key(KEY_DOWN)], 0.6)
	_action("menu_left", [_btn(JOY_BUTTON_DPAD_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0), _key(KEY_LEFT)], 0.6)
	_action("menu_right", [_btn(JOY_BUTTON_DPAD_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0), _key(KEY_RIGHT)], 0.6)
	_action("menu_back", [_btn(JOY_BUTTON_B), _key(KEY_BACKSPACE)])
	# Menus Godot (boutons) : croix directionnelle et A de la manette.
	for pair in [["ui_up", JOY_BUTTON_DPAD_UP], ["ui_down", JOY_BUTTON_DPAD_DOWN],
			["ui_left", JOY_BUTTON_DPAD_LEFT], ["ui_right", JOY_BUTTON_DPAD_RIGHT], ["ui_accept", JOY_BUTTON_A]]:
		InputMap.action_add_event(pair[0], _btn(pair[1]))


func _action(action: StringName, events: Array, deadzone := 0.5) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, deadzone)
	for e in events:
		InputMap.action_add_event(action, e)


func _btn(index: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = index
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = -1
	e.axis = axis
	e.axis_value = value
	return e


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _mouse(index: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = index
	return e
