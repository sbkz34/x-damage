extends CanvasLayer
## HUD de combat : réticule et indicateur de touche, points de vie, munitions, aptitudes, ultime.
## L'échelle suit le réglage « Échelle du HUD ».

var hero: Node

var _root: Control
var _crosshair: Crosshair
var _hp_label: Label
var _hp_bar: ProgressBar
var _ammo_label: Label
var _reload_label: Label
var _slots := {} ## slot -> {panel, key, name, value, style}


class Crosshair extends Control:
	var hit_t := 0.0
	var kill := false

	func _process(delta: float) -> void:
		if hit_t > 0.0:
			hit_t = maxf(0.0, hit_t - delta)
			queue_redraw()

	func show_hit(killed: bool) -> void:
		hit_t = 0.14 if killed else 0.1
		kill = killed
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var outline := Color(0, 0, 0, 0.6)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * 6.0, c + d * 15.0, outline, 4.0)
			draw_line(c + d * 6.0, c + d * 15.0, Color.WHITE, 2.0)
		draw_circle(c, 2.0, Color.WHITE)
		if hit_t > 0.0:
			var col := Color(1.0, 0.25, 0.3) if kill else Color.WHITE
			for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
				draw_line(c + d * 9.0, c + d * 18.0, col, 3.0)


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_crosshair = Crosshair.new()
	_crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_crosshair)

	_build_health()
	_build_ammo()
	_build_abilities()

	if hero:
		hero.hit_confirmed.connect(_crosshair.show_hit)
	Settings.changed.connect(_apply_scale)
	get_viewport().size_changed.connect(_apply_scale)
	_apply_scale()


func _process(_delta: float) -> void:
	if hero == null:
		return
	_hp_label.text = "%s   %d" % [hero.data.display_name.to_upper(), hero.hp]
	_hp_bar.value = float(hero.hp) / hero.data.max_hp * 100.0

	var w = hero.weapon
	_ammo_label.text = "%d / %d" % [w.ammo, w.data.magazine]
	_ammo_label.modulate = Color(1.0, 0.45, 0.45) if w.ammo <= w.data.magazine / 5 else Color.WHITE
	_reload_label.visible = w.is_reloading()
	if w.is_reloading():
		_reload_label.text = "RECHARGEMENT  %.1f s" % w.reload_left

	for slot in _slots:
		var ui: Dictionary = _slots[slot]
		var ability = hero.abilities.get(slot)
		if ability == null:
			ui.panel.visible = false
			continue
		var slot_ready := false
		if slot == &"ultimate":
			var ratio: float = hero.ult_ratio()
			slot_ready = ratio >= 1.0
			ui.value.text = "PRÊT" if slot_ready else "%d %%" % floori(ratio * 100.0)
			if ability.is_active():
				ui.value.text = "EN COURS"
		else:
			slot_ready = ability.cooldown_left <= 0.0
			ui.value.text = "PRÊT" if slot_ready else "%.1f" % ability.cooldown_left
		var style: StyleBoxFlat = ui.style
		style.border_color = Color(1.0, 0.8, 0.0) if slot_ready else Color(1, 1, 1, 0.25)
		style.bg_color = Color(1.0, 0.8, 0.0, 0.22) if slot_ready else Color(0, 0, 0, 0.45)
		ui.value.modulate = Color(1.0, 0.9, 0.4) if slot_ready else Color(1, 1, 1, 0.8)


func _apply_scale() -> void:
	_root.pivot_offset = _root.size * 0.5
	_root.scale = Vector2.ONE * Settings.hud_scale


func _build_health() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.position += Vector2(32, -36)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)
	_hp_label = _make_label(24)
	box.add_child(_hp_label)
	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(260, 14)
	_hp_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.95, 0.95)
	fill.set_corner_radius_all(4)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	bg.set_corner_radius_all(4)
	_hp_bar.add_theme_stylebox_override("fill", fill)
	_hp_bar.add_theme_stylebox_override("background", bg)
	box.add_child(_hp_bar)


func _build_ammo() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.position += Vector2(-36, -36)
	box.alignment = BoxContainer.ALIGNMENT_END
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)
	_reload_label = _make_label(18)
	_reload_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_reload_label)
	_ammo_label = _make_label(40)
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_ammo_label)
	var hint := _make_label(15)
	hint.text = "X recharger"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.modulate.a = 0.7
	box.add_child(hint)


func _build_abilities() -> void:
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.position.y -= 28.0
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(row)
	var keys := {&"ability_1": "LB", &"ability_2": "RB", &"ultimate": "Y"}
	for slot in [&"ability_1", &"ability_2", &"ultimate"]:
		var ability_data: AbilityData = null
		if hero:
			ability_data = hero.data.get(String(slot))
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(150, 0) if slot != &"ultimate" else Vector2(170, 0)
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(10)
		style.set_border_width_all(2)
		style.set_content_margin_all(8)
		panel.add_theme_stylebox_override("panel", style)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(panel)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		panel.add_child(v)
		var key := _make_label(15)
		key.text = keys[slot] + ("  ULTIME" if slot == &"ultimate" else "")
		key.modulate.a = 0.75
		v.add_child(key)
		var name_label := _make_label(18)
		name_label.text = ability_data.display_name if ability_data else "—"
		v.add_child(name_label)
		var value := _make_label(22)
		v.add_child(value)
		_slots[slot] = {panel = panel, key = key, name = name_label, value = value, style = style}


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
