extends CanvasLayer
## Commandes tactiles, façon jeux de tir mobiles :
## - moitié gauche : joystick flottant (il apparaît sous le pouce) ;
## - moitié droite : glisser pour viser ; le bouton de tir vise aussi pendant qu'on le maintient ;
## - les icônes d'aptitudes du HUD (en bas à droite) sont directement les boutons ;
## - boutons : tir (à droite, et un second à gauche), saut, rechargement, garde (Gong, à maintenir),
##   pause, changement de héros ;
## - mort : flèches pour changer d'allié observé.
## Réactivité : tout part dans l'événement tactile lui-même (hero.press, rotation de la caméra),
## sans passer par la boucle d'actions de Godot.

signal hero_change_requested

const YELLOW := Color(1.0, 0.8, 0.0)

var hero: Node
var rig: Node
var hud: Node
var mode: Node ## null à l'entraînement
var can_change_hero: Callable ## () -> bool
var scoreboard: Node ## tableau des scores (null à l'entraînement)

var _pad: Pad
var _touches := {} ## index du doigt -> rôle ("move", "look", "fire", "btn:<nom>", "slot:<aptitude>")
var _move_origin := Vector2.ZERO
var _move_pos := Vector2.ZERO
var _pressed := {} ## bouton -> vrai pendant l'appui (retour visuel)


class Pad extends Control:
	var owner_layer: Node

	func _draw() -> void:
		owner_layer.draw_pad(self)


func _ready() -> void:
	layer = 12
	_pad = Pad.new()
	_pad.owner_layer = self
	_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pad)
	Controls.input_mode_changed.connect(_refresh_visible)
	Settings.changed.connect(_refresh_visible)
	_refresh_visible()


func _refresh_visible() -> void:
	visible = Controls.touch_active()
	if not visible:
		_release_all()


var _sig := ""


func _process(_delta: float) -> void:
	if not visible:
		return
	# Redessin seulement quand l'affichage change (doigts, boutons, vivant/mort, bouton de héros)
	var guard := ""
	if hero.data.guard or hero.data.scope_fov > 0.0:
		guard = "%s|%s|%d|%d" % [hero.is_guarding(), hero.is_scoped(), int(hero.guard_ratio_used() * 40.0), ceili(hero.guard_cooldown_left() * 10.0)]
	var sig := "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [_icons_left(), _touches, _pressed, _move_origin, _move_pos, hero.alive, _hero_button_rect() if _hero_button_visible() else Rect2(),
		hero.input_locked, guard]
	if sig != _sig:
		_sig = sig
		_pad.queue_redraw()


# ---------------------------------------------------------------- Disposition
func _s() -> float:
	return Settings.touch_scale


func _size() -> Vector2:
	return _pad.size


## Boutons ronds : nom -> [centre, rayon]
func _buttons() -> Dictionary:
	var v := _size()
	var s := _s()
	var b := {}
	if hero.alive:
		b["fire"] = [Vector2(v.x - 170 * s, v.y - 330 * s), 66 * s]
		b["jump"] = [Vector2(minf(v.x - 430 * s, _icons_left() - 66 * s), v.y - 92 * s), 50 * s]
		b["reload"] = [Vector2(v.x - 300 * s, v.y - 262 * s), 34 * s]
		if hero.data.guard or hero.data.scope_fov > 0.0:
			b["guard"] = [Vector2(v.x - 300 * s, v.y - 420 * s), 44 * s] # garde ou lunette : à maintenir
		if Settings.touch_left_fire:
			b["fire_left"] = [Vector2(130 * s, v.y - 440 * s), 48 * s]
	else:
		b["spectate_prev"] = [Vector2(v.x * 0.5 - 260 * s, v.y - 170 * s), 40 * s]
		b["spectate_next"] = [Vector2(v.x * 0.5 + 260 * s, v.y - 170 * s), 40 * s]
	b["pause"] = [Vector2(v.x * 0.5 - 300 * s, 40 * s), 28 * s] # à gauche du panneau du point
	if scoreboard:
		b["scores"] = [Vector2(v.x * 0.5 + 300 * s, 40 * s), 28 * s] # à droite : tableau des scores
	return b


