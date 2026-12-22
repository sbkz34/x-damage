extends Node
## Action de la partie : enregistre en continu les 12 dernières secondes (positions, visées, tirs,
## aptitudes), repère la plus belle action, puis la rejoue avec une caméra de cinéma avant les résultats.
## L'enregistrement est léger (30 fois par seconde, quelques nombres par héros). Au rejeu, ce sont les
## vrais héros qui rejouent la scène : leur physique et leur cerveau sont coupés, aucun dégât n'est infligé.

signal finished

const Fx := preload("res://scripts/world/fx.gd")
const Sfx := preload("res://scripts/core/sfx.gd")
const Teams := preload("res://scripts/core/teams.gd")
const BotAim := preload("res://scripts/bots/bot_aim.gd")
const Projectile := preload("res://scripts/weapons/projectile.gd")
const RATE := 1.0 / 30.0
const KEEP := 13.0
const WINDOW := 7.0 ## durée maximale d'une action (s)
const LEAD := 2.6 ## images gardées avant la première élimination
const TAIL := 1.5
const INTRO := 1.7 ## plan de présentation du héros
## Aptitudes relancées pour de vrai pendant le rejeu (les autres sont des déplacements, déjà enregistrés).
const RECAST := [AbilityData.Kind.THROWABLE, AbilityData.Kind.ZONE, AbilityData.Kind.WAVE, AbilityData.Kind.BARRIER, AbilityData.Kind.HOOK]

var heroes: Array = []
var mode: Node
var viewer: Node
var best := {} ## {hero, score, kills, label, frames, events, kill_times}

var _t := 0.0
var _acc := 0.0
var _frames: Array = [] ## [temps, [état par héros]]
var _events: Array = [] ## [temps, type, héros, données]
var _points := {} ## héros -> [[temps, points, élimination ?]]
var _pending := {} ## action à figer dès que la fin est enregistrée
var _playing := false
var _play_t := 0.0
var _start := 0.0
var _end := 0.0
var _frame_i := 0
var _event_i := 0
var _cam: Camera3D
var _cam_yaw := 0.0
var _cam_pitch := -0.1
var _ui: CanvasLayer
var _view: Control
var _hidden: Array = []
var _real := 0.0


func setup(all: Array, the_mode: Node, the_viewer: Node) -> void:
	heroes = all
	mode = the_mode
	viewer = the_viewer
	for h in heroes:
		h.weapon_shot.connect(func() -> void: _event("shot", h, h.weapon.last_aim))
		h.ability_used.connect(func(slot: StringName) -> void: _event("ability", h, slot))
		h.eliminated.connect(_on_kill.bind(h))
		h.heal_confirmed.connect(func(_who: Node, amount: int) -> void: _score(h, amount * 0.22, false))
		h.damage_dealt.connect(func(_who: Node, amount: int) -> void: _score(h, amount * 0.12, false))


func _event(type: String, h: Node, value: Variant) -> void:
	if not _playing:
		_events.append([_t, type, h, value])


func _on_kill(target: Node, h: Node) -> void:
	if not target.has_method("respawn"):
		return
	var points := 100.0
	if h.last_hit_headshot or h.dealing_headshot:
		points += 30.0
	if mode.has_method("on_objective") and mode.on_objective(h):
		points += 20.0
	_event("kill", h, target)
	_score(h, points, true)


## Ajoute des points au héros ; à chaque élimination, compare sa série à la meilleure de la partie.
func _score(h: Node, points: float, kill: bool) -> void:
	if _playing or mode.phase != mode.Phase.PLAYING:
		return
	if not _points.has(h):
		_points[h] = []
	var list: Array = _points[h]
	list.append([_t, points, kill])
	while not list.is_empty() and _t - list[0][0] > WINDOW:
		list.pop_front()
	if not kill:
		return
	var total := 0.0
	var kills := 0
	var first := _t
	for p in list:
		total += p[1]
		if p[2]:
			kills += 1
			first = minf(first, p[0])
	total += 60.0 * (kills - 1) # les séries valent plus que les éliminations isolées
	if h == viewer:
		total *= 1.15 # à valeur égale, on préfère montrer le joueur
	if total > best.get("score", 0.0) and total >= _pending.get("score", 0.0):
		_pending = {hero = h, score = total, kills = kills, from = first - LEAD, to = _t + TAIL, data = h.data}


