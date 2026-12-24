extends CanvasLayer
## HUD de combat, inspiré de Marvel Rivals :
## - barre de vie segmentée en bas au centre ;
## - aptitudes en bas à droite, avec l'icône de la touche manette sous chaque aptitude ;
## - ultime en cercle avec jauge, munitions au-dessus des aptitudes.
## Tout est dessiné par code (aucune texture). L'échelle suit le réglage « Échelle du HUD ».

const YELLOW := Color(1.0, 0.8, 0.0)
const PINK := Color(1.0, 0.24, 0.43)
const FloatText := preload("res://scripts/world/float_text.gd")
const Sfx := preload("res://scripts/core/sfx.gd")
const LowHealthFx := preload("res://scripts/ui/low_health_fx.gd")
const Teams := preload("res://scripts/core/teams.gd")
const SKEW := 10.0 ## inclinaison des formes (style « parallélogramme »)

var hero: Node

var _root: Control
var _crosshair: Crosshair
var _low_health: Control
var _health: HealthBar
var _ammo: AmmoCounter
var _icons := {} ## slot -> AbilityIcon
var _heal_numbers := {} ## allié -> soin cumulé à afficher (regroupé pour ne pas créer un texte par tir)
var _damage_numbers := {} ## cible -> dégâts cumulés à afficher
var _head_numbers := {} ## cibles touchées à la tête depuis le dernier affichage
var _head_kills := {} ## cibles éliminées d'un tir à la tête
var _parried_targets := {} ## cibles qui ont paré (affiche « PARÉ » au lieu des dégâts)
var _heal_t := 0.0
var _badges: Badges
var _streak: Streak
var _ult_was_ready := false
var _sounds := {} ## nom -> AudioStreamPlayer
var _sound_last := {} ## nom -> instant (ms) du dernier déclenchement, pour ne pas saturer


# ---------------------------------------------------------------- Formes partagées
class HUDShapes:
	static func parallelogram(ci: CanvasItem, r: Rect2, color: Color, skew: float) -> void:
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			return
		var pts := PackedVector2Array([
			Vector2(r.position.x + skew, r.position.y), Vector2(r.end.x, r.position.y),
			Vector2(r.end.x - skew, r.end.y), Vector2(r.position.x, r.end.y)])
		ci.draw_colored_polygon(pts, color)

	## Icône de touche manette (disposition Xbox, comme la GameSir X5 Lite) :
	## LB/RB en pastille claire, A/B/X/Y en rond de couleur.
	static func button_badge(ci: CanvasItem, font: Font, center: Vector2, label: String) -> void:
		var colors := {"A": Color(0.33, 0.75, 0.3), "B": Color(0.86, 0.25, 0.25),
			"X": Color(0.25, 0.5, 0.9), "Y": Color(0.96, 0.77, 0.1)}
		if colors.has(label):
			ci.draw_circle(center, 14.0, Color(0.05, 0.05, 0.08))
			ci.draw_circle(center, 12.0, colors[label])
			var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			ci.draw_string(font, center + Vector2(-tw * 0.5, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.08, 0.08, 0.1))
		else:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.92, 0.92, 0.95)
			sb.border_color = Color(0.05, 0.05, 0.08)
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(12)
			ci.draw_style_box(sb, Rect2(center - Vector2(22, 12), Vector2(44, 24)))
			var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			ci.draw_string(font, center + Vector2(-tw * 0.5, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.08, 0.08, 0.1))

	static func text(ci: CanvasItem, font: Font, pos: Vector2, s: String, font_size: int, color: Color) -> void:
		ci.draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0, 0, 0, 0.7))
		ci.draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

	static func width(font: Font, s: String, font_size: int) -> float:
		return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


# ---------------------------------------------------------------- Réticule
class Crosshair extends Control:
	var hit_t := 0.0
	var kill := false
	var head_t := 0.0 ## tir à la tête : marqueur plus grand, orange (rouge si élimination)
	var heal_t := 0.0
	var zoom := 0.0 ## lunette (0 → 1)

	func set_zoom(z: float) -> void:
		if absf(z - zoom) > 0.01 or (z == 0.0) != (zoom == 0.0):
			zoom = z
			queue_redraw()

	func _process(delta: float) -> void:
		if hit_t > 0.0 or heal_t > 0.0 or head_t > 0.0:
			hit_t = maxf(0.0, hit_t - delta)
			heal_t = maxf(0.0, heal_t - delta)
			head_t = maxf(0.0, head_t - delta)
			queue_redraw()

	func show_heal() -> void:
		heal_t = 0.15
		queue_redraw()

	func show_headshot(killed: bool) -> void:
		head_t = 0.22
		kill = killed
		queue_redraw()

	func show_hit(killed: bool) -> void:
		hit_t = 0.14 if killed else 0.1
		kill = killed
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		if zoom > 0.0:
			# Lunette : cercle net, extérieur assombri, fils fins
			var r := size.y * 0.46
			var band := maxf(size.x, size.y)
			draw_arc(c, r + band * 0.5, 0, TAU, 72, Color(0.02, 0.02, 0.05, 0.82 * zoom), band)
			draw_arc(c, r, 0, TAU, 72, Color(0, 0, 0, zoom), 5.0, true)
			var fine := Color(0, 0, 0, 0.75 * zoom)
			draw_line(c + Vector2(-r, 0), c + Vector2(-10, 0), fine, 2.0)
			draw_line(c + Vector2(10, 0), c + Vector2(r, 0), fine, 2.0)
			draw_line(c + Vector2(0, 10), c + Vector2(0, r), fine, 2.0)
			draw_line(c + Vector2(0, -r), c + Vector2(0, -10), fine, 2.0)
		var outline := Color(0, 0, 0, 0.6)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * 6.0, c + d * 15.0, outline, 4.0)
			draw_line(c + d * 6.0, c + d * 15.0, Color.WHITE, 2.0)
		draw_circle(c, 2.0, Color.WHITE)
		if head_t > 0.0:
			# Tir à la tête : grandes branches orange (rouges si élimination) qui s'écartent, petit cercle
			var k := head_t / 0.22
			var col := Color(1.0, 0.2, 0.25) if kill else Color(1.0, 0.55, 0.1)
			var spread := 12.0 + 6.0 * (1.0 - k)
			for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
				var dn: Vector2 = d.normalized()
				draw_line(c + dn * spread, c + dn * (spread + 16.0), Color(0, 0, 0, 0.6), 7.0)
				draw_line(c + dn * spread, c + dn * (spread + 16.0), col, 4.5)
			draw_arc(c, 7.0, 0, TAU, 20, col, 2.5, true)
		elif hit_t > 0.0:
			var col := Color(1.0, 0.25, 0.3) if kill else Color.WHITE
			for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
				draw_line(c + d * 9.0, c + d * 18.0, col, 3.0)
		if heal_t > 0.0:
			# Soin confirmé : croix verte
			var green := Color(0.35, 0.95, 0.55)
			draw_line(c + Vector2(-14, 0), c + Vector2(14, 0), Color(0, 0, 0, 0.6), 8.0)
			draw_line(c + Vector2(0, -14), c + Vector2(0, 14), Color(0, 0, 0, 0.6), 8.0)
			draw_line(c + Vector2(-13, 0), c + Vector2(13, 0), green, 5.0)
			draw_line(c + Vector2(0, -13), c + Vector2(0, 13), green, 5.0)


