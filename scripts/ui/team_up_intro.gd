extends Control
## Présentation des team-ups pendant le compte à rebours du départ : une carte par combo actif de l'équipe
## (les deux portraits se rejoignent, un éclair les relie, le nom claque), celle du joueur en premier et en grand.
## Suit les changements de héros en direct ; quand les portes s'ouvrent, les cartes s'envolent.

const Sfx := preload("res://scripts/core/sfx.gd")
const TeamUps := preload("res://scripts/core/team_ups.gd")
const GOLD := Color(1.0, 0.82, 0.2)
const CYAN := Color(0.5, 0.95, 1.0)
const FIRST := 0.9 ## s avant la première carte
const EACH := 0.35 ## s entre deux cartes
const MEET := 0.38 ## s avant que les portraits se touchent
const OUT := 0.35

var mode: Node
var player: Node
var team_ups: Node
var announcer: Node
var touch: Node ## commandes tactiles : les cartes se placent entre les boutons
var placed: Array[Rect2] = [] ## cartes dessinées (tests)

var _born := {} ## id -> instant d'apparition
var _t := 0.0
var _hit := {} ## id -> son déjà joué
var _said := false
var _leave := -1.0 ## temps écoulé depuis la fin du compte à rebours
var _cards: Array = []
var _faces := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for h in ["zip", "gong", "mira", "bosco", "doc_fizz", "bulle", "brikk"]:
		_faces[h] = load("res://assets/portraits/%s.png" % h)


## Vrai tant que la présentation occupe l'écran (les petites cartes de droite attendent).
func showing() -> bool:
	return mode.phase == mode.Phase.SETUP


func _process(delta: float) -> void:
	if mode.phase == mode.Phase.SETUP:
		if _leave >= 0.0: # nouvelle manche : on recommence
			_leave = -1.0
			_t = 0.0
			_born.clear()
			_hit.clear()
			_said = false
		_t += delta
		_cards = team_ups.active_for(player.team)
		_cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return is_mine(a) and not is_mine(b))
		var ids := _cards.map(func(c: Dictionary) -> String: return c.id)
		for id in _born.keys():
			if id not in ids:
				_born.erase(id)
				_hit.erase(id)
		for i in _cards.size():
			var id: String = _cards[i].id
			if not _born.has(id):
				_born[id] = maxf(_t, FIRST + EACH * i)
			elif not _hit.has(id) and _t >= _born[id] + MEET:
				_hit[id] = true
				Sfx.play_2d(self, "headshot" if is_mine(_cards[i]) else "ui_ok", -9.0)
				if not _said and mode.round_number == 1:
					_said = true
					if announcer:
						announcer.say("ann_teamup")
	elif _leave < 0.0:
		_leave = 0.0
	elif _leave < OUT:
		_leave += delta
	visible = not _cards.is_empty() and _leave < OUT
	if visible:
		queue_redraw()


func is_mine(combo: Dictionary) -> bool:
	var id: String = TeamUps.id_of(player.data)
	return combo.star == id or combo.anchor == id


func _draw() -> void:
	placed.clear()
	var gone := clampf(_leave / OUT, 0.0, 1.0)
	var y := size.y * 0.5 + (4.0 if mode.kind == "point" else 22.0)
	var mine := _cards.filter(is_mine)
	var others := _cards.filter(func(c: Dictionary) -> bool: return not is_mine(c))
	# Celles du joueur en grand ; si l'écran est trop étroit pour deux, la seconde passe en petit
	if mine.size() > 1 and _fit(mine.size() * 488.0 - 18.0, y, 126.0) < 0.75:
		others.push_front(mine.pop_back())
	if not mine.is_empty():
		y += _row(mine, y, Vector2(470.0, 126.0), 18.0, true, gone) + 12.0
	# Celles des coéquipiers en petit, dessous
	if not others.is_empty():
		_row(others, y, Vector2(270.0, 58.0), 14.0, false, gone)


