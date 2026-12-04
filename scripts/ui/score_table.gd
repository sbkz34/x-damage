extends RefCounted
## Dessin du tableau des scores (partagé par le tableau en partie et l'écran de fin).

const Teams := preload("res://scripts/core/teams.gd")
const YELLOW := Color(1.0, 0.8, 0.0)
const COLUMNS := [["HÉROS", 0.0], ["É", 0.37], ["M", 0.44], ["A", 0.51], ["DÉGÂTS", 0.62], ["SOINS", 0.76], ["OBJECTIF", 0.9]]


static func draw(c: CanvasItem, font: Font, rect: Rect2, stats: Node, viewer: Node) -> void:
	var row_h := minf(40.0, (rect.size.y - 60.0) / 10.0)
	var y := rect.position.y
	for team in [viewer.team, 1 - viewer.team]:
		var ally: bool = team == viewer.team
		var color := Teams.BLUE if ally else Teams.RED
		# En-tête d'équipe
		c.draw_rect(Rect2(rect.position.x, y, rect.size.x, 28), Color(color, 0.85))
		c.draw_string(font, Vector2(rect.position.x + 14, y + 20), "TON ÉQUIPE" if ally else "ÉQUIPE ADVERSE",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		for col in COLUMNS.slice(1):
			_cell(c, font, rect, col[1], y + 20, col[0], 14, Color(1, 1, 1, 0.9))
		y += 30
		for h in stats.team_lines(team):
			var l: Dictionary = stats.lines[h]
			var me: bool = h == viewer
			c.draw_rect(Rect2(rect.position.x, y, rect.size.x, row_h - 3),
				Color(YELLOW, 0.22) if me else Color(0.06, 0.05, 0.1, 0.75))
			if me:
				c.draw_rect(Rect2(rect.position.x, y, 5, row_h - 3), YELLOW)
			var base_y := y + row_h * 0.5 + 6
			var name: String = ("Toi · " + h.data.display_name) if me else h.display_name
			if not h.alive:
				name += "  ✝"
			c.draw_string(font, Vector2(rect.position.x + 16, base_y), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17,
				YELLOW if me else Color.WHITE)
			var values := [str(l.kills), str(l.deaths), str(l.assists), str(l.damage), str(l.healing),
				"%d:%02d" % [int(l.point_time) / 60, int(l.point_time) % 60]]
			for i in values.size():
				_cell(c, font, rect, COLUMNS[i + 1][1], base_y, values[i], 17, Color.WHITE)
			y += row_h
		y += 14


static func _cell(c: CanvasItem, font: Font, rect: Rect2, at: float, y: float, text: String, size: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	c.draw_string(font, Vector2(rect.position.x + rect.size.x * at + 30 - w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