# ---------------------------------------------------------------- Barre de vie (bas, centre)
class HealthBar extends Control:
	const SEGMENT_HP := 25
	var hp := -1
	var max_hp := 0
	var hero_name := ""
	var shield := 0
	var heal_total := 0 ## soins reçus récemment, affichés en « +N »
	var heal_t := 0.0

	func show_healed(amount: int) -> void:
		heal_total = (heal_total if heal_t > 0.0 else 0) + amount
		heal_t = 1.0
		queue_redraw()

	func _process(delta: float) -> void:
		if heal_t > 0.0:
			heal_t = maxf(0.0, heal_t - delta)
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(460, 74)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_values(value: int, maximum: int, display_name: String, shield_value := 0) -> void:
		if value != hp or maximum != max_hp or display_name != hero_name or shield_value != shield:
			hp = value
			max_hp = maximum
			hero_name = display_name
			shield = shield_value
			queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var w := size.x
		var low := hp <= max_hp * 0.3
		HUDShapes.text(self, font, Vector2(SKEW + 4, 28), hero_name.to_upper(), 20, Color(1, 1, 1, 0.85))
		var max_text := " / %d" % max_hp
		var max_w := HUDShapes.width(font, max_text, 18)
		var hp_text := "%d" % hp
		var hp_w := HUDShapes.width(font, hp_text, 32)
		HUDShapes.text(self, font, Vector2(w - SKEW - max_w, 30), max_text, 18, Color(1, 1, 1, 0.6))
		HUDShapes.text(self, font, Vector2(w - SKEW - max_w - hp_w, 30), hp_text, 32,
			Color(1.0, 0.35, 0.35) if low else Color.WHITE)
		if shield > 0:
			var sh_text := "+%d" % shield
			HUDShapes.text(self, font, Vector2(w - SKEW - max_w - hp_w - HUDShapes.width(font, sh_text, 22) - 8, 30),
				sh_text, 22, Color(0.45, 0.85, 1.0))
		var y0 := 40.0
		var h := 22.0
		HUDShapes.parallelogram(self, Rect2(0, y0 - 4, w, h + 8), Color(0, 0, 0, 0.55), SKEW)
		var segments := maxi(1, ceili(float(max_hp) / SEGMENT_HP))
		var gap := 4.0
		var seg_w := (w - 2 * SKEW - gap * (segments - 1)) / segments
		var fill := float(hp) / SEGMENT_HP
		for i in segments:
			var x := SKEW + i * (seg_w + gap)
			HUDShapes.parallelogram(self, Rect2(x, y0, seg_w, h), Color(1, 1, 1, 0.12), SKEW * 0.5)
			var part := clampf(fill - i, 0.0, 1.0)
			if part > 0.0:
				HUDShapes.parallelogram(self, Rect2(x, y0, seg_w * part, h),
					Color(1.0, 0.35, 0.35) if low else Color(0.97, 0.97, 0.97), SKEW * 0.5)
		if heal_t > 0.0:
			# Soin reçu : contour vert et « +N » au-dessus de la barre
			var green := Color(0.45, 1.0, 0.6, heal_t)
			var r := Rect2(0, y0 - 4, w, h + 8)
			draw_polyline(PackedVector2Array([Vector2(r.position.x + SKEW, r.position.y), Vector2(r.end.x, r.position.y),
				Vector2(r.end.x - SKEW, r.end.y), Vector2(r.position.x, r.end.y), Vector2(r.position.x + SKEW, r.position.y)]), green, 2.5)
			HUDShapes.text(self, font, Vector2(w * 0.5 - 20, 28), "+%d" % heal_total, 24, green)
		if shield > 0:
			# Bouclier : fine bande bleue au-dessus de la barre
			HUDShapes.parallelogram(self, Rect2(SKEW, y0 - 9, (w - 2 * SKEW) * minf(1.0, float(shield) / max_hp), 5),
				Color(0.45, 0.85, 1.0), 3)


