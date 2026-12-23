extends CanvasLayer
## HUD du mode Point de contrôle :
## - en haut au centre : état du point, pourcentages des deux équipes, manches gagnées, consigne ;
## - fil des éliminations en haut à gauche ;
## - barres de vie au-dessus des têtes (ennemis visibles en rouge, alliés en bleu) ;
## - indicateur de direction des dégâts reçus ;
## - messages au centre : élimination et réapparition, fin de manche, victoire ou défaite.

const MatchResults := preload("res://scripts/ui/match_results.gd")
const Sfx := preload("res://scripts/core/sfx.gd")
const Teams := preload("res://scripts/core/teams.gd")
const ControlPointMode := preload("res://scripts/modes/control_point_mode.gd")
const CameraRig := preload("res://scripts/player/camera_rig.gd")

const FEED_TIME := 6.0
const DAMAGE_TIME := 0.9

var mode: ControlPointMode
var player: Node

var _overlay: Overlay
var _feed: Array[Dictionary] = []
var _damage: Array[Dictionary] = []
var _visible_enemies := {}
var _los_t := 0.0
var _round_banner := ""
var _ult_banners: Array = [] ## [texte, ennemi ?, temps restant] : ultimes lancés par les autres héros
var _round_banner_t := 0.0
var _combos: Array = [] ## [combo, temps restant]
var _last_count := -1 ## dernier chiffre affiché par un compte à rebours (pour le « bip »)
var _go_t := 0.0 ## « C'EST PARTI ! » affiché après le compte à rebours
var _was_setup := false
var _results_shown := false


class Overlay extends Control:
	var hud: Node

	func _draw() -> void:
		hud.draw_overlay(self)


func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay = Overlay.new()
	_overlay.hud = self
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	mode.kill_feed.connect(_on_kill)
	mode.round_over.connect(_on_round_over)
	if mode.kind == "convoy":
		mode.attack_over.connect(_on_attack_over)
	mode.match_over.connect(func(winner: int) -> void:
		Sfx.play_2d(self, "point_won" if winner == player.team else "point_lost", 0.0))
	player.damaged.connect(_on_player_damaged)
	for h in mode.heroes:
		if h != player:
			h.ability_used.connect(_on_ability_used.bind(h))


func _process(delta: float) -> void:
	for e in _feed:
		e.t -= delta
	_feed = _feed.filter(func(e: Dictionary) -> bool: return e.t > 0.0)
	for e in _damage:
		e.t -= delta
	_damage = _damage.filter(func(e: Dictionary) -> bool: return e.t > 0.0)
	_round_banner_t = maxf(0.0, _round_banner_t - delta)
	_los_t -= delta
	if _los_t <= 0.0:
		_los_t = 0.1
		_refresh_visibility()
	# Fin de partie : après la bannière de victoire / défaite (3 s), l'écran de résultats
	if mode.phase == ControlPointMode.Phase.MATCH_END and mode.phase_left <= 3.0 and not _results_shown:
		_results_shown = true
		var replay: Node = get_parent().get("replay")
		if Settings.play_of_game and replay and replay.has_play():
			replay.finished.connect(_show_results)
			replay.play()
		else:
			_show_results()
	_tick_countdown_sounds(delta)
	for b in _ult_banners:
		b[2] -= delta
	_ult_banners = _ult_banners.filter(func(b: Array) -> bool: return b[2] > 0.0)
	for c in _combos:
		c[1] -= delta
	_combos = _combos.filter(func(c: Array) -> bool: return c[1] > 0.0)
	_overlay.queue_redraw()


## Team-up gagné en cours de partie (changement de héros) : petite carte à droite. Pendant le compte à
## rebours, c'est la présentation centrale qui s'en charge (TeamUpIntro).
func show_combo(team: int, combo: Dictionary) -> void:
	if team == player.team and mode.phase != ControlPointMode.Phase.SETUP:
		_combos.append([combo, 7.0])


func _show_results() -> void:
	var results := MatchResults.new()
	results.stats = get_parent().stats
	results.mode = mode
	results.viewer = player
	get_parent().add_child(results)


## « Bip » à chaque seconde des derniers instants d'un compte à rebours, et son de départ.
func _tick_countdown_sounds(delta: float) -> void:
	_go_t = maxf(0.0, _go_t - delta)
	var setup := mode.phase == ControlPointMode.Phase.SETUP
	if _was_setup and not setup:
		_go_t = 1.4
		Sfx.play_2d(self, "point_won", -2.0)
	_was_setup = setup
	var left := -1.0
	if setup:
		left = mode.phase_left
	elif not player.alive and mode.phase < ControlPointMode.Phase.ROUND_END:
		left = mode.respawn_left(player)
	var count := ceili(left) if left > 0.0 else -1
	if count != _last_count and count > 0 and count <= 5:
		Sfx.play_2d(self, "ui_move", -2.0)
	_last_count = count