## Zones occupées par les commandes (joystick, boutons, changement de héros), pour que le reste les évite.
func occupied() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var s := _s()
	if hero.alive:
		out.append(Rect2(Vector2(200 * s, _size().y - 250 * s) - Vector2.ONE * 80 * s, Vector2.ONE * 160 * s))
	var buttons := _buttons()
	for name in buttons:
		out.append(Rect2(buttons[name][0] - Vector2.ONE * buttons[name][1], Vector2.ONE * buttons[name][1] * 2.0))
	if _hero_button_visible():
		out.append(_hero_button_rect())
	return out


## Bord gauche des icônes d'aptitudes : le saut se place à côté, même quand un combo en ajoute une.
func _icons_left() -> float:
	var x := _size().x
	for slot in [&"ability_1", &"ability_2", &"ability_3", &"ultimate"]:
		var rect: Rect2 = hud.icon_rect(slot)
		if rect.has_area():
			x = minf(x, rect.position.x)
	return x


func _hero_button_rect() -> Rect2:
	var v := _size()
	var s := _s()
	var w := 250 * s
	var h := 54 * s
	# Compte à rebours : à gauche du chiffre, car les team-ups occupent le bas de l'écran
	if hero.alive and mode and mode.phase == mode.Phase.SETUP:
		return Rect2(v.x * 0.5 - 92.0 - w, v.y * 0.5 - 122.0 - h * 0.5, w, h)
	var y := v.y - 260 * s if hero.alive else v.y - 300 * s
	return Rect2(v.x * 0.5 - w * 0.5, y, w, h)


func _hero_button_visible() -> bool:
	return can_change_hero.is_valid() and can_change_hero.call()


