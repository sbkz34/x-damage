extends CanvasLayer
## HUD de test : réticule, indicateur de touche, recharge du dash, rappel des touches.
## L'échelle suit le réglage « Échelle du HUD ».

var hero: Node

var _root: Control
var _crosshair: Crosshair
var _dash_label: Label


class Crosshair extends Control:
	var hit_t := 0.0
	var kill := false

	func _process(delta: float) -> void:
		if hit_t > 0.0:
			hit_t = maxf(0.0, hit_t - delta)
			queue_redraw()

	func show_hit(killed: bool) -> void:
		hit_t = 0.12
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

	_dash_label = _make_label(26)
	_dash_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_dash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dash_label.position.y -= 70.0
	_root.add_child(_dash_label)

	var hints := _make_label(18)
	hints.text = "RT tirer · LB dash · A sauter · Start options · Select mesures"
	hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hints.position += Vector2(24, -40)
	hints.modulate.a = 0.8
	_root.add_child(hints)

	if hero:
		hero.fired.connect(func(hit: bool, killed: bool) -> void:
			if hit:
				_crosshair.show_hit(killed))
	Settings.changed.connect(_apply_scale)
	get_viewport().size_changed.connect(_apply_scale)
	_apply_scale()


func _process(_delta: float) -> void:
	if hero == null:
		return
	var cd: float = hero.dash_cooldown_left
	_dash_label.text = "DASH  LB  ·  prêt" if cd <= 0.0 else "DASH  LB  ·  %.1f s" % cd
	_dash_label.modulate = Color(0.55, 1.0, 0.7) if cd <= 0.0 else Color(1, 1, 1, 0.7)


func _apply_scale() -> void:
	_root.pivot_offset = _root.size * 0.5
	_root.scale = Vector2.ONE * Settings.hud_scale


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