func _on_ability_used(slot: StringName, h: Node) -> void:
	if slot != &"ultimate":
		return
	var enemy: bool = Teams.are_enemies(player, h)
	var text: String = ("ULTIME ENNEMI  ·  " if enemy else "ULTIME ALLIÉ  ·  ") + h.data.display_name.to_upper()
	_ult_banners.push_front([text, enemy, 2.6])
	if _ult_banners.size() > 2:
		_ult_banners.resize(2)


func _on_kill(killer: Node, victim: Node) -> void:
	_feed.push_front({killer = killer, victim = victim, t = FEED_TIME})
	if _feed.size() > 5:
		_feed.resize(5)


## Convoi : fin de la première attaque (bannière pendant le changement de camp).
func _on_attack_over(team: int, distance: float, full: bool) -> void:
	if mode.phase == ControlPointMode.Phase.MATCH_END:
		return
	var mine: bool = team == player.team
	Sfx.play_2d(self, "point_won" if mine == full else "point_lost", -2.0)
	if full:
		_round_banner = "CONVOI LIVRÉ" if mine else "L'ENNEMI A LIVRÉ LE CONVOI"
	else:
		_round_banner = ("ATTAQUE TERMINÉE : %d m" if mine else "DÉFENSE TERMINÉE : %d m") % floori(distance)
	_round_banner_t = mode.phase_left


func _on_round_over(winner: int) -> void:
	if mode.phase == ControlPointMode.Phase.MATCH_END:
		return
	Sfx.play_2d(self, "point_won" if winner == player.team else "point_lost", -2.0)
	_round_banner = "MANCHE GAGNÉE" if winner == player.team else "MANCHE PERDUE"
	_round_banner_t = ControlPointMode.ROUND_END_TIME


func _on_player_damaged(_amount: int, attacker: Node) -> void:
	if attacker is Node3D:
		_damage.append({pos = attacker.global_position, t = DAMAGE_TIME})


func _refresh_visibility() -> void:
	_visible_enemies.clear()
	var cam := player.get_viewport().get_camera_3d()
	if cam == null:
		return
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for h in mode.heroes:
		if h == player or not h.alive or not Teams.are_enemies(player, h):
			continue
		var query := PhysicsRayQueryParameters3D.create(cam.global_position, h.aim_point())
		query.collision_mask = 1
		if space.intersect_ray(query).is_empty():
			_visible_enemies[h] = true


# ---------------------------------------------------------------- Dessin
func draw_overlay(c: Control) -> void:
	var font := ThemeDB.fallback_font
	var cam := player.get_viewport().get_camera_3d()
	if cam:
		_draw_overheads(c, font, cam)
		if mode.kind == "convoy":
			_draw_payload_marker(c, font, cam)
	_draw_damage(c)
	_draw_top(c, font)
	_draw_feed(c, font)
	_draw_center(c, font)


func _team_color(team: int) -> Color:
	return Teams.color_for(team, player.team)


func _draw_top(c: Control, font: Font) -> void:
	if mode.kind == "convoy":
		_draw_convoy_top(c, font)
		return
	var cx := c.size.x * 0.5
	var mine: int = player.team
	var theirs := 1 - mine
	var y := 22.0
	_bar(c, font, Rect2(cx - 230, y, 180, 34), mode.percent[mine], _team_color(mine), true)
	_bar(c, font, Rect2(cx + 50, y, 180, 34), mode.percent[theirs], _team_color(theirs), false)
	# Manches gagnées
	for i in ControlPointMode.ROUNDS_TO_WIN:
		_diamond(c, Vector2(cx - 220 + i * 18, y + 48), mode.rounds[mine] > i, _team_color(mine))
		_diamond(c, Vector2(cx + 220 - i * 18, y + 48), mode.rounds[theirs] > i, _team_color(theirs))
	# Point central
	var center := Vector2(cx, y + 17)
	var fill := Color(0.35, 0.35, 0.4, 0.85) if mode.owner_team < 0 else _team_color(mode.owner_team).darkened(0.25)
	c.draw_circle(center, 30, Color(0, 0, 0, 0.55))
	c.draw_circle(center, 26, fill)
	for t in 2:
		if mode.capture[t] > 0.0:
			c.draw_arc(center, 29, -PI / 2, -PI / 2 + TAU * mode.capture[t], 40, _team_color(t), 5, true)
	if mode.contested:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 120.0)
		c.draw_arc(center, 33, 0, TAU, 40, Color(1, 1, 1, pulse), 3, true)
	_text_centered(c, font, center + Vector2(0, 9), "A", 26, Color.WHITE)
	# Consigne
	_text_centered(c, font, Vector2(cx, y + 86), _instruction(), 18, Color(1, 1, 1, 0.92))


