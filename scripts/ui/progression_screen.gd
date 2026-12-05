extends CanvasLayer
## Écran « Progression » (menu principal) : niveau du compte, défis du jour, et pour chaque héros son
## niveau de maîtrise et ses tenues. Manette : haut / bas = héros, gauche / droite = tenue
## (équipée si elle est débloquée, sinon seulement essayée), B = retour. Au doigt : toucher un héros
## ou une tenue, et le bouton Retour.

signal closed

const Sfx := preload("res://scripts/core/sfx.gd")
const HeroShowcase := preload("res://scripts/ui/hero_showcase.gd")
const YELLOW := Color(1.0, 0.8, 0.0)
const INK := Color(0.08, 0.06, 0.12)
const PANEL := Vector2(1180, 640)
const HEROES := ["bulle", "zip", "brikk", "bosco", "gong", "mira", "doc_fizz"]
const ROLE_NAMES := ["TANK", "DÉGÂTS", "SOUTIEN"]

var _view: Control
var _showcase: Control
var _hero_i := 0
var _skin_i := 0 ## tenue affichée (peut être verrouillée : simple essai)
var _datas := {}
var _held := ""
var _held_t := 0.0


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true # le menu principal derrière ne reçoit plus les appuis
	for id in HEROES:
		_datas[id] = load("res://heroes/%s.tres" % id)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.96)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_CENTER)
	_view.size = PANEL
	_view.position = -PANEL * 0.5
	_view.draw.connect(_draw_view)
	_view.gui_input.connect(_on_input)
	dim.add_child(_view)
	_showcase = HeroShowcase.new()
	_showcase.position = Vector2(830, 96)
	_showcase.size = Vector2(320, 400)
	_showcase.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(_showcase)
	Profile.refresh_daily()
	_select_hero(0)


func _select_hero(i: int) -> void:
	_hero_i = wrapi(i, 0, HEROES.size())
	var id: String = HEROES[_hero_i]
	_skin_i = Profile.SKIN_ORDER.find(Profile.skin_for(id))
	_showcase.show_hero(id, true)
	_showcase.preview_skin(Profile.SKIN_ORDER[_skin_i])
	_view.queue_redraw()


func _select_skin(i: int) -> void:
	var id: String = HEROES[_hero_i]
	_skin_i = clampi(i, 0, Profile.SKIN_ORDER.size() - 1)
	var skin: String = Profile.SKIN_ORDER[_skin_i]
	_showcase.preview_skin(skin)
	if Profile.skin_unlocked(id, skin):
		Profile.set_skin(id, skin)
		Sfx.play_2d(self, "ui_ok", -8.0)
	else:
		Sfx.play_2d(self, "ui_move", -8.0)
	_view.queue_redraw()


func close() -> void:
	Sfx.play_2d(self, "ui_back", -6.0)
	get_tree().paused = false
	closed.emit()
	queue_free()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("menu_back"):
		close()
		return
	for action in ["menu_up", "menu_down", "menu_left", "menu_right"]:
		if Input.is_action_just_pressed(action):
			_held = action
			_held_t = 0.35
			_nav(action)
		elif action == _held and Input.is_action_pressed(action):
			_held_t -= delta
			if _held_t <= 0.0:
				_held_t = 0.12
				_nav(action)
		elif action == _held:
			_held = ""
	_view.queue_redraw() # compte à rebours des défis


func _nav(action: String) -> void:
	match action:
		"menu_up":
			Sfx.play_2d(self, "ui_move", -10.0)
			_select_hero(_hero_i - 1)
		"menu_down":
			Sfx.play_2d(self, "ui_move", -10.0)
			_select_hero(_hero_i + 1)
		"menu_left":
			_select_skin(_skin_i - 1)
		"menu_right":
			_select_skin(_skin_i + 1)


func _on_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var p: Vector2 = event.position
	if _back_rect().has_point(p):
		close()
		return
	for i in HEROES.size():
		if _hero_rect(i).has_point(p):
			Sfx.play_2d(self, "ui_move", -10.0)
			_select_hero(i)
			return
	for i in Profile.SKIN_ORDER.size():
		if _skin_rect(i).has_point(p):
			_select_skin(i)
			return


# --- géométrie --------------------------------------------------------------------------------