## Rangée de cartes centrée, réduite si besoin pour tenir entre les boutons tactiles. Renvoie sa hauteur.
func _row(cards: Array, y: float, card: Vector2, gap: float, big: bool, gone: float) -> float:
	var total := cards.size() * (card.x + gap) - gap
	var k := _fit(total, y, card.y)
	var free := _free(y, card.y)
	var x := clampf(size.x * 0.5 - total * k * 0.5, free.x, maxf(free.x, free.y - total * k))
	for c in cards:
		placed.append(Rect2(Vector2(x, y), card * k))
		draw_set_transform(Vector2(x, y), 0.0, Vector2.ONE * k)
		_card(c, Rect2(Vector2.ZERO, card), big, gone)
		x += (card.x + gap) * k
	draw_set_transform(Vector2.ZERO)
	return card.y * k


func _fit(total: float, y: float, h: float) -> float:
	var free := _free(y, h)
	return clampf((free.y - free.x) / total, 0.5, 1.0)


## Bande libre à cette hauteur : (gauche, droite), entre les commandes tactiles s'il y en a.
func _free(y: float, h: float) -> Vector2:
	var free := Vector2(24.0, size.x - 24.0)
	if touch and touch.visible:
		for r in touch.occupied():
			if r.end.y + 6.0 < y or r.position.y - 6.0 > y + h:
				continue
			if r.get_center().x < size.x * 0.42:
				free.x = maxf(free.x, r.end.x + 14.0)
			else:
				free.y = minf(free.y, r.position.x - 14.0)
	return free


func _card(combo: Dictionary, r: Rect2, big: bool, gone: float) -> void:
	var age: float = _t - _born.get(combo.id, 999.0)
	if age <= 0.0:
		return
	var star: HeroData = load("res://heroes/%s.tres" % combo.star)
	var anchor: HeroData = load("res://heroes/%s.tres" % combo.anchor)
	var font := ThemeDB.fallback_font
	var join := pow(clampf(age / MEET, 0.0, 1.0), 2.2) # les portraits accélèrent l'un vers l'autre
	var after := age - MEET
	var a := minf(1.0, age / 0.15) * (1.0 - gone)
	r.position.y += 26.0 * gone * gone
	# Choc : la carte tressaute
	if after > 0.0 and after < 0.25:
		r.position.y += sin(after * 60.0) * 5.0 * (1.0 - after / 0.25)
	var side := r.size.y # portrait carré
	var open := clampf(after / 0.2, 0.0, 1.0)
	open = 1.0 - pow(1.0 - open, 3.0)
	var skew := 14.0 if big else 8.0
	# Fond : il s'ouvre depuis les portraits quand ils se touchent
	var pair := side * 2.0 - skew * 2.0
	var left := r.position.x + (r.size.x - pair) * 0.5 * (1.0 - open)
	if after > 0.0:
		_para(Rect2(left, r.position.y, lerpf(pair, r.size.x, open), side), Color(0.05, 0.03, 0.1, 0.84 * a), skew)
	_face(combo.star, star.color, Rect2(left - 170.0 * (1.0 - join), r.position.y, side, side), skew, a)
	_face(combo.anchor, anchor.color, Rect2(left + side - skew * 1.4 + 170.0 * (1.0 - join), r.position.y, side, side), skew, a)
	if after <= 0.0:
		return
	# Éclair entre les deux héros, et flash du choc
	var mid := Vector2(left + side - skew * 0.2, r.position.y + side * 0.5)
	_bolt(mid, side * 0.5, a)
	var flash := clampf(1.0 - after / 0.3, 0.0, 1.0)
	if flash > 0.0:
		draw_circle(mid, side * (0.3 + 0.9 * (1.0 - flash)), Color(1, 1, 1, 0.5 * flash * a))
		for k in 8:
			var d := Vector2.from_angle(k * TAU / 8.0 + 0.3)
			draw_line(mid + d * side * (0.4 + 0.7 * (1.0 - flash)), mid + d * side * (0.65 + 0.9 * (1.0 - flash)), Color(GOLD, flash * a), 4.0 if big else 2.0, true)
	if big:
		# Liseré doré qui respire
		var glow := 0.65 + 0.35 * sin(_t * 4.0)
		_para(Rect2(left + 3.0, r.position.y + side, r.size.x * open, 4.0), Color(GOLD, glow * a), 1.0)
	# Texte
	var ta := clampf((after - 0.1) / 0.2, 0.0, 1.0) * a
	if ta <= 0.0:
		return
	var tx := r.position.x + pair + (18.0 if big else 12.0)
	var tw := r.end.x - tx - 18.0
	if not big:
		_text(font, Vector2(tx, r.position.y + 23), "TEAM-UP", tw, 11, Color(1, 1, 1, 0.7 * ta))
		_text(font, Vector2(tx, r.position.y + 43), combo.name.to_upper(), tw, 14, Color(GOLD, ta))
		return
	_text(font, Vector2(tx, r.position.y + 22), "TEAM-UP  ·  %s + %s" % [star.display_name, anchor.display_name], tw, 12, Color(1, 1, 1, 0.75 * ta))
	_text(font, Vector2(tx, r.position.y + 46), combo.name.to_upper(), tw, 21, Color(GOLD, ta))
	if player.combo.get("id", "") == combo.id:
		_text(font, Vector2(tx, r.position.y + 64), Controls.hint("Ton bouton : R3", "Ta 3e icône d'aptitude"), tw, 13, Color(CYAN, ta))
	else:
		_text(font, Vector2(tx, r.position.y + 64), "Ton ultime se charge plus vite", tw, 13, Color(CYAN, ta))
	draw_multiline_string(font, Vector2(tx, r.position.y + 81), combo.desc, HORIZONTAL_ALIGNMENT_LEFT, tw, 12, 3, Color(1, 1, 1, 0.9 * ta))