# ---------------------------------------------------------------- Convoi
## Bandeau du haut en Convoi : rôle, piste du parcours (points de passage, convoi, distance à battre),
## temps restant, consigne.
func _draw_convoy_top(c: Control, font: Font) -> void:
	var cx := c.size.x * 0.5
	var y := 20.0
	var mine: int = player.team
	var attack: bool = mode.attacker == mine
	var att_color := _team_color(mode.attacker)
	var w := 440.0
	var track := Rect2(cx - w * 0.5, y + 10, w, 14)
	_parallelogram(c, track.grow(4), Color(0, 0, 0, 0.55), 6)
	var ratio: float = mode.progress / maxf(mode.length, 0.1)
	_parallelogram(c, Rect2(track.position, Vector2(track.size.x * ratio, track.size.y)), Color(att_color, 0.9), 4)
	# Points de passage (le dernier = l'arrivée)
	for i in mode.checkpoints.size():
		var f: float = mode.checkpoints[i] / mode.length
		var p := Vector2(track.position.x + track.size.x * f, track.get_center().y)
		var passed: bool = i < mode.next_checkpoint
		if i == mode.checkpoints.size() - 1:
			c.draw_rect(Rect2(p.x - 3, p.y - 13, 6, 26), Color.WHITE)
			for k in 3:
				c.draw_rect(Rect2(p.x + 3, p.y - 13 + k * 6, 8, 3), Color.WHITE if k % 2 == 0 else Color(0, 0, 0, 0.6))
		else:
			_diamond(c, p, passed, att_color.lightened(0.3) if passed else Color(1, 1, 1, 0.6))
	# Distance à battre (deuxième manche)
	var first: int = mode.first_attacker
	if mode.round_number == 2 and mode.reached[first] >= 0.0 and not mode.delivered[first]:
		var f2: float = mode.reached[first] / mode.length
		var p2 := Vector2(track.position.x + track.size.x * f2, track.position.y - 6)
		c.draw_colored_polygon(PackedVector2Array([p2, p2 + Vector2(-7, -11), p2 + Vector2(7, -11)]), _team_color(first))
	# Le convoi sur la piste
	var lp := Vector2(track.position.x + track.size.x * ratio, track.get_center().y)
	c.draw_circle(lp, 14, Color(0, 0, 0, 0.6))
	c.draw_circle(lp, 11, att_color.lightened(0.15) if mode.moving != 0 or not mode.contested else Color(1, 0.82, 0.2))
	_loco_glyph(c, lp, Color.WHITE)
	# Rôle, à gauche ; temps restant, à droite
	var role := "ATTAQUE" if attack else "DÉFENSE"
	_text_centered(c, font, Vector2(track.position.x - 62, y + 26), role, 20, _team_color(mine).lightened(0.3))
	var tl: float = mode.time_left
	var time_text := "%d:%02d" % [int(ceil(tl)) / 60, int(ceil(tl)) % 60]
	var urgent: bool = tl <= 10.0 and mode.phase == ControlPointMode.Phase.PLAYING
	if mode.overtime and tl <= 0.0:
		time_text = "PROLONGATION"
	var tcol := Color(1.0, 0.8, 0.0) if urgent or mode.overtime else Color.WHITE
	_text_centered(c, font, Vector2(track.end.x + 70, y + 27), time_text, 22 if not mode.overtime else 16, tcol)
	_text_centered(c, font, Vector2(cx, y + 50), "MANCHE %d / 2  ·  %d m / %d m" % [mode.round_number, floori(mode.progress), floori(mode.length)], 14,
		Color(1, 1, 1, 0.7))
	_text_centered(c, font, Vector2(cx, y + 76), _convoy_instruction(), 18, Color(1, 1, 1, 0.92))