# ---------------------------------------------------------------- Munitions
## Arme principale et munitions, en bas à gauche (comme dans Marvel Rivals).
class AmmoCounter extends Control:
	var weapon_name := ""
	var infinite := false ## munitions illimitées (ultime de Zip)
	var buff := 0.0 ## part restante du renforcement (0 = aucun)
	var riposte := 0.0 ## part restante de la riposte de Gong (0 = aucune)
	var riposte_bonus := 50
	var _was_special := false
	var ammo := 0
	var magazine := 0
	var reloading := 0.0
	var reload_total := 1.0

	func _init() -> void:
		custom_minimum_size = Vector2(300, 92)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_values(a: int, m: int, reload_left: float, reload_time: float) -> void:
		var special := buff > 0.0 or infinite or riposte > 0.0
		if a == ammo and m == magazine and reload_left <= 0.0 and reloading <= 0.0 and not special and not _was_special:
			return
		_was_special = special
		ammo = a
		magazine = m
		reloading = reload_left
		reload_total = reload_time
		queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var low := ammo <= magazine / 5
		# Étiquette de l'arme (bandeau incliné)
		var label := weapon_name.to_upper()
		var label_w := HUDShapes.width(font, label, 15) + 28
		HUDShapes.parallelogram(self, Rect2(0, 0, label_w, 24), Color(0.08, 0.06, 0.14, 0.75), 8)
		HUDShapes.parallelogram(self, Rect2(0, 0, 5, 24), YELLOW, 3)
		HUDShapes.text(self, font, Vector2(14, 18), label, 15, Color.WHITE)
		# Munitions : chargeur, gros chiffre, capacité
		for i in 3:
			HUDShapes.parallelogram(self, Rect2(4 + i * 10, 40, 6, 26), Color(1, 1, 1, 0.35 + i * 0.2), 3)
		if magazine <= 0 and riposte > 0.0:
			HUDShapes.text(self, font, Vector2(42, 66), "RIPOSTE !", 26, YELLOW)
			HUDShapes.text(self, font, Vector2(176, 66), "cadence +%d %%" % riposte_bonus, 15, YELLOW)
			var bar_y := 90.0 if buff > 0.0 else 82.0
			HUDShapes.parallelogram(self, Rect2(0, bar_y, 220, 5), Color(0, 0, 0, 0.5), 3)
			HUDShapes.parallelogram(self, Rect2(0, bar_y, 220 * riposte, 5), Color(1.0, 0.55, 0.15), 3)
		elif magazine <= 0:
			HUDShapes.text(self, font, Vector2(42, 66), "CORPS À CORPS", 24, Color.WHITE)
		elif infinite:
			HUDShapes.text(self, font, Vector2(42, 72), "∞", 56, YELLOW)
			HUDShapes.text(self, font, Vector2(92, 66), "MUNITIONS ILLIMITÉES", 15, YELLOW)
		else:
			var ammo_text := "%d" % ammo
			var ammo_w := HUDShapes.width(font, ammo_text, 48)
			HUDShapes.text(self, font, Vector2(42, 70), ammo_text, 48, Color(1.0, 0.4, 0.4) if low else Color.WHITE)
			HUDShapes.text(self, font, Vector2(48 + ammo_w, 70), "/ %d" % magazine, 22, Color(1, 1, 1, 0.6))
		if buff > 0.0:
			# Durée restante du renforcement
			HUDShapes.parallelogram(self, Rect2(0, 82, 220, 6), Color(0, 0, 0, 0.5), 3)
			HUDShapes.parallelogram(self, Rect2(0, 82, 220 * buff, 6), YELLOW, 3)
		if reloading > 0.0:
			var ratio := 1.0 - reloading / maxf(reload_total, 0.01)
			HUDShapes.parallelogram(self, Rect2(0, 82, 220, 6), Color(0, 0, 0, 0.5), 3)
			HUDShapes.parallelogram(self, Rect2(0, 82, 220 * ratio, 6), YELLOW, 3)
			HUDShapes.text(self, font, Vector2(150, 70), "RECHARGEMENT", 13, YELLOW)