func _hero_rect(i: int) -> Rect2:
	return Rect2(600, 96 + i * 58, 216, 52)


func _skin_rect(i: int) -> Rect2:
	return Rect2(830 + i * 81, 512, 76, 62)


func _back_rect() -> Rect2:
	return Rect2(30, 584, 200, 40)


# --- dessin -----------------------------------------------------------------------------------

func _draw_view() -> void:
	var v := _view
	var font := ThemeDB.fallback_font
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.06, 0.12)
	bg.set_corner_radius_all(16)
	bg.border_color = YELLOW
	bg.set_border_width_all(2)
	v.draw_style_box(bg, Rect2(Vector2.ZERO, PANEL))
	v.draw_string(font, Vector2(30, 52), "PROGRESSION", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, YELLOW)

	# Niveau du compte
	var info: Array = Profile.level_info(Profile.account_xp)
	_diamond(v, Vector2(78, 132), 40.0, YELLOW)
	v.draw_string(font, Vector2(38, 142), str(info[0]), HORIZONTAL_ALIGNMENT_CENTER, 80, 30, INK)
	v.draw_string(font, Vector2(134, 116), "NIVEAU %d" % info[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	_bar(v, Rect2(134, 128, 400, 14), float(info[1]) / maxf(info[2], 1), YELLOW)
	v.draw_string(font, Vector2(134, 164), "%d / %d XP avant le niveau %d" % [info[1], info[2], info[0] + 1],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.65))

	# Défis du jour
	var left := Profile.seconds_to_reset()
	v.draw_string(font, Vector2(30, 214), "DÉFIS DU JOUR", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, YELLOW)
	v.draw_string(font, Vector2(30, 214), "nouveaux défis dans %d h %02d min" % [left / 3600, (left % 3600) / 60],
		HORIZONTAL_ALIGNMENT_RIGHT, 504, 14, Color(1, 1, 1, 0.55))
	var list: Array = Profile.daily.get("list", [])
	for i in list.size():
		var c: Dictionary = list[i]
		var def: Array = Profile.challenge_def(c.id)
		if def.is_empty():
			continue
		var r := Rect2(30, 230 + i * 104, 504, 92)
		v.draw_rect(r, Color(1, 1, 1, 0.1) if c.done else Color(1, 1, 1, 0.05))
		v.draw_rect(Rect2(r.position, Vector2(6, r.size.y)), Color(0.4, 1.0, 0.55) if c.done else YELLOW)
		v.draw_string(font, r.position + Vector2(22, 32), def[1], HORIZONTAL_ALIGNMENT_LEFT, 380, 19, Color.WHITE)
		v.draw_string(font, r.position + Vector2(22, 32), ("✓ RÉUSSI" if c.done else "+%d XP" % Profile.CHALLENGE_XP),
			HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 40, 16, Color(0.4, 1.0, 0.55) if c.done else YELLOW)
		var goal := float(def[2])
		_bar(v, Rect2(r.position.x + 22, r.position.y + 50, 360, 12), float(c.progress) / goal,
			Color(0.4, 1.0, 0.55) if c.done else YELLOW)
		v.draw_string(font, r.position + Vector2(396, 63), "%s / %s" % [_num(c.progress), _num(goal)], HORIZONTAL_ALIGNMENT_LEFT,
			-1, 15, Color(1, 1, 1, 0.75))
		v.draw_string(font, r.position + Vector2(22, 84), _filter_text(def[4]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			Color(1, 1, 1, 0.45))

	# Héros : liste avec niveau de maîtrise
	v.draw_string(font, Vector2(600, 84), "MAÎTRISE DES HÉROS", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, YELLOW)
	for i in HEROES.size():
		var id: String = HEROES[i]
		var d: Resource = _datas[id]
		var r := _hero_rect(i)
		var sel := i == _hero_i
		v.draw_rect(r, Color(1, 1, 1, 0.12) if sel else Color(1, 1, 1, 0.04))
		v.draw_rect(Rect2(r.position, Vector2(5, r.size.y)), d.color if not sel else YELLOW)
		v.draw_string(font, r.position + Vector2(16, 24), d.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
			Color.WHITE if sel else Color(1, 1, 1, 0.8))
		var hi: Array = Profile.level_info(int(Profile.hero_xp.get(id, 0)), true)
		v.draw_string(font, r.position + Vector2(16, 24), "Niv. %d" % hi[0], HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 28, 15,
			YELLOW if sel else Color(1, 1, 1, 0.6))
		var k: float = 1.0 if hi[0] >= Profile.MAX_HERO_LEVEL else float(hi[1]) / maxf(hi[2], 1)
		_bar(v, Rect2(r.position.x + 16, r.position.y + 36, r.size.x - 30, 6), k, d.color)

	# Héros choisi : nom, rôle, maîtrise ; tenues sous la vitrine
	var cur: String = HEROES[_hero_i]
	var cd: Resource = _datas[cur]
	v.draw_string(font, Vector2(830, 84), "%s  ·  %s" % [cd.display_name.to_upper(), ROLE_NAMES[cd.role]],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, cd.color.lightened(0.3))
	for i in Profile.SKIN_ORDER.size():
		var skin: String = Profile.SKIN_ORDER[i]
		var sd: Dictionary = Profile.SKINS[skin]
		var r := _skin_rect(i)
		var unlocked := Profile.skin_unlocked(cur, skin)
		var equipped := Profile.skin_for(cur) == skin
		var shown := i == _skin_i
		v.draw_rect(r, Color(1, 1, 1, 0.14) if shown else Color(1, 1, 1, 0.05))
		if equipped:
			v.draw_rect(r, YELLOW, false, 2.0)
		var swatch: Color = sd.tint if skin != "classique" else cd.color
		v.draw_circle(r.position + Vector2(r.size.x * 0.5, 20), 11.0, swatch if unlocked else Color(0.3, 0.3, 0.35))
		if not unlocked: # cadenas
			var lc := r.position + Vector2(r.size.x * 0.5, 22)
			v.draw_arc(lc + Vector2(0, -3), 4.5, PI, TAU, 10, Color.WHITE, 2.0)
			v.draw_rect(Rect2(lc.x - 6, lc.y - 3, 12, 9), Color.WHITE)
		v.draw_string(font, r.position + Vector2(0, 46), sd.name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13,
			Color.WHITE if unlocked else Color(1, 1, 1, 0.45))
		v.draw_string(font, r.position + Vector2(0, 60), ("équipée" if equipped else ("" if unlocked else "Niv. %d" % sd.level)),
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, YELLOW if equipped else Color(1, 1, 1, 0.5))
	var shown_skin: String = Profile.SKIN_ORDER[_skin_i]
	if not Profile.skin_unlocked(cur, shown_skin):
		v.draw_string(font, Vector2(830, 600), "Essai : débloquée au niveau %d de maîtrise" % Profile.SKINS[shown_skin].level,
			HORIZONTAL_ALIGNMENT_LEFT, 320, 14, Color(1, 1, 1, 0.65))

	# Bas : retour et aide
	var br := _back_rect()
	v.draw_colored_polygon(PackedVector2Array([br.position + Vector2(8, 0), br.position + Vector2(br.size.x, 0),
		br.end - Vector2(8, 0), br.position + Vector2(0, br.size.y)]), Color(1, 1, 1, 0.1))
	v.draw_string(font, br.position + Vector2(0, 27), "RETOUR", HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 17, Color.WHITE)
	v.draw_string(font, Vector2(250, 610), Controls.hint("↑ ↓ : héros   ·   ← → : tenue   ·   B : retour",
		"Touche un héros ou une tenue pour l'essayer"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.5))


func _bar(v: Control, r: Rect2, k: float, color: Color) -> void:
	v.draw_rect(r, Color(1, 1, 1, 0.1))
	v.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), color)


func _diamond(v: Control, c: Vector2, r: float, color: Color) -> void:
	v.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), color)


static func _num(x: float) -> String:
	var n := int(x)
	if n >= 1000:
		return "%d %03d" % [n / 1000, n % 1000]
	return str(n)


static func _filter_text(f: String) -> String:
	match f:
		"":
			return "Avec n'importe quel héros"
		"TANK":
			return "Avec un tank"
		"DPS":
			return "Avec un héros de dégâts"
		"SUPPORT":
			return "Avec un soutien"
	return "Avec " + load("res://heroes/%s.tres" % f).display_name