func _physics_process(delta: float) -> void:
	if _playing or mode == null:
		return
	_t += delta
	_acc += delta
	if _acc >= RATE:
		_acc -= RATE
		_record()
	if not _pending.is_empty() and (_t >= _pending.to or mode.phase == mode.Phase.MATCH_END):
		_freeze()


func _record() -> void:
	var states := []
	for h in heroes:
		states.append([h.global_position, h.rig.yaw if h.rig else h.rotation.y, h.rig.pitch if h.rig else 0.0, h.velocity,
			h.alive, h.is_on_floor(), h.is_guarding(), h.data])
	_frames.append([_t, states])
	while _frames.size() > 0 and _t - _frames[0][0] > KEEP:
		_frames.pop_front()
	while _events.size() > 0 and _t - _events[0][0] > KEEP:
		_events.pop_front()


## Copie l'extrait : les tampons continuent de défiler pour la suite de la partie.
func _freeze() -> void:
	var p := _pending
	_pending = {}
	var inside := func(e: Array) -> bool: return e[0] >= p.from and e[0] <= p.to
	p.frames = _frames.filter(inside)
	p.events = _events.filter(inside)
	p.kill_times = p.events.filter(func(e: Array) -> bool: return e[1] == "kill" and e[2] == p.hero).map(func(e: Array) -> float: return e[0])
	if p.frames.size() > 20:
		best = p


func has_play() -> bool:
	if not _pending.is_empty():
		_freeze()
	return not best.is_empty()


# --- rejeu --------------------------------------------------------------------------------------

func play() -> void:
	_playing = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	for c in get_parent().get_children():
		if c is CanvasLayer and c.visible:
			c.visible = false
			_hidden.append(c)
	for n in [mode, get_parent().get_node_or_null("CameraRig")]:
		if n:
			n.set_process(false)
			n.set_physics_process(false)
			n.set_process_unhandled_input(false)
	_start = best.frames[0][0]
	_end = best.frames[-1][0]
	_play_t = _start
	_frame_i = 0
	_event_i = 0
	for i in heroes.size():
		var h: Node = heroes[i]
		var st: Array = best.frames[0][1][i]
		h.set_physics_process(false)
		h.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		if h.controller:
			h.controller.set_process(false)
			h.controller.set_physics_process(false)
			h.controller.set_process_unhandled_input(false)
			h.controller.set_process_input(false)
		if h.data != st[7]:
			h.change_hero(st[7])
		for a in h.abilities.values():
			if a and a.has_method("cancel"):
				a.cancel()
		h.weapon.set_process(false)
		h.ult_fx.stop()
		h.replaying = true
		h.safe = true # personne ne peut être blessé pendant le rejeu
		h.alive = true
		h.hp = h.data.max_hp
		h.shield = 0.0
		h.rig = BotAim.new(h)
		if h.model:
			h.model.play_dance(false)
			h.model.set_dead(false)
			h.model.visible = true
			h.model.set_outline_color(Teams.SELF_OUTLINE if h == best.hero else Teams.color_for(h.team, viewer.team))
	_apply(0.0)
	_cam = Camera3D.new()
	_cam.far = 400.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)
	_cam.current = true
	_cam_yaw = best.hero.rig.yaw
	_build_ui()
	Sfx.play_2d(self, "point_won", 0.0)