# ---------------------------------------------------------------- Entrées
func _input(event: InputEvent) -> void:
	if not visible or hero.input_locked:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_press(event.index, event.position)
		else:
			_on_release(event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_on_drag(event.index, event.position, event.relative)
		get_viewport().set_input_as_handled()


func _on_press(index: int, pos: Vector2) -> void:
	# 1. Boutons ronds
	var buttons := _buttons()
	for name in buttons:
		var c: Vector2 = buttons[name][0]
		var r: float = buttons[name][1]
		if pos.distance_to(c) <= r * 1.15:
			_press_button(index, name)
			return
	# 2. Bouton « changer de héros »
	if _hero_button_visible() and _hero_button_rect().grow(8).has_point(pos):
		_pressed["hero"] = true
		_touches[index] = "btn:hero"
		hero_change_requested.emit()
		return
	# 3. Icônes d'aptitudes du HUD
	for slot in [&"ability_1", &"ability_2", &"ability_3", &"ultimate"]:
		var rect: Rect2 = hud.icon_rect(slot)
		if rect.has_area() and rect.grow(6).has_point(pos):
			_touches[index] = "slot:" + String(slot)
			_pressed[String(slot)] = true
			if hero.alive:
				hero.press(slot)
			elif rig:
				rig.spectate_step(-1 if slot == &"ability_1" else 1)
			return
	# 4. Joystick (gauche) ou visée (droite)
	if pos.x < _size().x * 0.42 and hero.alive:
		_touches[index] = "move"
		_move_origin = pos
		_move_pos = pos
		Controls.touch_move = Vector2.ZERO
	else:
		_touches[index] = "look"


func _press_button(index: int, name: String) -> void:
	_touches[index] = "btn:" + name
	_pressed[name] = true
	match name:
		"fire", "fire_left":
			Controls.touch_fire = true
			hero.press(&"fire")
		"jump":
			hero.press(&"jump")
		"guard":
			Controls.touch_guard = true
		"reload":
			hero.press(&"reload")
		"pause":
			var e := InputEventAction.new()
			e.action = &"pause"
			e.pressed = true
			Input.parse_input_event(e)
			var up := InputEventAction.new()
			up.action = &"pause"
			up.pressed = false
			Input.parse_input_event.call_deferred(up)
			_release_all() # le jeu se met en pause : les doigts posés ne seront plus suivis
		"scores":
			scoreboard.touch_open = not scoreboard.touch_open
		"spectate_prev":
			rig.spectate_step(-1)
		"spectate_next":
			rig.spectate_step(1)


func _on_drag(index: int, pos: Vector2, relative: Vector2) -> void:
	var role: String = _touches.get(index, "")
	match role:
		"move":
			var radius := 80.0 * _s()
			var d := pos - _move_origin
			if d.length() > radius:
				# Le joystick suit le pouce s'il dépasse le bord.
				_move_origin = pos - d.limit_length(radius)
				d = pos - _move_origin
			_move_pos = pos
			var v := d / radius
			Controls.touch_move = Vector2.ZERO if v.length() < 0.12 else v.limit_length(1.0)
		"look", "btn:fire", "btn:fire_left", "btn:guard":
			rig.touch_look(relative)


func _on_release(index: int) -> void:
	var role: String = _touches.get(index, "")
	_touches.erase(index)
	if role == "move":
		Controls.touch_move = Vector2.ZERO
	elif role.begins_with("btn:"):
		var name := role.substr(4)
		_pressed.erase(name)
		if name == "fire" or name == "fire_left":
			Controls.touch_fire = _touches.values().has("btn:fire") or _touches.values().has("btn:fire_left")
		elif name == "guard":
			Controls.touch_guard = _touches.values().has("btn:guard")
	elif role.begins_with("slot:"):
		_pressed.erase(role.substr(5))


func _release_all() -> void:
	_touches.clear()
	_pressed.clear()
	Controls.touch_move = Vector2.ZERO
	Controls.touch_fire = false
	Controls.touch_guard = false


# ---------------------------------------------------------------- Dessin
func draw_pad(c: Control) -> void:
	if hero.input_locked:
		return
	var s := _s()
	var font := ThemeDB.fallback_font
	# Joystick : sous le pouce quand il est utilisé, sinon un repère discret
	if hero.alive:
		var moving := _touches.values().has("move")
		var base := _move_origin if moving else Vector2(200 * s, _size().y - 250 * s) # au-dessus des munitions
		var knob := _move_pos if moving else base
		c.draw_circle(base, 80 * s, Color(0, 0, 0, 0.22 if moving else 0.12))
		c.draw_arc(base, 80 * s, 0, TAU, 48, Color(1, 1, 1, 0.45 if moving else 0.25), 2.5 * s, true)
		c.draw_circle(knob, 34 * s, Color(1, 1, 1, 0.55 if moving else 0.3))
	var buttons := _buttons()
	for name in buttons:
		var center: Vector2 = buttons[name][0]
		var r: float = buttons[name][1]
		var on: bool = _pressed.has(name)
		var fill := Color(1, 1, 1, 0.35) if on else Color(0, 0, 0, 0.3)
		if name.begins_with("fire"):
			fill = Color(1.0, 0.24, 0.43, 0.75 if on else 0.45)
		var cd := 0.0
		if name == "guard":
			cd = hero.guard_cooldown_left()
			if hero.is_guarding() or hero.is_scoped():
				fill = Color(YELLOW, 0.65)
		c.draw_circle(center, r, fill)
		c.draw_arc(center, r, 0, TAU, 48, Color(1, 1, 1, 0.7), 2.5 * s, true)
		if name == "guard" and hero.is_guarding():
			# durée de garde restante
			c.draw_arc(center, r + 5 * s, -PI / 2, -PI / 2 + TAU * (1.0 - hero.guard_ratio_used()), 48, YELLOW, 5 * s, true)
		if cd > 0.0:
			var txt := ("%d" % ceili(cd)) if cd >= 1.0 else ("%.1f" % cd)
			var fs := int(26 * s)
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			c.draw_circle(center, r, Color(0, 0, 0, 0.45))
			c.draw_string(font, center + Vector2(-tw * 0.5, fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		else:
			_draw_icon(c, name, center, r)
	if _hero_button_visible():
		var rect := _hero_button_rect()
		var on: bool = _pressed.has("hero")
		_skewed(c, rect, YELLOW if on else Color(0.1, 0.08, 0.16, 0.85), 12 * s)
		_skewed(c, rect.grow(-3 * s), Color(0.1, 0.08, 0.16, 0.85) if not on else YELLOW, 10 * s)
		var text := "CHANGER DE HÉROS"
		var fs := int(20 * s)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(font, Vector2(rect.get_center().x - w * 0.5, rect.get_center().y + fs * 0.35), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.08, 0.16) if on else YELLOW)
	# Retour visuel sur les icônes d'aptitudes touchées
	for slot in [&"ability_1", &"ability_2", &"ability_3", &"ultimate"]:
		if _pressed.has(String(slot)):
			var rect: Rect2 = hud.icon_rect(slot)
			c.draw_rect(rect, Color(1, 1, 1, 0.18))


func _draw_icon(c: Control, name: String, p: Vector2, r: float) -> void:
	var w := Color.WHITE
	var t := maxf(2.0, r * 0.08)
	match name:
		"fire", "fire_left":
			c.draw_arc(p, r * 0.42, 0, TAU, 32, w, t, true)
			for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				c.draw_line(p + dir * r * 0.25, p + dir * r * 0.62, w, t, true)
			c.draw_circle(p, t, w)
		"jump":
			for k in 2:
				var y := p.y + r * (0.2 - k * 0.32)
				c.draw_polyline(PackedVector2Array([Vector2(p.x - r * 0.38, y + r * 0.18), Vector2(p.x, y - r * 0.18),
					Vector2(p.x + r * 0.38, y + r * 0.18)]), w, t * 1.3, true)
		"reload":
			c.draw_arc(p, r * 0.45, 0.4, TAU - 0.4, 24, w, t, true)
			var tip := p + Vector2(cos(0.4), sin(0.4)) * r * 0.45
			c.draw_colored_polygon(PackedVector2Array([tip + Vector2(-r * 0.22, -r * 0.05), tip + Vector2(r * 0.18, -r * 0.02),
				tip + Vector2(0, r * 0.25)]), w)
		"scores":
			for k in 3:
				c.draw_rect(Rect2(p.x - r * 0.42, p.y - r * 0.36 + k * r * 0.3, r * 0.84, r * 0.14), w)
		"guard" when not hero.data.guard: # lunette : cercle et réticule
			c.draw_arc(p, r * 0.42, 0, TAU, 24, w, t, true)
			c.draw_line(p + Vector2(-r * 0.6, 0), p + Vector2(r * 0.6, 0), w, t * 0.7, true)
			c.draw_line(p + Vector2(0, -r * 0.6), p + Vector2(0, r * 0.6), w, t * 0.7, true)
		"guard": # bouclier et deux gants levés
			var sh := PackedVector2Array([p + Vector2(-r * 0.48, -r * 0.45), p + Vector2(r * 0.48, -r * 0.45),
				p + Vector2(r * 0.45, r * 0.06), p + Vector2(0, r * 0.52), p + Vector2(-r * 0.45, r * 0.06),
				p + Vector2(-r * 0.48, -r * 0.45)])
			c.draw_polyline(sh, w, t, true)
			c.draw_circle(p + Vector2(-r * 0.18, -r * 0.06), r * 0.16, w)
			c.draw_circle(p + Vector2(r * 0.18, -r * 0.06), r * 0.16, w)
		"pause":
			c.draw_rect(Rect2(p.x - r * 0.32, p.y - r * 0.38, r * 0.2, r * 0.76), w)
			c.draw_rect(Rect2(p.x + r * 0.12, p.y - r * 0.38, r * 0.2, r * 0.76), w)
		"spectate_prev", "spectate_next":
			var d := -1.0 if name == "spectate_prev" else 1.0
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(d * r * 0.4, 0), p + Vector2(-d * r * 0.25, -r * 0.4),
				p + Vector2(-d * r * 0.25, r * 0.4)]), w)


func _skewed(c: Control, r: Rect2, color: Color, skew: float) -> void:
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(r.position.x + skew, r.position.y), Vector2(r.end.x, r.position.y),
		Vector2(r.end.x - skew, r.end.y), Vector2(r.position.x, r.end.y)]), color)