func _convoy_instruction() -> String:
	var attack: bool = mode.attacker == player.team
	match mode.phase:
		ControlPointMode.Phase.SETUP, ControlPointMode.Phase.ROUND_END, ControlPointMode.Phase.MATCH_END:
			return ""
		ControlPointMode.Phase.LOCKED:
			return ("Les portes s'ouvrent dans %d" if attack else "Prenez position : les attaquants sortent dans %d") % ceili(mode.phase_left)
	if mode.overtime and mode.time_left <= 0.0:
		return "PROLONGATION : RESTEZ AU CONVOI !" if attack else "PROLONGATION : CHASSEZ-LES DU CONVOI !"
	if mode.contested:
		return "CONVOI BLOQUÉ"
	var first: int = mode.first_attacker
	var beat := ""
	if attack and mode.round_number == 2 and mode.reached[first] >= 0.0:
		beat = "  ·  À BATTRE : " + mode.attack_text(first).to_upper()
	if attack:
		if mode.moving > 0:
			return "LE CONVOI AVANCE" + beat
		if mode.moving < 0:
			return "LE CONVOI RECULE : POUSSEZ-LE !" + beat
		return "POUSSEZ LE CONVOI" + beat
	if mode.moving > 0:
		return "ARRÊTEZ LE CONVOI !"
	if mode.moving < 0:
		return "LE CONVOI RECULE"
	return "DÉFENDEZ LE PARCOURS"


## Petite locomotive stylisée (chaudière, cabine, cheminée).
func _loco_glyph(c: Control, p: Vector2, col: Color) -> void:
	c.draw_rect(Rect2(p.x - 6, p.y - 2, 9, 5), col)
	c.draw_rect(Rect2(p.x + 2, p.y - 6, 5, 9), col)
	c.draw_rect(Rect2(p.x - 5, p.y - 6, 2.5, 4), col)


## Repère du convoi dans le monde : au-dessus de la locomotive, ou au bord de l'écran si elle est hors champ.
func _draw_payload_marker(c: Control, font: Font, cam: Camera3D) -> void:
	if mode.phase == ControlPointMode.Phase.MATCH_END:
		return
	var world: Vector3 = mode.payload_position() + Vector3.UP * 3.9
	var color := _team_color(mode.attacker)
	if mode.contested:
		color = Color(1.0, 0.82, 0.2)
	var behind := cam.is_position_behind(world)
	var center := c.size * 0.5
	var p := cam.unproject_position(world)
	if behind:
		# Derrière la caméra : repère en bas de l'écran, du bon côté
		var local := cam.global_transform.basis.inverse() * (world - cam.global_position)
		p = center + Vector2(local.x, absf(local.z) + maxf(-local.y, 0.0)).normalized() * 10000.0
	var margin := 70.0
	var area := Rect2(Vector2(margin, margin + 60), c.size - Vector2(margin * 2, margin * 2 + 60))
	var inside := not behind and area.has_point(p)
	if not inside:
		# Repère ramené au bord de l'écran, dans la direction du convoi
		var d := p - center
		if d.length() < 1.0:
			d = Vector2(0, 1)
		var half := area.size * 0.5
		var mid := area.get_center()
		d = p - mid
		var k := minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
		p = mid + d * minf(k, 1.0)
	c.draw_circle(p, 17, Color(0, 0, 0, 0.55))
	c.draw_arc(p, 17, 0, TAU, 32, color, 3, true)
	_loco_glyph(c, p, color.lightened(0.3))
	var dist := cam.global_position.distance_to(world)
	if not inside or dist > 12.0:
		_text_centered(c, font, p + Vector2(0, 34), "%d m" % roundi(dist), 14, Color(1, 1, 1, 0.85))


func _instruction() -> String:
	var mine: int = player.team
	match mode.phase:
		ControlPointMode.Phase.SETUP:
			return ""
		ControlPointMode.Phase.LOCKED:
			return "Le point s'ouvre dans %d" % ceili(mode.phase_left)
		ControlPointMode.Phase.ROUND_END, ControlPointMode.Phase.MATCH_END:
			return ""
	if mode.contested:
		return "PROLONGATION" if mode.owner_team >= 0 and mode.percent[mode.owner_team] >= 99.0 else "POINT CONTESTÉ"
	if mode.capture[mine] > 0.0:
		return "CAPTURE EN COURS"
	if mode.capture[1 - mine] > 0.0:
		return "L'ENNEMI PREND LE POINT"
	if mode.owner_team == mine:
		return "DÉFENDEZ LE POINT"
	if mode.owner_team == 1 - mine:
		return "REPRENEZ LE POINT"
	return "PRENEZ LE POINT"


