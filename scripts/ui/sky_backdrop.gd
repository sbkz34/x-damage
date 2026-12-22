extends Control
## Fond des menus : le ciel peint de la fête foraine, qui défile lentement, assombri pour que les
## textes restent lisibles.

const SKY := preload("res://assets/bake/fete_sky.webp")
const TINT := Color(0.78, 0.66, 0.86)

var _t := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	show_behind_parent = true


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var tex := SKY.get_size()
	var h := tex.y * 0.4
	draw_texture_rect_region(SKY, Rect2(Vector2.ZERO, size), Rect2(_t * 6.0, tex.y * 0.16, h * size.x / maxf(size.y, 1.0), h), TINT)
	# Voile sombre : plus dense à gauche (boutons) et en bas (légendes)
	var dark := Color(0.06, 0.04, 0.12)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
		PackedColorArray([Color(dark, 0.8), Color(dark, 0.1), Color(dark, 0.55), Color(dark, 0.85)]))