# ---------------------------------------------------------------- Icône d'aptitude
class AbilityIcon extends Control:
	var glyph := "" ## "dash", "parcel", "ult"
	var button := "" ## "LB", "RB", "Y"
	var ability_name := ""
	var is_ult := false
	var cooldown_ratio := 0.0 ## part restante de la recharge (0 = prête)
	var cooldown_text := ""
	var ult_ratio := 0.0
	var available := false
	var active := false
	var active_ratio := 0.0 ## part restante d'un effet maintenu (garde)
	var _pulse := 0.0
	var _burst := 0.0 ## éclat « ultime prêt », de 1 à 0
	var _sig := ""

	func _init(g: String, b: String, n: String, ult := false) -> void:
		glyph = g
		button = b
		ability_name = n
		is_ult = ult
		custom_minimum_size = Vector2(124, 150) if ult else Vector2(96, 136)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_pulse = fmod(_pulse + delta, 1.2)
		if _burst > 0.0:
			_burst = maxf(0.0, _burst - delta / 0.6)
			queue_redraw()
		# Redessin seulement si quelque chose a changé (l'icône est sinon redessinée à chaque image)
		var pulsing := is_ult and ult_ratio >= 1.0
		var sig := "%s|%d|%d|%s|%s|%s|%s|%d|%d|%s" % [cooldown_text, int(cooldown_ratio * 200.0), int(ult_ratio * 100.0),
			available, active, glyph, Controls.touch_active(), int(_pulse * 20.0) if pulsing else -1,
			int(active_ratio * 100.0), ability_name]
		if sig != _sig:
			_sig = sig
			queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		if is_ult:
			_draw_ult(font)
		else:
			_draw_tile(font)
		# Nom au-dessus de la tuile, réduit s'il déborderait sur la tuile voisine
		var fs := 13
		var name_w := HUDShapes.width(font, ability_name, fs)
		while name_w > size.x - 2.0 and fs > 8:
			fs -= 1
			name_w = HUDShapes.width(font, ability_name, fs)
		HUDShapes.text(self, font, Vector2(size.x * 0.5 - name_w * 0.5, 13), ability_name, fs, Color(1, 1, 1, 0.8))

	func burst() -> void:
		_burst = 1.0

	func _draw_tile(font: Font) -> void:
		var side := size.x - 16
		var rect := Rect2(8, 24, side, side)
		HUDShapes.parallelogram(self, rect.grow(3), YELLOW if available or active else Color(1, 1, 1, 0.3), SKEW)
		HUDShapes.parallelogram(self, rect, Color(0.08, 0.07, 0.13, 0.85), SKEW)
		var center := rect.get_center()
		if active:
			# Effet maintenu : la jauge jaune se vide au fil de la durée restante
			var ah := rect.size.y * active_ratio
			HUDShapes.parallelogram(self, Rect2(rect.position.x, rect.end.y - ah, rect.size.x, ah),
				Color(YELLOW, 0.4), SKEW * ah / rect.size.y)
		_draw_glyph(center, 22.0, Color.WHITE if available or active else Color(1, 1, 1, 0.35))
		if not available and not active:
			var h := rect.size.y * cooldown_ratio
			HUDShapes.parallelogram(self, Rect2(rect.position.x, rect.end.y - h, rect.size.x, h),
				Color(0, 0, 0, 0.45), SKEW * h / rect.size.y)
			var tw := HUDShapes.width(font, cooldown_text, 30)
			HUDShapes.text(self, font, center + Vector2(-tw * 0.5, 11), cooldown_text, 30, Color.WHITE)
		if not Controls.touch_active():
			HUDShapes.button_badge(self, font, Vector2(center.x, rect.end.y + 16), button)

	func _draw_ult(font: Font) -> void:
		var center := Vector2(size.x * 0.5, 78)
		var radius := 46.0
		if _burst > 0.0:
			var k := 1.0 - _burst
			var spread := 1.0 - _burst * _burst
			draw_circle(center, radius + 8, Color(1, 1, 1, 0.7 * _burst))
			draw_arc(center, radius + 10 + 46 * spread, 0, TAU, 48, Color(YELLOW, _burst), 7.0 * _burst + 1.0, true)
			for i in 10:
				var d := Vector2.from_angle(i * TAU / 10.0 + k * 0.4)
				draw_line(center + d * (radius + 14 + 30 * spread), center + d * (radius + 22 + 52 * spread), Color(YELLOW, _burst), 3.0, true)
		if available:
			draw_circle(center, radius + 9, Color(YELLOW, 0.35 + 0.25 * sin(_pulse / 1.2 * TAU)))
		draw_circle(center, radius, Color(0.08, 0.07, 0.13, 0.88))
		draw_arc(center, radius - 4, 0, TAU, 48, Color(1, 1, 1, 0.15), 6, true)
		var ratio := 1.0 if active else ult_ratio
		if ratio > 0.0:
			draw_arc(center, radius - 4, -PI / 2, -PI / 2 + TAU * ratio, 48,
				YELLOW if available or active else Color(1, 0.85, 0.3, 0.85), 6, true)
		_draw_glyph(center + Vector2(0, -8), 20.0, YELLOW if available else Color(1, 1, 1, 0.55))
		var label := "EN COURS" if active else ("PRÊT" if available else "%d %%" % floori(ult_ratio * 100.0))
		var fs := 16 if active or available else 20
		var tw := HUDShapes.width(font, label, fs)
		draw_string(font, center + Vector2(-tw * 0.5, 28), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			YELLOW if available or active else Color.WHITE)
		if not Controls.touch_active():
			HUDShapes.button_badge(self, font, Vector2(center.x, center.y + radius + 8), button)

	func _draw_glyph(c: Vector2, s: float, col: Color) -> void:
		match glyph:
			"dash": # double chevron
				for k in 2:
					var o := Vector2(-s * 0.45 + k * s * 0.6, 0)
					draw_polyline(PackedVector2Array([c + o + Vector2(-s * 0.3, -s * 0.6),
						c + o + Vector2(s * 0.25, 0), c + o + Vector2(-s * 0.3, s * 0.6)]), col, 5.0, true)
			"parcel": # colis avec ruban et mèche
				var r := Rect2(c - Vector2(s * 0.7, s * 0.45), Vector2(s * 1.4, s * 1.1))
				draw_rect(r, col, false, 4.0)
				draw_line(Vector2(c.x, r.position.y), Vector2(c.x, r.end.y), col, 3.0)
				draw_line(Vector2(r.position.x, c.y + s * 0.1), Vector2(r.end.x, c.y + s * 0.1), col, 3.0)
				draw_line(Vector2(c.x, r.position.y), c + Vector2(s * 0.4, -s * 0.9), PINK, 3.0)
				draw_circle(c + Vector2(s * 0.45, -s * 0.95), 3.5, PINK)
			"wall": # mur de briques
				for row in 3:
					for k in 3:
						var off := 0.5 if row % 2 == 1 else 0.0
						var bx := c.x - s * 0.9 + (k + off) * s * 0.6
						if bx + s * 0.55 > c.x + s * 0.95:
							continue
						draw_rect(Rect2(bx, c.y - s * 0.75 + row * s * 0.5, s * 0.55, s * 0.42), col, false, 2.5)
			"charge": # bélier : flèche épaisse et impact
				draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.8, -s * 0.25), c + Vector2(s * 0.2, -s * 0.25),
					c + Vector2(s * 0.2, -s * 0.6), c + Vector2(s * 0.8, 0), c + Vector2(s * 0.2, s * 0.6),
					c + Vector2(s * 0.2, s * 0.25), c + Vector2(-s * 0.8, s * 0.25)]), col)
			"slam": # impact au sol : poing et ondes
				draw_rect(Rect2(c + Vector2(-s * 0.3, -s * 0.8), Vector2(s * 0.6, s * 0.7)), col)
				draw_arc(c + Vector2(0, s * 0.5), s * 0.45, PI, TAU, 12, col, 3.0)
				draw_arc(c + Vector2(0, s * 0.5), s * 0.85, PI * 1.08, TAU * 0.96, 16, col, 3.0)
			"can": # canette avec bulles
				draw_rect(Rect2(c + Vector2(-s * 0.35, -s * 0.6), Vector2(s * 0.7, s * 1.25)), col, false, 3.5)
				draw_line(c + Vector2(-s * 0.35, -s * 0.1), c + Vector2(s * 0.35, -s * 0.1), col, 2.5)
				draw_circle(c + Vector2(s * 0.55, -s * 0.75), 3.5, Color(0.35, 0.95, 0.55))
				draw_circle(c + Vector2(s * 0.75, -s * 0.35), 2.5, Color(0.35, 0.95, 0.55))
			"gas": # nuage collant
				for p in [Vector2(-0.4, 0.1), Vector2(0.0, -0.2), Vector2(0.4, 0.1), Vector2(0.0, 0.3)]:
					draw_arc(c + p * s, s * 0.38, 0, TAU, 16, col, 3.0)
			"fountain": # fontaine : jets et bassin
				draw_line(c + Vector2(-s * 0.8, s * 0.6), c + Vector2(s * 0.8, s * 0.6), col, 4.0)
				for k in [-1, 0, 1]:
					draw_arc(c + Vector2(k * s * 0.35, s * 0.6), s * (0.55 if k == 0 else 0.4), PI, PI * 1.9 if k >= 0 else PI * 1.6, 12, col, 3.0)
				draw_circle(c + Vector2(0, -s * 0.45), 4.0, col)
			"ult": # triple chevron « livraison express »
				for k in 3:
					var o := Vector2(-s * 0.7 + k * s * 0.55, 0)
					draw_polyline(PackedVector2Array([c + o + Vector2(-s * 0.25, -s * 0.55),
						c + o + Vector2(s * 0.2, 0), c + o + Vector2(-s * 0.25, s * 0.55)]), col, 4.5, true)
			"leap": # bond : arc et point d'impact
				draw_arc(c + Vector2(0, s * 0.45), s * 0.8, PI * 1.05, TAU * 0.97, 16, col, 4.0)
				draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.62, s * 0.05), c + Vector2(s * 0.95, s * 0.2),
					c + Vector2(s * 0.7, s * 0.5)]), col)
				draw_line(c + Vector2(s * 0.35, s * 0.72), c + Vector2(s * 0.95, s * 0.72), col, 3.0)
			"uppercut": # gant qui monte
				draw_circle(c + Vector2(0, -s * 0.2), s * 0.42, col)
				draw_rect(Rect2(c + Vector2(-s * 0.25, s * 0.15), Vector2(s * 0.5, s * 0.45)), col)
				for k in [-1, 1]:
					draw_line(c + Vector2(k * s * 0.7, s * 0.6), c + Vector2(k * s * 0.7, -s * 0.5), col, 2.5)
			"ko": # deux gants entrechoqués et étoile
				draw_circle(c + Vector2(-s * 0.42, s * 0.15), s * 0.36, col)
				draw_circle(c + Vector2(s * 0.42, s * 0.15), s * 0.36, col)
				var star := PackedVector2Array()
				for k in 10:
					var a := -PI / 2 + k * PI / 5
					star.append(c + Vector2(0, -s * 0.62) + Vector2(cos(a), sin(a)) * s * (0.32 if k % 2 == 0 else 0.13))
				draw_colored_polygon(star, YELLOW)
			"bubble": # bulle avec reflet
				draw_arc(c, s * 0.72, 0, TAU, 24, col, 3.5)
				draw_arc(c, s * 0.48, PI * 1.1, PI * 1.45, 8, col, 3.0)
			"bounce": # bulle qui repousse
				draw_arc(c + Vector2(-s * 0.25, 0), s * 0.5, 0, TAU, 20, col, 3.5)
				for k in [-1, 0, 1]:
					draw_line(c + Vector2(s * 0.45, k * s * 0.4), c + Vector2(s * 0.9, k * s * 0.55), col, 3.0)
			"spark": # charge étincelle : boule d'énergie, éclair et rayons
				draw_arc(c, s * 0.5, 0, TAU, 20, col, 3.0, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.12, -s * 0.42), c + Vector2(-s * 0.2, s * 0.05),
					c + Vector2(s * 0.02, s * 0.05), c + Vector2(-s * 0.12, s * 0.42), c + Vector2(s * 0.2, -s * 0.05),
					c + Vector2(-s * 0.02, -s * 0.05)]), col)
				for k in 6:
					var dir := Vector2.from_angle(k * TAU / 6.0 + 0.3)
					draw_line(c + dir * s * 0.68, c + dir * s * 0.95, col, 2.5, true)
			"scope": # lunette : cercle et réticule
				draw_arc(c, s * 0.62, 0, TAU, 24, col, 3.5, true)
				draw_line(c + Vector2(-s * 0.9, 0), c + Vector2(s * 0.9, 0), col, 2.5, true)
				draw_line(c + Vector2(0, -s * 0.9), c + Vector2(0, s * 0.9), col, 2.5, true)
				draw_circle(c, s * 0.12, col)
			"dart": # fléchette et onde de repérage
				draw_line(c + Vector2(-s * 0.7, s * 0.7), c + Vector2(s * 0.35, -s * 0.35), col, 3.5, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.6, -s * 0.6), c + Vector2(s * 0.15, -s * 0.42),
					c + Vector2(s * 0.42, -s * 0.15)]), col)
				draw_line(c + Vector2(-s * 0.7, s * 0.7), c + Vector2(-s * 0.85, s * 0.35), col, 3.0, true)
				draw_line(c + Vector2(-s * 0.7, s * 0.7), c + Vector2(-s * 0.35, s * 0.85), col, 3.0, true)
				draw_arc(c + Vector2(s * 0.6, -s * 0.6), s * 0.32, PI * 0.6, PI * 1.9, 10, col, 2.5, true)
			"spring": # ressort et flèche vers le haut
				var zig := PackedVector2Array()
				for k in 7:
					zig.append(c + Vector2((-1 if k % 2 == 0 else 1) * s * 0.4, s * 0.85 - k * s * 0.2))
				draw_polyline(zig, col, 3.0, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.95), c + Vector2(-s * 0.4, -s * 0.45),
					c + Vector2(s * 0.4, -s * 0.45)]), col)
			"trophy": # coupe du champion
				draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.55, -s * 0.7), c + Vector2(s * 0.55, -s * 0.7),
					c + Vector2(s * 0.3, s * 0.05), c + Vector2(-s * 0.3, s * 0.05)]), col)
				draw_arc(c + Vector2(-s * 0.55, -s * 0.4), s * 0.22, PI * 0.5, PI * 1.5, 8, col, 3.0, true)
				draw_arc(c + Vector2(s * 0.55, -s * 0.4), s * 0.22, -PI * 0.5, PI * 0.5, 8, col, 3.0, true)
				draw_line(c + Vector2(0, s * 0.05), c + Vector2(0, s * 0.55), col, 4.0, true)
				draw_line(c + Vector2(-s * 0.4, s * 0.7), c + Vector2(s * 0.4, s * 0.7), col, 5.0, true)
			"hook": # ancre : verge, jas, bras en arc, organeau
				draw_line(c + Vector2(0, -s * 0.7), c + Vector2(0, s * 0.75), col, 3.5, true)
				draw_line(c + Vector2(-s * 0.4, -s * 0.38), c + Vector2(s * 0.4, -s * 0.38), col, 3.5, true)
				draw_arc(c + Vector2(0, s * 0.15), s * 0.62, 0.35, PI - 0.35, 16, col, 3.5, true)
				draw_arc(c + Vector2(0, -s * 0.82), s * 0.16, 0, TAU, 12, col, 3.0, true)
			"storm": # ciré : capuche et gouttes
				draw_arc(c + Vector2(0, s * 0.05), s * 0.55, PI, TAU, 16, col, 4.0, true)
				draw_line(c + Vector2(-s * 0.55, s * 0.05), c + Vector2(s * 0.55, s * 0.05), col, 4.0, true)
				for k in 3:
					var dp := c + Vector2((k - 1) * s * 0.42, s * 0.5 + (k % 2) * s * 0.18)
					draw_circle(dp, s * 0.1, col)
			"wave": # vague qui s'enroule
				var pts := PackedVector2Array()
				for k in 13:
					var t := k / 12.0
					pts.append(c + Vector2(-s * 0.85 + t * s * 1.7, s * 0.55 - sin(t * PI * 0.9) * s * 0.9 * t))
				draw_polyline(pts, col, 4.0, true)
				draw_arc(c + Vector2(s * 0.35, -s * 0.2), s * 0.3, -PI * 0.9, PI * 0.35, 12, col, 4.0, true)
				draw_line(c + Vector2(-s * 0.85, s * 0.75), c + Vector2(s * 0.85, s * 0.75), col, 3.0, true)
			"guard": # bouclier et deux gants levés
				var shield_pts := PackedVector2Array([c + Vector2(-s * 0.8, -s * 0.75), c + Vector2(s * 0.8, -s * 0.75),
					c + Vector2(s * 0.75, s * 0.1), c + Vector2(0, s * 0.85), c + Vector2(-s * 0.75, s * 0.1),
					c + Vector2(-s * 0.8, -s * 0.75)])
				draw_polyline(shield_pts, col, 3.5, true)
				draw_circle(c + Vector2(-s * 0.3, -s * 0.1), s * 0.27, col)
				draw_circle(c + Vector2(s * 0.3, -s * 0.1), s * 0.27, col)
			"dome": # dôme de savon
				draw_arc(c + Vector2(0, s * 0.5), s * 0.85, PI, TAU, 20, col, 4.0)
				draw_line(c + Vector2(-s * 0.95, s * 0.5), c + Vector2(s * 0.95, s * 0.5), col, 4.0)
				draw_arc(c + Vector2(0, s * 0.5), s * 0.55, PI * 1.15, PI * 1.45, 8, col, 3.0)


