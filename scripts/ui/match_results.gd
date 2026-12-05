extends CanvasLayer
## Écran de fin de partie : victoire ou défaite, score des manches, meilleur joueur, tes statistiques,
## tableau complet. Boutons « Rejouer » et « Menu principal » (manette, doigt ou souris).

const ScoreTable := preload("res://scripts/ui/score_table.gd")
const Teams := preload("res://scripts/core/teams.gd")
const Sfx := preload("res://scripts/core/sfx.gd")
const YELLOW := Color(1.0, 0.8, 0.0)

var stats: Node
var mode: Node
var viewer: Node

var _view: Control
var _t := 0.0


func _ready() -> void:
	layer = 100 # au-dessus de tout le reste de l'interface
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	for c in get_parent().get_children():
		if c is CanvasLayer and c != self:
			c.visible = false
	Controls.touch_fire = false
	Controls.touch_move = Vector2.ZERO
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.03, 0.08, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_view)
	add_child(_view)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 24)
	buttons.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	buttons.grow_horizontal = Control.GROW_DIRECTION_BOTH
	buttons.grow_vertical = Control.GROW_DIRECTION_BEGIN
	buttons.position += Vector2(0, -26)
	add_child(buttons)
	var again := _button("REJOUER", func() -> void: Game.start("match"))
	buttons.add_child(again)
	buttons.add_child(_button("MENU PRINCIPAL", Game.back_to_menu))
	again.grab_focus.call_deferred()


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = "   " + text + "   "
	b.custom_minimum_size = Vector2(260, 58)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(func() -> void:
		Sfx.play_2d(self, "ui_ok", -4.0)
		action.call())
	return b


func _process(delta: float) -> void:
	_t += delta
	_view.queue_redraw()


func _draw_view() -> void:
	var font := ThemeDB.fallback_font
	var s := _view.size
	var won: bool = mode.winner == viewer.team
	# Bandeau victoire / défaite
	var title := "VICTOIRE" if won else "DÉFAITE"
	var pop := 1.0 + 0.15 * maxf(0.0, 1.0 - _t * 3.0)
	var size := int(62 * pop)
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_view.draw_string(font, Vector2(48, 82), title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, YELLOW if won else Teams.RED)
	var score: String = mode.score_text(viewer.team)
	_view.draw_string(font, Vector2(48 + tw + 24, 78), score, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color.WHITE)

	# Colonne de gauche : meilleur joueur, puis tes statistiques
	var best: Node = stats.best()
	var x := 48.0
	var y := 120.0
	_panel(Rect2(x, y, 380, 116), Color(YELLOW, 0.16))
	_view.draw_rect(Rect2(x, y, 6, 116), YELLOW)
	_view.draw_string(font, Vector2(x + 22, y + 30), "MEILLEUR JOUEUR", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, YELLOW)
	var best_name: String = ("Toi · " + best.data.display_name) if best == viewer else best.display_name
	_view.draw_string(font, Vector2(x + 22, y + 66), best_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 28,
		Teams.color_for(best.team, viewer.team).lightened(0.3))
	var bl: Dictionary = stats.lines[best]
	_view.draw_string(font, Vector2(x + 22, y + 98), "%d éliminations · %d dégâts · %d soins" % [bl.kills, bl.damage, bl.healing],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.85))

	y += 136
	_view.draw_string(font, Vector2(x, y + 18), "TES STATISTIQUES", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.7))
	var l: Dictionary = stats.lines[viewer]
	var tiles := [["Éliminations", str(l.kills)], ["Morts", str(l.deaths)], ["Assistances", str(l.assists)],
		["Dégâts", str(l.damage)], ["Soins", str(l.healing)], ["Sur l'objectif", "%d:%02d" % [int(l.point_time) / 60, int(l.point_time) % 60]]]
	for i in tiles.size():
		var tx := x + (i % 2) * 192.0
		var ty := y + 30 + (i / 2) * 74.0
		_panel(Rect2(tx, ty, 184, 66), Color(0.12, 0.1, 0.2, 0.9))
		_view.draw_string(font, Vector2(tx + 14, ty + 24), tiles[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.7))
		_view.draw_string(font, Vector2(tx + 14, ty + 56), tiles[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)

	_draw_progress(font, Rect2(x, 512, 376, 96))

	# Colonne de droite : tableau complet
	var table_x := x + 420.0
	ScoreTable.draw(_view, font, Rect2(table_x, 120, s.x - table_x - 40, s.y - 220), stats, viewer)


## Progression gagnée pendant la partie : XP (qui défile), niveau du compte (montée de niveau mise
## en avant), défis réussis et tenues débloquées.
func _draw_progress(font: Font, r: Rect2) -> void:
	var sum: Dictionary = Profile.last_summary
	if sum.is_empty():
		return
	_panel(r, Color(0.12, 0.1, 0.2, 0.9))
	_view.draw_rect(Rect2(r.position, Vector2(6, r.size.y)), YELLOW)
	var k := clampf((_t - 0.6) / 1.4, 0.0, 1.0) # l'XP défile pendant 1,4 s
	var shown := roundi(sum.gained * k)
	_view.draw_string(font, r.position + Vector2(20, 34), "+%d XP" % shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, YELLOW)
	var before: int = Profile.account_xp - int(sum.gained)
	var info: Array = Profile.level_info(before + shown)
	var up: bool = info[0] > int(sum.level_before)
	_view.draw_string(font, r.position + Vector2(20, 34), ("NIVEAU %d  ▲" if up else "NIVEAU %d") % info[0],
		HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 40, 18, Color(0.4, 1.0, 0.55) if up else Color.WHITE)
	var bar := Rect2(r.position.x + 20, r.position.y + 46, r.size.x - 40, 10)
	_view.draw_rect(bar, Color(1, 1, 1, 0.1))
	_view.draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(info[1]) / maxf(info[2], 1), bar.size.y)), YELLOW)
	# Une ligne : tenue débloquée, sinon défis réussis, sinon détail de l'XP
	var line := ""
	var col := Color(1, 1, 1, 0.75)
	if not sum.unlocked.is_empty():
		var u: Array = sum.unlocked[0]
		var d: Resource = load("res://heroes/%s.tres" % u[0])
		line = "Tenue débloquée : %s %s !" % [d.display_name, Profile.SKINS[u[1]].name]
		col = Color(0.4, 1.0, 0.55)
	elif not sum.completed.is_empty():
		line = "Défi réussi : " + ", ".join(sum.completed)
		col = Color(0.4, 1.0, 0.55)
	else:
		var parts := []
		for p in sum.parts.slice(0, 4):
			parts.append("%s %d" % [p[0], p[1]])
		line = "  ·  ".join(parts)
	_view.draw_string(font, r.position + Vector2(20, 82), line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 14, col)


func _panel(r: Rect2, color: Color) -> void:
	_view.draw_rect(r, color)