func _bar(c: Control, font: Font, r: Rect2, pct: float, color: Color, left: bool) -> void:
	_parallelogram(c, r, Color(0, 0, 0, 0.55), 10)
	var w := r.size.x * pct / 100.0
	var fill_rect := Rect2(r.position.x if left else r.end.x - w, r.position.y, w, r.size.y)
	_parallelogram(c, fill_rect, Color(color, 0.85), 10)
	_text_centered(c, font, r.get_center() + Vector2(0, 8), "%d %%" % floori(pct), 22, Color.WHITE)


func _diamond(c: Control, p: Vector2, filled: bool, color: Color) -> void:
	var pts := PackedVector2Array([p + Vector2(0, -6), p + Vector2(6, 0), p + Vector2(0, 6), p + Vector2(-6, 0)])
	if filled:
		c.draw_colored_polygon(pts, color)
	pts.append(pts[0])
	c.draw_polyline(pts, Color(1, 1, 1, 0.8), 1.5, true)


func _draw_feed(c: Control, font: Font) -> void:
	var y := 34.0
	for e in _feed:
		var a: float = clampf(e.t, 0.0, 1.0)
		var killer: Node = e.killer
		var victim: Node = e.victim
		var x := 24.0
		var k_name: String = killer.display_name if killer and killer.get("display_name") else "?"
		var k_col := _team_color(killer.team) if killer and killer.get("team") != null else Color.WHITE
		c.draw_rect(Rect2(16, y - 20, 330, 28), Color(0, 0, 0, 0.45 * a))
		c.draw_string(font, Vector2(x, y), k_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(k_col.lightened(0.2), a))
		x += font.get_string_size(k_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 10
		c.draw_string(font, Vector2(x, y), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1, 0.8 * a))
		x += 22
		c.draw_string(font, Vector2(x, y), victim.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17,
			Color(_team_color(victim.team).lightened(0.2), a))
		y += 32


func _draw_overheads(c: Control, font: Font, cam: Camera3D) -> void:
	for h in mode.heroes:
		if h == player or not h.alive:
			continue
		var ally: bool = not Teams.are_enemies(player, h)
		var is_killer: bool = player.rig.view == CameraRig.View.KILLCAM and h == player.rig.killer
		if not ally and not _visible_enemies.has(h) and not is_killer:
			continue
		var world: Vector3 = h.aim_point() + Vector3.UP * 1.0
		if cam.is_position_behind(world):
			continue
		var dist := cam.global_position.distance_to(world)
		if dist > 45.0:
			continue
		var p := cam.unproject_position(world)
		var color := _team_color(h.team)
		var w := 64.0
		var ratio: float = float(h.hp) / h.data.max_hp
		_parallelogram(c, Rect2(p.x - w * 0.5, p.y, w, 7), Color(0, 0, 0, 0.6), 3)
		_parallelogram(c, Rect2(p.x - w * 0.5, p.y, w * ratio, 7), color, 3)
		_text_centered(c, font, p + Vector2(0, -5), h.display_name, 18 if is_killer else 14, color.lightened(0.35))
		if is_killer:
			# Repère du tueur pendant la kill cam, visible à travers les murs
			var tip := p + Vector2(0, -30)
			c.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-10, -16), tip + Vector2(10, -16)]), Teams.RED)


func _draw_damage(c: Control) -> void:
	if _damage.is_empty() or player.rig == null:
		return
	var center := c.size * 0.5
	for e in _damage:
		var to: Vector3 = e.pos - player.global_position
		var local := Basis(Vector3.UP, player.rig.yaw).inverse() * to
		var angle := atan2(local.x, -local.z) # 0 = devant, positif = à droite
		var a: float = e.t / DAMAGE_TIME
		var screen_angle := -PI / 2 + angle
		c.draw_arc(center, 130, screen_angle - 0.35, screen_angle + 0.35, 16, Color(1, 0.15, 0.15, 0.85 * a), 10, true)