## Texte sur une ligne, réduit si besoin pour ne jamais être coupé.
func _text(font: Font, p: Vector2, text: String, w: float, fs: int, color: Color) -> void:
	while fs > 9 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


## Portrait dans un parallélogramme à la couleur du héros.
func _face(id: String, color: Color, r: Rect2, skew: float, a: float) -> void:
	var pts := PackedVector2Array([Vector2(r.position.x + skew, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x - skew, r.end.y), Vector2(r.position.x, r.end.y)])
	draw_polygon(pts, PackedColorArray([Color(color.darkened(0.15), a), Color(color.darkened(0.15), a), Color(color.darkened(0.65), a), Color(color.darkened(0.65), a)]))
	var uv := PackedVector2Array()
	for p in pts:
		uv.append((p - r.position) / r.size)
	draw_polygon(pts, PackedColorArray([Color(1, 1, 1, a)]), uv, _faces[id])


func _bolt(mid: Vector2, h: float, a: float) -> void:
	var step := int(_t * 14.0) # l'éclair change de forme 14 fois par seconde
	for k in 2:
		var pts := PackedVector2Array()
		for i in 7:
			var f := i / 6.0
			var wob := sin((step + k * 5) * 12.9898 + i * 78.233) * h * 0.16 * sin(PI * f)
			pts.append(mid + Vector2(h * 0.12 * (1.0 - 2.0 * f) + wob, lerpf(-h, h, f)))
		draw_polyline(pts, Color(GOLD if k == 0 else Color.WHITE, (0.9 if k == 0 else 1.0) * a), 5.0 if k == 0 else 2.0, true)


func _para(r: Rect2, color: Color, skew: float) -> void:
	if r.size.x > skew and r.size.y > 0.0:
		draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + skew, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x - skew, r.end.y), Vector2(r.position.x, r.end.y)]), color)