# ---------------------------------------------------------------- Icônes d'élimination / d'assistance
class Badges extends Control:
	const LIFE := 2.2
	var entries: Array[Dictionary] = [] ## {kind: "kill"|"assist", name, t}

	func add(kind: String, victim_name: String) -> void:
		entries.push_front({kind = kind, name = victim_name, t = LIFE})
		if entries.size() > 3:
			entries.resize(3)

	func _process(delta: float) -> void:
		if entries.is_empty():
			return
		for e in entries:
			e.t -= delta
		entries = entries.filter(func(e: Dictionary) -> bool: return e.t > 0.0)
		queue_redraw()

	func _draw() -> void:
		if entries.is_empty():
			return
		var font := ThemeDB.fallback_font
		var spacing := 150.0
		var x0 := size.x * 0.5 - (entries.size() - 1) * spacing * 0.5
		var y := size.y * 0.5 + 112.0
		for i in entries.size():
			var e: Dictionary = entries[i]
			var age: float = LIFE - e.t
			var pop := 1.0 + 0.35 * maxf(0.0, 1.0 - age / 0.15) # apparition qui « claque »
			var alpha := clampf(e.t / 0.4, 0.0, 1.0)
			var c := Vector2(x0 + i * spacing, y)
			var kill: bool = e.kind == "kill" or e.kind == "headshot"
			var r := (30.0 if kill else 24.0) * pop
			var col := Color(0.95, 0.2, 0.25, alpha) if kill else Color(1.0, 0.8, 0.0, alpha)
			# Losange
			var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
			draw_colored_polygon(pts, Color(0, 0, 0, 0.6 * alpha))
			var inner := PackedVector2Array()
			for p in pts:
				inner.append(c + (p - c) * 0.84)
			draw_colored_polygon(inner, col)
			var white := Color(1, 1, 1, alpha)
			if kill:
				# Tête de mort stylisée
				var s := r * 0.42
				draw_circle(c + Vector2(0, -s * 0.25), s * 0.8, white)
				draw_rect(Rect2(c + Vector2(-s * 0.45, s * 0.3), Vector2(s * 0.9, s * 0.5)), white)
				draw_circle(c + Vector2(-s * 0.32, -s * 0.25), s * 0.24, col)
				draw_circle(c + Vector2(s * 0.32, -s * 0.25), s * 0.24, col)
			else:
				# Main tendue : un « + »
				draw_line(c + Vector2(-r * 0.4, 0), c + Vector2(r * 0.4, 0), white, 5.0)
				draw_line(c + Vector2(0, -r * 0.4), c + Vector2(0, r * 0.4), white, 5.0)
			var label := "TIR À LA TÊTE" if e.kind == "headshot" else ("ÉLIMINATION" if kill else "ASSISTANCE")
			var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			HUDShapes.text(self, font, c + Vector2(-lw * 0.5, r + 22), label, 16, Color(col, alpha))
			var nw := font.get_string_size(e.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			HUDShapes.text(self, font, c + Vector2(-nw * 0.5, r + 40), e.name, 14, Color(1, 1, 1, 0.85 * alpha))


## Série d'éliminations : DOUBLÉ, TRIPLÉ… si chacune suit la précédente de moins de 5 s. Le texte claque
## au-dessus du réticule et un son monte d'un ton à chaque étape.
class Streak extends Control:
	const NAMES := ["", "", "DOUBLÉ", "TRIPLÉ", "QUADRUPLÉ", "MASSACRE"]
	const COLORS := [Color.WHITE, Color.WHITE, Color(1.0, 0.8, 0.1), Color(1.0, 0.5, 0.1), Color(1.0, 0.25, 0.3), Color(0.85, 0.35, 1.0)]
	var count := 0
	var _last := -100000
	var _t := 0.0
	var _sound: AudioStreamPlayer

	func _ready() -> void:
		_sound = AudioStreamPlayer.new()
		_sound.stream = Sfx.stream("point_won", 1.0)
		_sound.volume_db = -5.0
		add_child(_sound)

	func add() -> void:
		var now := Time.get_ticks_msec()
		count = count + 1 if now - _last < 5000 else 1
		_last = now
		if count >= 2:
			_t = 1.8
			_sound.pitch_scale = 1.0 + 0.12 * mini(count - 2, 4)
			_sound.play()

	func _process(delta: float) -> void:
		if _t > 0.0:
			_t -= delta
			queue_redraw()

	func _draw() -> void:
		if _t <= 0.0 or count < 2:
			return
		var i := mini(count, 5)
		var age := 1.8 - _t
		var pop := 1.0 + 0.9 * pow(maxf(0.0, 1.0 - age / 0.16), 2.0)
		var alpha := clampf(_t / 0.35, 0.0, 1.0)
		var font := ThemeDB.fallback_font
		var text: String = NAMES[i] + " !"
		var c := Vector2(size.x * 0.5, size.y * 0.5 - 120.0)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
		draw_set_transform(c, -0.035, Vector2.ONE * pop)
		var col: Color = COLORS[i]
		draw_colored_polygon(PackedVector2Array([Vector2(-w * 0.5 - 46, 8), Vector2(w * 0.5 + 58, 8), Vector2(w * 0.5 + 44, 15), Vector2(-w * 0.5 - 60, 15)]), Color(col, alpha))
		draw_string_outline(font, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, 12, Color(0.05, 0.03, 0.08, alpha))
		draw_string(font, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(col.lightened(0.25), alpha))
		draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- Construction
func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Alerte PV bas (bords rouges, battement de cœur, son étouffé) : sous tout le reste du HUD
	_low_health = LowHealthFx.new()
	_low_health.hero = hero
	_root.add_child(_low_health)

	_crosshair = Crosshair.new()
	_crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_crosshair)

	# Barre de vie : en bas, au centre
	_health = HealthBar.new()
	_health.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_health.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_health.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_health.position.y -= 24.0
	_root.add_child(_health)

	# Arme principale et munitions : en bas à gauche
	_ammo = AmmoCounter.new()
	_ammo.weapon_name = hero.data.weapon.display_name if hero else ""
	_ammo.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_ammo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_ammo.position += Vector2(32, -22)
	_root.add_child(_ammo)

	# Aptitudes : en bas à droite
	var right := VBoxContainer.new()
	right.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.grow_vertical = Control.GROW_DIRECTION_BEGIN
	right.position += Vector2(-28, -10)
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 2)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(right)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(row)
	# Garde (Gong) : visible seulement pour les héros qui en ont une
	var alt_guard: bool = hero == null or hero.data.guard
	var guard_icon := AbilityIcon.new("guard" if alt_guard else "scope", "LT",
		(hero.data.guard_name if alt_guard else "Lunette") if hero else "", false)
	guard_icon.size_flags_vertical = Control.SIZE_SHRINK_END
	guard_icon.visible = hero != null and (hero.data.guard or hero.data.scope_fov > 0.0)
	row.add_child(guard_icon)
	_icons[&"guard"] = guard_icon
	for d in [[&"ability_1", "dash", "LB", false], [&"ability_2", "parcel", "RB", false], [&"ability_3", "spark", "R3", false],
			[&"ultimate", "ult", "Y", true]]:
		var ability_data: AbilityData = hero.slot_data(d[0]) if hero else null
		var glyph: String = ability_data.icon if ability_data and ability_data.icon != "" else d[1]
		var icon := AbilityIcon.new(glyph, d[2], ability_data.display_name if ability_data else "", d[3])
		icon.size_flags_vertical = Control.SIZE_SHRINK_END
		icon.visible = ability_data != null
		row.add_child(icon)
		_icons[d[0]] = icon

	_badges = Badges.new()
	_badges.set_anchors_preset(Control.PRESET_FULL_RECT)
	_badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_badges)
	_streak = Streak.new()
	_streak.set_anchors_preset(Control.PRESET_FULL_RECT)
	_streak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_streak)
	# Sons de retour (banque Kenney) : nom interne, son, volume
	for sound in [["hit", "hit", -5.0], ["heal", "heal_hit", -5.0], ["kill_bell", "kill_bell", -1.0],
			["kill_glass", "kill_glass", -7.0], ["assist", "assist", -2.0], ["hurt", "hurt", -9.0],
			["headshot", "headshot", -1.0]]:
		var p := AudioStreamPlayer.new()
		p.stream = Sfx.stream(sound[1], 1.03)
		p.volume_db = sound[2]
		p.max_polyphony = 3
		add_child(p)
		_sounds[sound[0]] = p

	if hero:
		hero.hit_confirmed.connect(func(killed: bool) -> void:
			if not hero.last_hit_headshot:
				_crosshair.show_hit(killed))
		hero.headshot_hit.connect(func(target: Node, killed: bool) -> void:
			_crosshair.show_headshot(killed)
			_play("headshot", 40)
			_head_numbers[target] = true
			if killed:
				_head_kills[target] = true)
		hero.damage_dealt.connect(func(target: Node, amount: int) -> void:
			if not hero.last_hit_headshot:
				_play("hit", 45)
			if target.has_method("is_guarding") and target.is_guarding():
				_parried_targets[target] = true
			_damage_numbers[target] = _damage_numbers.get(target, 0) + amount)
		hero.eliminated.connect(func(target: Node) -> void:
			_play("kill_bell", 0)
			_play("kill_glass", 0)
			_streak.add()
			_badges.add("headshot" if _head_kills.has(target) else "kill", _name_of(target))
			_head_kills.erase(target))
		# Assistances : un ennemi éliminé par un autre, qu'on a blessé (ou dont on a soigné le tueur)
		for h in get_tree().get_nodes_in_group("heroes"):
			if h != hero and Teams.are_enemies(hero, h):
				h.died.connect(func(victim: Node, killer: Node) -> void:
					if killer != hero and victim.assisted_by(hero, killer):
						_play("assist", 0)
						_badges.add("assist", _name_of(victim)))
		hero.damaged.connect(func(_amount: int, _attacker: Node) -> void: _play("hurt", 140))
		hero.healed.connect(_health.show_healed)
		hero.hero_changed.connect(refresh_hero)
		hero.combo_changed.connect(refresh_hero)
		hero.heal_confirmed.connect(func(target: Node, amount: int) -> void:
			_crosshair.show_heal()
			_play("heal", 60)
			_heal_numbers[target] = _heal_numbers.get(target, 0) + amount)
	Settings.changed.connect(_apply_scale)
	get_viewport().size_changed.connect(_apply_scale)
	_apply_scale()