## Bandeaux d'ultimes (à droite, au-dessus du bouton de tir tactile) : rouge et clignotant pour un ennemi,
## bleu pour un allié.
## Combos d'équipe disponibles, à droite : carte complète pour celui du joueur, une ligne pour les autres.
func _draw_combos(c: Control, font: Font) -> void:
	var y := 110.0
	var sorted := _combos.duplicate()
	sorted.sort_custom(func(a: Array, b: Array) -> bool: return _is_mine(a[0]) and not _is_mine(b[0]))
	for e in sorted:
		var combo: Dictionary = e[0]
		var star: HeroData = load("res://heroes/%s.tres" % combo.star)
		var anchor: HeroData = load("res://heroes/%s.tres" % combo.anchor)
		var slide := 1.0 - pow(1.0 - clampf((7.0 - e[1]) / 0.35, 0.0, 1.0), 3.0)
		var alpha := clampf(e[1] / 0.4, 0.0, 1.0)
		var mine := _is_mine(combo)
		var w := 350.0
		var h := 118.0 if mine else 50.0
		var x := c.size.x - (w + 24.0) * slide
		_parallelogram(c, Rect2(x, y, w, h), Color(0.05, 0.03, 0.1, 0.8 * alpha), 10)
		_parallelogram(c, Rect2(x, y, w * 0.5, 4), Color(star.color, alpha), 2)
		_parallelogram(c, Rect2(x + w * 0.5, y, w * 0.5, 4), Color(anchor.color, alpha), 2)
		c.draw_string(font, Vector2(x + 22, y + 21), "TEAM-UP  ·  %s + %s" % [star.display_name, anchor.display_name],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.7 * alpha))
		c.draw_string(font, Vector2(x + 22, y + (46 if mine else 41)), combo.name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1,
			22 if mine else 16, Color(1.0, 0.82, 0.2, alpha))
		if mine:
			if player.combo.get("id", "") == combo.id:
				c.draw_string(font, Vector2(x + 22, y + 46), Controls.hint("R3", "3e icône"), HORIZONTAL_ALIGNMENT_RIGHT, w - 44, 20, Color(0.5, 0.95, 1.0, alpha))
			c.draw_multiline_string(font, Vector2(x + 18, y + 66), combo.desc, HORIZONTAL_ALIGNMENT_LEFT, w - 36, 13, 3, Color(1, 1, 1, 0.88 * alpha))
		y += h + 8.0


func _is_mine(combo: Dictionary) -> bool:
	var id: String = player.data.resource_path.get_file().get_basename()
	return combo.star == id or combo.anchor == id