func _input(event: InputEvent) -> void:
	if not _playing or _real < 0.5:
		return
	if (event is InputEventJoypadButton or event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed():
		get_viewport().set_input_as_handled()
		_finish()


func _process(delta: float) -> void:
	if not _playing:
		return
	var real := delta / maxf(Engine.time_scale, 0.01)
	_real += real
	if _real > INTRO:
		_play_t += delta
	# Ralenti sur la dernière élimination (et un peu sur les autres)
	var slow := 1.0
	for i in best.kill_times.size():
		var d: float = _play_t - best.kill_times[i]
		if d > -0.12 and d < 0.28:
			slow = 0.25 if i == best.kill_times.size() - 1 else 0.55
	Engine.time_scale = move_toward(Engine.time_scale, slow, real * 6.0)
	_apply(delta)
	_place_camera(real)
	_view.queue_redraw()
	if _play_t >= _end:
		_finish()


func _apply(delta: float) -> void:
	var frames: Array = best.frames
	while _frame_i < frames.size() - 2 and frames[_frame_i + 1][0] <= _play_t:
		_frame_i += 1
	var a: Array = frames[_frame_i]
	var b: Array = frames[mini(_frame_i + 1, frames.size() - 1)]
	var k := clampf((_play_t - a[0]) / maxf(b[0] - a[0], 0.001), 0.0, 1.0)
	for i in heroes.size():
		var h: Node = heroes[i]
		var s: Array = a[1][i]
		var e: Array = b[1][i]
		var jump: bool = s[0].distance_to(e[0]) > 4.0 # réapparition : pas de glissade à travers la carte
		h.global_position = e[0] if jump else s[0].lerp(e[0], k)
		h.rig.yaw = lerp_angle(s[1], e[1], k)
		h.rig.pitch = lerpf(s[2], e[2], k)
		h.rotation.y = h.rig.yaw
		h.velocity = s[3].lerp(e[3], k) if _real > INTRO else Vector3.ZERO
		h.replay_floor = s[5]
		if h.alive != s[4]:
			h.alive = s[4]
			if h.model:
				h.model.set_dead(not s[4])
			if not s[4]:
				Fx.elimination(h.aim_point(), h.data.color)
				Sfx.play_3d(self, "kill_glass", h.global_position, 0.0, 60.0)
		if h.model:
			h.model.set_guard(s[6])
		if h.alive and h.velocity.length() > 12.0 and delta > 0.0:
			Fx.streak(h.global_position + Vector3.UP * 0.9, h.velocity, h.data.color)
	var events: Array = best.events
	while _event_i < events.size() and events[_event_i][0] <= _play_t:
		_fire(events[_event_i])
		_event_i += 1


func _fire(e: Array) -> void:
	var h: Node = e[2]
	match e[1]:
		"shot":
			var w: Node = h.weapon
			w._play_shot()
			if h.model:
				h.model.play_shot()
			if w.data.kind == WeaponData.Kind.MELEE:
				return
			var from: Vector3 = h.muzzle_position()
			var dir: Vector3 = (e[3] - from).normalized()
			Fx.muzzle(from, dir, w.data.projectile_color, clampf(w.data.damage * maxi(w.data.pellets, 1) / 75.0, 0.12, 1.0))
			if w.data.kind == WeaponData.Kind.HITSCAN:
				w._tracer(from, e[3])
				Fx.body_hit(e[3], -dir, w.data.projectile_color)
			else:
				get_parent().add_child(Projectile.make(from, dir * w.data.projectile_speed, w.data, null))
		"ability":
			h._animate_ability(e[3])
			var ability = h.abilities.get(e[3])
			if ability:
				if ability.data.sound != "":
					Sfx.play_3d(self, ability.data.sound, h.global_position, 0.0, 60.0)
				if e[3] == &"ultimate":
					Sfx.play_ult_voice(h, h.team != viewer.team)
				if ability.data.kind in RECAST:
					ability._on_activate()
				elif ability.data.kind == AbilityData.Kind.LEAP_SLAM:
					Fx.shockwave(h.global_position, 1.5, Color(1.0, 0.8, 0.5))
		"kill":
			Sfx.play_2d(self, "kill_bell", -2.0)


## Caméra : plan de présentation devant le héros, puis poursuite souple par-dessus son épaule, qui se
## rapproche pendant les ralentis.
func _place_camera(real: float) -> void:
	var h: Node3D = best.hero
	var head: Vector3 = h.global_position + Vector3.UP * (h.data.body_height * 0.72)
	if _real < INTRO:
		var k := _real / INTRO
		var a: float = h.rig.yaw + PI + lerpf(-0.7, 0.25, k)
		_cam.fov = 42.0
		_look(head + Basis(Vector3.UP, a) * Vector3(0.0, 0.1, lerpf(3.4, 2.7, k)), head + Basis(Vector3.UP, a) * Vector3(-0.55, 0.0, 0.0), h)
		return
	var near := inverse_lerp(1.0, 0.25, Engine.time_scale)
	_cam_yaw = lerp_angle(_cam_yaw, h.rig.yaw, minf(1.0, real * 6.0))
	_cam_pitch = lerpf(_cam_pitch, clampf(h.rig.pitch, -0.6, 0.5), minf(1.0, real * 5.0))
	var b := Basis.from_euler(Vector3(_cam_pitch, _cam_yaw + near * 0.25, 0.0))
	_cam.fov = lerpf(70.0, 52.0, near)
	_look(head + b * Vector3(0.9, 0.45, lerpf(4.0, 3.1, near)), head + b * Vector3(0.6, 0.25, -8.0), h)


func _look(from: Vector3, at: Vector3, h: Node3D) -> void:
	var head: Vector3 = h.global_position + Vector3.UP * (h.data.body_height * 0.72)
	var q := PhysicsRayQueryParameters3D.create(head, from, 1)
	var hit := _cam.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		from = hit.position + (head - from).normalized() * 0.25
	_cam.look_at_from_position(from, at, Vector3.UP)


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 90
	add_child(_ui)
	_view = Control.new()
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw)
	_ui.add_child(_view)