func _process(delta: float) -> void:
	if hero == null:
		return
	# Chiffres de soins et de dégâts, regroupés par cible toutes les 0,2 s
	_heal_t -= delta
	if _heal_t <= 0.0:
		_heal_t = 0.2
		for target in _heal_numbers:
			if is_instance_valid(target):
				FloatText.spawn(target, target.aim_point() + Vector3.UP * 0.9, "+%d" % _heal_numbers[target],
					Color(0.45, 1.0, 0.6), 96)
		_heal_numbers.clear()
		for target in _damage_numbers:
			if is_instance_valid(target):
				if _parried_targets.has(target):
					FloatText.spawn(target, target.aim_point() + Vector3.UP * 0.7, "PARÉ",
						Color(0.55, 0.85, 1.0), 80)
				elif _head_numbers.has(target):
					# Tir à la tête : chiffre plus gros, orange vif, avec un repère
					FloatText.spawn(target, target.aim_point() + Vector3.UP * 0.85, "◎ %d" % _damage_numbers[target],
						Color(1.0, 0.45, 0.12), 112)
				else:
					FloatText.spawn(target, target.aim_point() + Vector3.UP * 0.7, "%d" % _damage_numbers[target],
						Color(1.0, 0.92, 0.55), 80)
		_damage_numbers.clear()
		_head_numbers.clear()
		_parried_targets.clear()
	_health.set_values(hero.hp, hero.data.max_hp, hero.data.display_name, floori(hero.shield))
	# Écrans peu larges : la barre de vie se décale pour ne jamais passer sous les icônes d'aptitudes
	var row: Control = _icons[&"ultimate"].get_parent()
	var icons_left: float = row.get_parent().position.x + row.position.x + row.size.x
	for i in _icons.values():
		if i.visible:
			icons_left = minf(icons_left, row.get_parent().position.x + row.position.x + i.position.x)
	if Controls.touch_active():
		icons_left -= 122.0 * Settings.touch_scale # bouton de saut
	_health.position.x = minf((_root.size.x - _health.size.x) * 0.5, icons_left - _health.size.x - 8.0)
	if hero.rig and hero.rig.has_method("zoom_ratio"):
		_crosshair.set_zoom(hero.rig.zoom_ratio())
	var w = hero.weapon
	_ammo.infinite = hero.has_infinite_ammo()
	_ammo.buff = hero.buff_ratio()
	_ammo.riposte = hero.riposte_ratio()
	_ammo.riposte_bonus = roundi((hero.data.guard_riposte_rate - 1.0) * 100.0)
	_ammo.set_values(w.ammo, w.data.magazine, w.reload_left, w.data.reload_time)
	for slot in _icons:
		var icon: AbilityIcon = _icons[slot]
		if slot == &"guard":
			# En tactile, la garde et la lunette ont leur propre bouton rond (l'icône gênerait le saut)
			icon.visible = (hero.data.guard or hero.data.scope_fov > 0.0) and not Controls.touch_active()
			if icon.visible and not hero.data.guard:
				icon.active = hero.is_scoped()
				icon.active_ratio = 1.0
				icon.available = true
				icon.cooldown_ratio = 0.0
				icon.cooldown_text = ""
				continue
			if icon.visible:
				var cd: float = hero.guard_cooldown_left()
				icon.active = hero.is_guarding()
				icon.active_ratio = 1.0 - hero.guard_ratio_used()
				icon.available = cd <= 0.0 and not icon.active
				icon.cooldown_ratio = cd / maxf(hero.data.guard_cooldown, 0.01)
				icon.cooldown_text = ("%d" % ceili(cd)) if cd >= 1.0 else ("%.1f" % cd)
			continue
		var ability = hero.abilities.get(slot)
		if ability == null:
			icon.visible = false
			continue
		icon.active = ability.is_active()
		if slot == &"ultimate":
			icon.ult_ratio = hero.ult_ratio()
			icon.available = icon.ult_ratio >= 1.0 and not icon.active
			# Ultime tout juste chargé : signal sonore et éclat sur l'icône, une seule fois
			var ready_now: bool = icon.ult_ratio >= 1.0
			if ready_now and not _ult_was_ready:
				Sfx.play_2d(self, "ult_ready", 0.0, 1.0)
				icon.burst()
			_ult_was_ready = ready_now
		else:
			icon.available = ability.cooldown_left <= 0.0
			icon.cooldown_ratio = ability.cooldown_left / maxf(ability.data.cooldown, 0.01)
			icon.cooldown_text = ("%d" % ceili(ability.cooldown_left)) if ability.cooldown_left >= 1.0 \
				else ("%.1f" % ability.cooldown_left)


