extends Control
## Écran de choix du héros :
## - à gauche, la liste des héros (rôle en couleur) ;
## - au centre, le héros en 3D sur un podium (il lève les mains quand on le choisit) ;
## - à droite, sa fiche : rôle, PV, devise, arme (dégâts, cadence, chargeur, portée), aptitudes (touche,
##   recharge, description), ultime, passif.
## Manette : haut/bas (ou gauche/droite) pour choisir, A pour jouer, B pour revenir.
## Au doigt : toucher un héros de la liste le choisit, le bouton JOUER valide.

signal chosen(hero_id: String)
signal cancelled

const TeamUps := preload("res://scripts/core/team_ups.gd")
const Sfx := preload("res://scripts/core/sfx.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const Showcase := preload("res://scripts/ui/hero_showcase.gd")
const HEROES := ["brikk", "bosco", "zip", "gong", "mira", "doc_fizz", "bulle"]
const ROLE_NAMES := ["TANK", "DÉGÂTS", "SOUTIEN"]
const ROLE_COLORS := [Color(0.95, 0.55, 0.15), Color(1.0, 0.3, 0.4), Color(0.35, 0.95, 0.55)]
const YELLOW := Color(1.0, 0.8, 0.0)
const BG := Color(0.06, 0.05, 0.1)

## Pictogramme d'aptitude seul (sans nom ni touche), dessiné comme dans le HUD.
class GlyphTile extends HudScript.AbilityIcon:
	func _init(g: String, ult := false) -> void:
		super(g, "", "", ult)
		custom_minimum_size = Vector2(46, 46)
		available = true

	func _process(_delta: float) -> void:
		pass

	func _draw() -> void:
		var r := Rect2(Vector2(4, 4), size - Vector2(8, 8))
		HudScript.HUDShapes.parallelogram(self, r.grow(2), YELLOW if is_ult else Color(1, 1, 1, 0.5), 5.0)
		HudScript.HUDShapes.parallelogram(self, r, Color(0.08, 0.07, 0.13, 0.95), 5.0)
		_draw_glyph(size * 0.5, 13.0, Color.WHITE)

var in_game := false ## ouvert pendant une partie (changement de héros)
var _selected := 0
var _rows: Array[Button] = []
var _showcase: Control
var _combo_label: Label
var _details: VBoxContainer
var _play: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(BG, 0.97 if in_game else 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	if not in_game:
		var sky: Control = preload("res://scripts/ui/sky_backdrop.gd").new()
		sky.show_behind_parent = false
		add_child(sky)
	# Halo derrière le podium
	var glow := _Glow.new()
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	var title := Label.new()
	title.text = "CHANGER DE HÉROS" if in_game else "CHOISIS TON HÉROS"
	title.add_theme_font_size_override("font_size", 36)
	title.modulate = YELLOW
	title.position = Vector2(44, 22)
	add_child(title)

	# Liste des héros
	var list := VBoxContainer.new()
	list.position = Vector2(40, 92)
	list.add_theme_constant_override("separation", 8)
	add_child(list)
	for i in HEROES.size():
		var d: HeroData = load("res://heroes/%s.tres" % HEROES[i])
		var row := _row(d, i)
		list.add_child(row)
		_rows.append(row)

	# Héros en 3D
	_showcase = Showcase.new()
	_showcase.position = Vector2(290, 70)
	_showcase.size = Vector2(380, 560)
	add_child(_showcase)

	# Combos d'équipe du héros
	_combo_label = Label.new()
	_combo_label.add_theme_font_size_override("font_size", 14)
	_combo_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_label.position = Vector2(275, 560)
	_combo_label.size = Vector2(395, 90)
	_combo_label.modulate = Color(1.0, 0.86, 0.45)
	add_child(_combo_label)

	# Fiche
	var panel := PanelContainer.new()
	panel.position = Vector2(680, 76)
	panel.custom_minimum_size = Vector2(560, 0)
	panel.size = Vector2(560, 0)
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(1, 1, 1, 0.04)
	ps.set_corner_radius_all(12)
	ps.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", ps)
	add_child(panel)
	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 6)
	panel.add_child(_details)

	# Boutons
	_play = _button("JOUER", YELLOW, Color(0.07, 0.05, 0.12))
	_play.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_play.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_play.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_play.position += Vector2(-40, -24)
	_play.pressed.connect(func() -> void:
		Sfx.play_2d(self, "ui_ok", -4.0)
		chosen.emit(HEROES[_selected]))
	add_child(_play)
	var back := _button("RETOUR", Color(1, 1, 1, 0.12), Color.WHITE)
	back.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	back.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	back.grow_vertical = Control.GROW_DIRECTION_BEGIN
	back.position += Vector2(-250, -24)
	back.pressed.connect(func() -> void:
		Sfx.play_2d(self, "ui_back", -6.0)
		cancelled.emit())
	add_child(back)
	var hint := Label.new()
	hint.text = Controls.hint("Haut / Bas : choisir  ·  A : jouer  ·  B : retour", "Touche un héros pour voir sa fiche")
	hint.add_theme_font_size_override("font_size", 15)
	hint.modulate = Color(1, 1, 1, 0.55)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position += Vector2(44, -40)
	add_child(hint)

	var idx := HEROES.find(Game.player_hero)
	_selected = idx if idx >= 0 else 2
	_refresh(false)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var step := 0
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left") or event.is_action_pressed("menu_left"):
		step = -1
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right") or event.is_action_pressed("menu_right"):
		step = 1
	if step != 0:
		_selected = wrapi(_selected + step, 0, HEROES.size())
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


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible and _showcase:
		_showcase.call("show_hero", HEROES[_selected])


func _refresh(flourish := true) -> void:
	var mine := []
	for c in TeamUps.LIST:
		if c.star == HEROES[_selected] or c.anchor == HEROES[_selected]:
			var mate: HeroData = load("res://heroes/%s.tres" % (c.anchor if c.star == HEROES[_selected] else c.star))
			mine.append("avec %s : %s%s" % [mate.display_name, c.name, " (R3)" if c.star == HEROES[_selected] else ""])
	_combo_label.text = "COMBOS D'ÉQUIPE\n" + "\n".join(mine)
	for i in _rows.size():
		var on := i == _selected
		var st: StyleBoxFlat = _rows[i].get_theme_stylebox("normal")
		st.bg_color = Color(1, 1, 1, 0.16) if on else Color(1, 1, 1, 0.04)
		st.border_color = YELLOW if on else Color(0, 0, 0, 0)
		_rows[i].modulate = Color.WHITE if on else Color(1, 1, 1, 0.7)
	var d: HeroData = load("res://heroes/%s.tres" % HEROES[_selected])
	_showcase.call("show_hero", HEROES[_selected], flourish)
	_fill_details(d)


# ---------------------------------------------------------------- fiche du héros
func _fill_details(d: HeroData) -> void:
	for c in _details.get_children():
		c.queue_free()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	_details.add_child(head)
	var name_label := _text(d.display_name.to_upper(), 42, d.color.lightened(0.25))
	head.add_child(name_label)
	var role := _text("%s  ·  %d PV" % [ROLE_NAMES[d.role], d.max_hp], 18, ROLE_COLORS[d.role])
	role.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(role)
	_details.add_child(_text(d.description, 15, Color(1, 1, 1, 0.78), true))
	_details.add_child(_sep())
	# Arme
	var w := d.weapon
	var stats := []
	var dmg := "%d" % w.damage if w.pellets <= 1 else "%d × %d" % [w.pellets, w.damage]
	if w.heal > 0:
		stats.append("Soin %d · Dégâts %s" % [w.heal, dmg])
	else:
		stats.append("Dégâts %s" % dmg)
	stats.append("%.1f coups/s" % (1.0 / maxf(w.fire_interval, 0.01)))
	stats.append("Chargeur %d" % w.magazine if w.magazine > 0 else "Corps à corps")
	if w.kind != WeaponData.Kind.MELEE:
		stats.append("Longue portée" if w.max_range >= 60.0 else "Portée %d m" % roundi(w.max_range))
	if w.headshot_mult > 1.0:
		stats.append("Tête ×%s" % str(w.headshot_mult).trim_suffix(".0").replace(".", ","))
	_details.add_child(_line(_weapon_tile(), "ARME  ·  " + w.display_name.to_upper(), "  ·  ".join(stats), w.description))
	# Aptitudes
	for entry in [[d.ability_1, "LB"], [d.ability_2, "RB"], [d.ability_3, "R3"]]:
		var a: AbilityData = entry[0]
		if a == null:
			continue
		_details.add_child(_line(GlyphTile.new(a.icon), "%s  ·  %s" % [entry[1], a.display_name.to_upper()],
			"Recharge %d s" % roundi(a.cooldown), a.description))
	if d.guard:
		_details.add_child(_line(GlyphTile.new("guard"), "LT  ·  " + d.guard_name.to_upper(),
			"Maintenir, %d s au plus" % roundi(d.guard_duration),
			("Pare %d %% des dégâts reçus ; les dégâts parés deviennent du bouclier." % roundi(d.guard_block * 100.0))
			+ (" Après un coup paré : riposte, cadence +%d %% pendant %s s." % [roundi((d.guard_riposte_rate - 1.0) * 100.0),
				str(d.guard_riposte_time).trim_suffix(".0")] if d.guard_riposte_time > 0.0 else "")))
	elif d.scope_fov > 0.0:
		_details.add_child(_line(GlyphTile.new("scope"), "LT  ·  LUNETTE", "Maintenir",
			"Zoom et +%d %% de dégâts à l'arme, déplacement ralenti." % roundi((d.scope_damage_mult - 1.0) * 100.0)))
	var u := d.ultimate
	_details.add_child(_line(GlyphTile.new(u.icon, true), "Y  ·  ULTIME  ·  " + u.display_name.to_upper(),
		"Charge %d" % roundi(d.ult_cost), u.description, YELLOW))
	_details.add_child(_line(null, "PASSIF", "", d.passive))


func _weapon_tile() -> Control:
	return _BulletTile.new()


func _line(icon: Control, title: String, meta: String, desc: String, title_color := Color.WHITE) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	if icon:
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(icon)
	else:
		var pad := Control.new()
		pad.custom_minimum_size = Vector2(46, 0)
		h.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var top := HBoxContainer.new()
	top.add_child(_text(title, 16, title_color))
	v.add_child(top)
	if meta != "":
		# Méta courte à côté du titre, longue (statistiques de l'arme) sur sa propre ligne
		var m := _text(("   " + meta) if meta.length() < 28 else meta, 13, Color(1, 1, 1, 0.55))
		if meta.length() < 28:
			m.size_flags_vertical = Control.SIZE_SHRINK_END
			top.add_child(m)
		else:
			v.add_child(m)
	if desc != "":
		v.add_child(_text(desc, 13, Color(1, 1, 1, 0.82), true))
	return h


func _text(t: String, size: int, color: Color, wrap := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(470, 0)
	return l


func _sep() -> Control:
	var c := ColorRect.new()
	c.color = Color(1, 1, 1, 0.1)
	c.custom_minimum_size = Vector2(0, 2)
	return c


func _row(d: HeroData, index: int) -> Button:
	var b := Button.new()
	b.text = "  %s" % d.display_name.to_upper()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(230, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 24)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1, 1, 1, 0.04)
	st.set_border_width_all(2)
	st.border_width_left = 8
	st.border_color = Color(0, 0, 0, 0)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(8)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	var role := Label.new()
	role.text = ROLE_NAMES[d.role]
	role.add_theme_font_size_override("font_size", 12)
	role.add_theme_color_override("font_color", ROLE_COLORS[d.role])
	role.position = Vector2(14, 2)
	b.add_child(role)
	var swatch := ColorRect.new()
	swatch.color = d.color
	swatch.position = Vector2(0, 6)
	swatch.size = Vector2(6, 52)
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(swatch)
	b.pressed.connect(func() -> void:
		if _selected != index:
			_selected = index
			Sfx.play_2d(self, "ui_move", -10.0)
			_refresh())
	return b


func _button(text: String, bg_color: Color, font_color: Color) -> Button:
	var b := Button.new()
	b.text = "   %s   " % text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(190, 58)
	b.add_theme_font_size_override("font_size", 26)
	var st := StyleBoxFlat.new()
	st.bg_color = bg_color
	st.skew = Vector2(0.18, 0)
	st.set_content_margin_all(10)
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, st)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(s, font_color)
	return b


## Pictogramme de l'arme : trois traits de rafale.
class _BulletTile extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(46, 46)

	func _draw() -> void:
		var r := Rect2(Vector2(4, 4), size - Vector2(8, 8))
		HudScript.HUDShapes.parallelogram(self, r.grow(2), Color(1, 1, 1, 0.5), 5.0)
		HudScript.HUDShapes.parallelogram(self, r, Color(0.08, 0.07, 0.13, 0.95), 5.0)
		var c := size * 0.5
		for k in 3:
			var y := c.y - 8 + k * 8
			draw_line(Vector2(c.x - 9 + k * 2, y), Vector2(c.x + 9, y), Color.WHITE, 3.0, true)


## Halo et bandes en fond, derrière le podium.
class _Glow extends Control:
	func _draw() -> void:
		var c := Vector2(480, 380)
		for i in 10:
			draw_circle(c, 300.0 - i * 26.0, Color(1.0, 0.8, 0.2, 0.012 + i * 0.004))
		for i in 5:
			var x := 330.0 + i * 70.0
			draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 40, 0), Vector2(x - 120, size.y),
				Vector2(x - 160, size.y)]), Color(1, 1, 1, 0.018))
