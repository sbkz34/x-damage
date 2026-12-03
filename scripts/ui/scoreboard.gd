extends CanvasLayer
## Tableau des scores en cours de partie : maintenir Select (Tab au clavier), ou bouton tactile.

const ScoreTable := preload("res://scripts/ui/score_table.gd")

var stats: Node
var mode: Node
var viewer: Node
var touch_open := false ## ouvert par le bouton tactile (bascule)

var _view: Control


func _ready() -> void:
	layer = 20
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_view)
	add_child(_view)
	visible = false


func _process(_delta: float) -> void:
	var show: bool = (Input.is_action_pressed("scoreboard") or touch_open) and mode.phase != mode.Phase.MATCH_END
	if show != visible:
		visible = show
	if visible:
		_view.queue_redraw()


func _draw_view() -> void:
	var font := ThemeDB.fallback_font
	var s := _view.size
	var w := minf(960.0, s.x - 80.0)
	var rect := Rect2((s.x - w) * 0.5, 120, w, s.y - 200)
	_view.draw_rect(Rect2(rect.position - Vector2(16, 52), rect.size + Vector2(32, 66)), Color(0.04, 0.03, 0.08, 0.88))
	_view.draw_string(font, rect.position + Vector2(0, -16), "TABLEAU DES SCORES", HORIZONTAL_ALIGNMENT_LEFT, -1, 26,
		Color(1.0, 0.8, 0.0))
	var rounds := "Manches  %d – %d" % [mode.rounds[viewer.team], mode.rounds[1 - viewer.team]]
	var rw := font.get_string_size(rounds, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_view.draw_string(font, rect.position + Vector2(w - rw, -18), rounds, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	ScoreTable.draw(_view, font, rect, stats, viewer)