## Nouveau héros : icônes et noms des aptitudes.
func refresh_hero() -> void:
	_ammo.weapon_name = hero.data.weapon.display_name
	_ammo.queue_redraw()
	var defaults := {&"ability_1": "dash", &"ability_2": "parcel", &"ability_3": "spark", &"ultimate": "ult"}
	for slot in _icons:
		var icon: AbilityIcon = _icons[slot]
		if slot == &"guard":
			icon.ability_name = hero.data.guard_name if hero.data.guard else "Lunette"
			icon.glyph = "guard" if hero.data.guard else "scope"
			icon.visible = hero.data.guard or hero.data.scope_fov > 0.0
			continue
		var ability_data: AbilityData = hero.slot_data(slot)
		icon.glyph = ability_data.icon if ability_data and ability_data.icon != "" else defaults[slot]
		icon.ability_name = ability_data.display_name if ability_data else ""
		icon.visible = ability_data != null


## Zone d'écran d'une icône d'aptitude (les commandes tactiles s'en servent comme bouton).
func icon_rect(slot: StringName) -> Rect2:
	var icon: Control = _icons.get(slot)
	if icon == null or not icon.is_visible_in_tree():
		return Rect2()
	var xf := icon.get_global_transform()
	return Rect2(xf.origin, icon.size * xf.get_scale())


func _play(sound: String, min_interval_ms: int) -> void:
	var now := Time.get_ticks_msec()
	if now - _sound_last.get(sound, -100000) < min_interval_ms:
		return
	_sound_last[sound] = now
	_sounds[sound].play()


func _name_of(target: Node) -> String:
	if target.get("display_name") != null:
		return target.display_name
	return "Mannequin"


func _apply_scale() -> void:
	_root.pivot_offset = _root.size * 0.5
	_root.scale = Vector2.ONE * Settings.hud_scale