func _draw_ult_banners(c: Control, font: Font) -> void:
	var y := 196.0
	for b in _ult_banners:
		var enemy: bool = b[1]
		var t: float = b[2]
		var alpha := minf(1.0, t / 0.4)
		var size := 22 if enemy else 18
		var w := font.get_string_size(b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 60
		var x := c.size.x - 36.0 - w
		var bg := Color(Teams.RED, 0.85 * alpha) if enemy else Color(0.08, 0.1, 0.2, 0.75 * alpha)
		if enemy and fmod(t, 0.5) < 0.12:
			bg = Color(1, 1, 1, 0.9 * alpha) # éclair d'alerte
		c.draw_colored_polygon(PackedVector2Array([Vector2(x + 14, y), Vector2(x + w, y), Vector2(x + w - 14, y + size + 16),
			Vector2(x, y + size + 16)]), bg)
		if not enemy:
			c.draw_rect(Rect2(x + 10, y, 5, size + 16), Teams.BLUE)
		var fg := Color(1, 1, 1, alpha) if not enemy or fmod(t, 0.5) >= 0.12 else Color(Teams.RED, alpha)
		c.draw_string(font, Vector2(x + 30, y + size + 4), b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size, fg)
		y += size + 24


func _draw_center(c: Control, font: Font) -> void:
	_draw_ult_banners(c, font)
	_draw_combos(c, font)
	var center := c.size * 0.5
	if mode.phase == ControlPointMode.Phase.MATCH_END:
		var win: bool = mode.winner == player.team
		_panel_text(c, font, center + Vector2(0, -60), "VICTOIRE" if win else "DÉFAITE", 64,
			Color(1.0, 0.8, 0.0) if win else Teams.RED)
		_text_centered(c, font, center + Vector2(0, -10), mode.score_text(player.team), 26, Color.WHITE)
		_text_centered(c, font, center + Vector2(0, 24), "Retour au menu dans %d" % ceili(maxf(mode.phase_left, 0.0)), 18, Color(1, 1, 1, 0.8))
		return
	if mode.phase == ControlPointMode.Phase.SETUP:
		var title := "LA PARTIE COMMENCE DANS" if mode.round_number == 1 else "MANCHE %d DANS" % mode.round_number
		_panel_text(c, font, center + Vector2(0, -222), title, 30, Color.WHITE)
		_big_number(c, font, center + Vector2(0, -122), mode.phase_left)
		if mode.kind == "convoy":
			var attack: bool = mode.attacker == player.team
			_text_centered(c, font, center + Vector2(0, -28), "VOUS ATTAQUEZ : escortez le convoi jusqu'à la base ennemie" if attack
				else "VOUS DÉFENDEZ : empêchez le convoi d'atteindre votre base", 20, _team_color(player.team).lightened(0.35))
			_text_centered(c, font, center + Vector2(0, -2), _hero_hint(), 16, Color(1, 1, 1, 0.75))
			return
		_text_centered(c, font, center + Vector2(0, -36), _hero_hint(), 18, Color(1, 1, 1, 0.85))
		return
	if _go_t > 0.0:
		var a := minf(1.0, _go_t / 0.4)
		_panel_text(c, font, center + Vector2(0, -90), "C'EST PARTI !", 56, Color(1.0, 0.8, 0.0, a))
	if player.alive and player.safe and mode.phase < ControlPointMode.Phase.ROUND_END:
		_text_centered(c, font, Vector2(center.x, c.size.y - 120), "  ·  ".join(["ZONE PROTÉGÉE", _hero_hint()]).trim_suffix("  ·  "), 17,
			Teams.BLUE.lightened(0.45))
	if _round_banner_t > 0.0:
		_panel_text(c, font, center + Vector2(0, -70), _round_banner, 48, Color(1.0, 0.8, 0.0))
		var next := "Changement de camp : manche %d dans %d" if mode.kind == "convoy" else "Manche %d dans %d"
		_text_centered(c, font, center + Vector2(0, -28), next % [mode.round_number + 1, ceili(mode.phase_left)], 18, Color.WHITE)
	if not player.alive:
		var rig = player.rig
		# Grand compte à rebours de réapparition, au centre
		if mode.phase < ControlPointMode.Phase.ROUND_END:
			_big_number(c, font, center + Vector2(0, -150), mode.respawn_left(player))
			_text_centered(c, font, center + Vector2(0, -60), "RÉAPPARITION", 18, Color(1, 1, 1, 0.9))
			var parts := []
			if player.pending_data:
				parts.append("Prochain héros : " + player.pending_data.display_name)
			if _hero_hint() != "":
				parts.append(_hero_hint())
			_text_centered(c, font, center + Vector2(0, -36), "  ·  ".join(parts), 16, Color(1, 1, 1, 0.8))
		# Récap de mort pendant toute l'attente ; en vue spectateur, le nom de l'allié suivi passe au-dessus
		var top := _draw_death_recap(c, font)
		if rig.view != CameraRig.View.KILLCAM:
			var who: String = rig.spectated.display_name if rig.spectated else "aucun allié en vie"
			_panel_text(c, font, Vector2(center.x, top - 46), "SPECTATEUR  ·  " + who.to_upper(), 22, Teams.BLUE.lightened(0.3))
			_text_centered(c, font, Vector2(center.x, top - 14), Controls.hint("LB / RB : changer d'allié", "◀  ▶ : changer d'allié"), 15, Color(1, 1, 1, 0.75))


## Très grand chiffre de compte à rebours, qui « tape » au début de chaque seconde.
## Récap de mort (pendant la caméra de mort) : qui t'a éliminé et avec quoi, PV restants du tueur,
## puis les dégâts reçus de chaque ennemi pendant les 10 dernières secondes, détaillés par arme ou capacité.
func _draw_death_recap(c: Control, font: Font) -> float:
	var recap: Dictionary = player.death_recap
	var killer: Node = recap.get("killer")
	if not is_instance_valid(killer):
		killer = null
	var lines: Array = recap.get("lines", [])
	var shown := mini(lines.size(), 4)
	var w := 640.0
	var row_h := 44.0
	var h := 112.0 + shown * row_h
	var x := (c.size.x - w) * 0.5
	var y := c.size.y - 118.0 - h # au-dessus de la barre de vie du HUD
	_parallelogram(c, Rect2(x, y, w, h), Color(0.05, 0.03, 0.08, 0.82), 16)
	_parallelogram(c, Rect2(x, y, w, 5), Teams.RED, 16)
	# Titre : par qui, et le coup fatal
	var title := "ÉLIMINÉ"
	if killer and killer != player:
		title += " PAR " + killer.display_name.to_upper()
	c.draw_string(font, Vector2(x + 30, y + 40), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Teams.RED.lightened(0.25))
	if killer and killer != player and killer.get("hp") != null:
		var state := "%d PV restants" % killer.hp if killer.alive else "éliminé depuis"
		c.draw_string(font, Vector2(x + 30, y + 40), "%s  ·  %s" % [killer.data.display_name, state], HORIZONTAL_ALIGNMENT_RIGHT,
			w - 60, 16, Color(1, 1, 1, 0.75))
	var final_src: String = recap.get("final_source", "")
	if final_src != "":
		var fatal := "Coup fatal : " + final_src
		var col := Color(1, 1, 1, 0.9)
		if recap.get("final_headshot", false):
			fatal += "   ◎ tir à la tête"
			col = Color(1.0, 0.55, 0.15)
		c.draw_string(font, Vector2(x + 30, y + 68), fatal, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
	c.draw_string(font, Vector2(x + 30, y + 98), "DÉGÂTS REÇUS  ·  10 DERNIÈRES SECONDES", HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
		Color(1, 1, 1, 0.5))
	c.draw_string(font, Vector2(x + 30, y + 98), "TOTAL %d" % int(recap.get("total", 0)), HORIZONTAL_ALIGNMENT_RIGHT, w - 60, 13,
		Color(1, 1, 1, 0.5))
	var max_total := 1.0
	for l in lines:
		max_total = maxf(max_total, l.total)
	for i in shown:
		var l: Dictionary = lines[i]
		var ry := y + 112.0 + i * row_h
		var who: Node = l.attacker if is_instance_valid(l.attacker) else null
		var name: String = who.display_name if who else "Zone ennemie"
		var col := Teams.RED.lightened(0.3) if who == killer else Color(1, 1, 1, 0.9)
		c.draw_string(font, Vector2(x + 30, ry + 18), name, HORIZONTAL_ALIGNMENT_LEFT, 150, 18, col)
		var bar_x := x + 190
		var bar_w: float = 300.0 * l.total / max_total
		c.draw_rect(Rect2(bar_x, ry + 6, 300, 14), Color(1, 1, 1, 0.08))
		c.draw_rect(Rect2(bar_x, ry + 6, bar_w, 14), Teams.RED if who == killer else Teams.RED.darkened(0.35))
		c.draw_string(font, Vector2(bar_x + 312, ry + 19), str(l.total), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
		if l.heads > 0:
			c.draw_string(font, Vector2(bar_x + 376, ry + 19), "◎×%d" % l.heads, HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
				Color(1.0, 0.55, 0.15))
		# Détail par source, sous la barre
		var parts := []
		var srcs: Dictionary = l.sources
		var keys := srcs.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return srcs[a] > srcs[b])
		for k in keys:
			parts.append("%s %d" % [k, srcs[k]])
		c.draw_string(font, Vector2(bar_x, ry + 38), "  ·  ".join(parts), HORIZONTAL_ALIGNMENT_LEFT, 410, 13, Color(1, 1, 1, 0.6))
	return y


func _big_number(c: Control, font: Font, p: Vector2, seconds: float) -> void:
	var n := maxi(1, ceili(seconds))
	var frac := seconds - floorf(seconds) if seconds > 0.0 else 0.0
	var pop := 1.0 + 0.25 * smoothstep(0.75, 1.0, frac)
	var size := int(96 * pop)
	var color := Color(1.0, 0.8, 0.0) if n <= 3 else Color.WHITE
	c.draw_circle(p, 64, Color(0, 0, 0, 0.45))
	c.draw_arc(p, 64, 0, TAU, 48, Color(color, 0.8), 3, true)
	# Chiffre centré dans le cercle (hauteur des chiffres ≈ 0,7 × la taille de police)
	_text_centered(c, font, p + Vector2(0, size * 0.36), str(n), size, color)


## Rappel de la commande de changement de héros (au doigt, le bouton est déjà à l'écran).
func _hero_hint() -> String:
	return Controls.hint("Croix ↑ : changer de héros", "")


func _panel_text(c: Control, font: Font, p: Vector2, text: String, size: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_parallelogram(c, Rect2(p.x - w * 0.5 - 30, p.y - size * 0.95, w + 60, size * 1.25), Color(0, 0, 0, 0.55), 14)
	_text_centered(c, font, p, text, size, color)


func _text_centered(c: Control, font: Font, p: Vector2, text: String, size: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	c.draw_string_outline(font, Vector2(p.x - w * 0.5, p.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, 0.75))
	c.draw_string(font, Vector2(p.x - w * 0.5, p.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _parallelogram(c: Control, r: Rect2, color: Color, skew: float) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(r.position.x + skew, r.position.y), Vector2(r.end.x, r.position.y),
		Vector2(r.end.x - skew, r.end.y), Vector2(r.position.x, r.end.y)]), color)