func _draw() -> void:
	var s := _view.size
	var font := ThemeDB.fallback_font
	var d: HeroData = best.data
	var bar := 66.0 * minf(1.0, _real * 4.0)
	_view.draw_rect(Rect2(0, 0, s.x, bar), Color.BLACK)
	_view.draw_rect(Rect2(0, s.y - bar, s.x, bar), Color.BLACK)
	_view.draw_string(font, Vector2(48, 44), "ACTION DE LA PARTIE", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1.0, 0.8, 0.0, minf(1.0, _real * 3.0)))
	_view.draw_string(font, Vector2(0, s.y - 24), Controls.hint("Appuie sur un bouton pour passer", "Touche l'écran pour passer"), HORIZONTAL_ALIGNMENT_RIGHT, s.x - 48, 16, Color(1, 1, 1, 0.55))
	var who: String = best.hero.display_name
	var label := "%s  ·  %s" % [who.to_upper(), _title()] if who != d.display_name else _title()
	_view.draw_string(font, Vector2(48, s.y - 24), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	if _real < INTRO + 0.35:
		# Carte du héros : elle glisse depuis la gauche, puis repart
		var k := 1.0 - pow(1.0 - clampf(_real / 0.35, 0.0, 1.0), 3.0)
		var out := clampf((_real - INTRO) / 0.35, 0.0, 1.0)
		var x := -700.0 + 700.0 * k - 800.0 * out * out
		var y := s.y * 0.52
		_view.draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + 560, y), Vector2(x + 520, y + 128), Vector2(x, y + 128)]), Color(0.06, 0.04, 0.1, 0.85))
		_view.draw_colored_polygon(PackedVector2Array([Vector2(x + 566, y), Vector2(x + 584, y), Vector2(x + 544, y + 128), Vector2(x + 526, y + 128)]), d.color)
		_view.draw_string(font, Vector2(x + 56, y + 66), d.display_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 58, d.color.lightened(0.3))
		_view.draw_string(font, Vector2(x + 58, y + 102), _title(), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)


func _title() -> String:
	return ["ÉLIMINATION DÉCISIVE", "DOUBLÉ", "TRIPLÉ", "QUADRUPLÉ", "MASSACRE"][clampi(best.kills - 1, 0, 4)]


func _finish() -> void:
	if not _playing:
		return
	_playing = false
	Engine.time_scale = 1.0
	set_process(false)
	for c in _hidden:
		if is_instance_valid(c):
			c.visible = true
	_ui.queue_free()
	finished.emit()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
