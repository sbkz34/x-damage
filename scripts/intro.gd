extends Node3D
## Intro cinématique (au lancement du jeu, passable d'une touche ou d'un appui sur l'écran).
## Calée sur la musique « intro_theme » (96 BPM, une mesure = 2,5 s) :
## - 0 → 5 s : survol de la fête foraine au crépuscule, fondu depuis le noir ;
## - 5 → 22,5 s : un plan par héros (2,5 s chacun) : il lance son ultime (lueur, particules, réplique),
##   la caméra tourne lentement autour de lui, carton avec son nom, son rôle et sa devise ;
## - 22,5 → 30,6 s : plan d'ensemble qui recule et s'élève, tous les ultimes à la fois sur la montée ;
## - 30,6 s : frappe du titre « X DAMAGE » (éclair blanc, secousse), puis fondu vers le menu.

const FeteForaine := preload("res://scripts/world/maps/fete_foraine.gd")
const HeroScript := preload("res://scripts/player/hero.gd")
const Teams := preload("res://scripts/core/teams.gd")
const Sfx := preload("res://scripts/core/sfx.gd")

const MUSIC := "res://assets/music/intro_theme.ogg"
const ORDER := ["brikk", "zip", "doc_fizz", "gong", "bulle", "bosco", "mira"]
const SHOT := 2.5
const FIRST_SHOT := 5.0
const GROUP := 22.5
const TITLE := 30.62
const END := 35.0
const ROLES := ["TANK", "DÉGÂTS", "SOUTIEN"]

class Idle extends Node:
	func get_move() -> Vector2: return Vector2.ZERO
	func is_fire_held() -> bool: return false

var _heroes: Array = []
var _cam: Camera3D
var _t := 0.0
var _shot := -1
var _group_ult := false
var _title_done := false
var _leaving := false
var _skip_ready := 0.4
var _shake := 0.0
var _ui: CanvasLayer
var _black: ColorRect
var _flash: ColorRect
var _card: Control
var _card_name: Label
var _card_role: Label
var _card_tag: Label
var _card_bar: ColorRect
var _title: Label
var _subtitle: Label
var _center := Vector3.ZERO


func _ready() -> void:
	if not Settings.intro_on_launch and not Game.force_intro:
		_go_menu.call_deferred()
		return
	Game.force_intro = false
	var arena := Node3D.new()
	arena.name = "Arena"
	add_child(arena)
	FeteForaine.build(arena)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	add_child(env)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	FeteForaine.setup_environment(env.environment, sun)
	# Crépuscule : lumière plus chaude et plus basse, ambiance plus sombre
	sun.light_color = Color(1.0, 0.72, 0.5)
	sun.light_energy = 0.95
	sun.rotation_degrees = Vector3(-24, 60, 0)
	env.environment.ambient_light_energy *= 0.8
	env.environment.glow_enabled = true
	env.environment.glow_intensity = 0.6
	env.environment.glow_bloom = 0.08
	_cam = Camera3D.new()
	_cam.fov = 55.0
	_cam.far = 400.0
	add_child(_cam)
	_cam.current = true
	_build_ui()
	_place_heroes.call_deferred()
	Music.play(MUSIC, false, 0.0)


## Place les héros en arc de cercle devant le manège, sur des emplacements dégagés.
func _place_heroes() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.6
	capsule.height = 1.8
	q.shape = capsule
	q.collision_mask = 1
	var spots: Array[Vector3] = []
	for radius in [7.0, 8.2, 9.4, 10.6]:
		for k in 29:
			var a := deg_to_rad(-70.0 + k * (140.0 / 28.0))
			var p := Vector3(sin(a) * radius, 0.0, cos(a) * radius) # côté +z (vers la base bleue)
			var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 6.0, p + Vector3.DOWN * 2.0)
			down.collision_mask = 1
			var hit: Dictionary = space.intersect_ray(down)
			if hit.is_empty() or hit.normal.y < 0.9:
				continue
			p.y = hit.position.y
			q.transform = Transform3D(Basis(), p + Vector3.UP * 1.0)
			if not space.intersect_shape(q, 1).is_empty():
				continue
			if spots.any(func(o: Vector3) -> bool: return o.distance_to(p) < 2.9):
				continue
			spots.append(p)
	# Les sept emplacements les plus proches de l'axe, triés de gauche à droite
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return absf(a.x) + a.z * 0.15 < absf(b.x) + b.z * 0.15)
	spots = spots.slice(0, ORDER.size())
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	while spots.size() < ORDER.size():
		spots.append(Vector3(-6.0 + spots.size() * 2.0, 0.0, 9.0))
	var lineup := ORDER.duplicate()
	# Ordre sur scène : tanks au centre, soutiens sur les côtés
	var stage_order := ["bulle", "zip", "brikk", "bosco", "gong", "mira", "doc_fizz"]
	for i in stage_order.size():
		var h = HeroScript.new()
		h.data = load("res://heroes/%s.tres" % stage_order[i])
		var c := Idle.new()
		h.controller = c
		h.add_child(c)
		h.team = 0
		add_child(h)
		h.global_position = spots[i] + Vector3.UP * 0.05
		_heroes.append(h)
	_center = Vector3.ZERO
	for h in _heroes:
		_center += h.global_position
	_center /= _heroes.size()
	for h in _heroes:
		h.model.set_outline_color(Teams.SELF_OUTLINE)
	_heroes.sort_custom(func(a, b) -> bool: return lineup.find(_id(a)) < lineup.find(_id(b)))


func _id(h: Node) -> String:
	return h.data.resource_path.get_file().get_basename()


func _process(delta: float) -> void:
	if _leaving:
		return
	var mt := Music.position()
	_t = mt if mt >= 0.0 else _t + delta
	_skip_ready = maxf(0.0, _skip_ready - delta)
	for h in _heroes:
		# Tous face à la caméra du plan d'ensemble (vers +z)
		var to: Vector3 = Vector3(_center.x, 0.0, _center.z + 20.0) - h.global_position
		h.rotation.y = atan2(-to.x, -to.z)
	_update_camera(delta)
	_update_ui()
	if _t >= END:
		_go_menu()


func _update_camera(delta: float) -> void:
	var t := _t
	var pos: Vector3
	var look: Vector3
	if t < FIRST_SHOT:
		# Survol : de loin et de haut vers le manège
		_cam.fov = 55.0
		var k := smoothstep(0.0, FIRST_SHOT, t)
		pos = Vector3(-38, 30, 70).lerp(Vector3(-6, 6.5, 26), k)
		look = Vector3(0, 3.0 - k * 1.5, 0)
	elif t < GROUP and not _heroes.is_empty():
		var i := clampi(int((t - FIRST_SHOT) / SHOT), 0, _heroes.size() - 1)
		var local := (t - FIRST_SHOT) - i * SHOT
		var h: Node3D = _heroes[i]
		if i != _shot:
			_shot = i
			_start_hero_shot(h)
		var fwd: Vector3 = h.global_transform.basis.z * -1.0
		fwd = Vector3(fwd.x, 0, fwd.z).normalized()
		var side := Vector3(-fwd.z, 0, fwd.x)
		var a := lerpf(-0.35, 0.25, local / SHOT) * (1.0 if i % 2 == 0 else -1.0)
		var dist: float = lerpf(4.2, 3.5, local / SHOT) * h.data.model_scale
		var dir := (fwd * cos(a) + side * sin(a)).normalized()
		pos = h.global_position + dir * dist + Vector3.UP * (1.1 + 0.12 * sin(local))
		look = h.global_position + Vector3.UP * (h.data.body_height * 0.58)
		# Le héros sur le tiers droit de l'image (le carton est à gauche)
		var view := (look - pos).normalized()
		look -= view.cross(Vector3.UP).normalized() * 0.75
		_cam.fov = 36.0
	else:
		# Plan d'ensemble : recul et élévation, puis titre
		var k := clampf((t - GROUP) / (TITLE - GROUP), 0.0, 1.0)
		var e := k * k * (3.0 - 2.0 * k)
		_cam.fov = lerpf(40.0, 58.0, e)
		pos = _center + Vector3(0, 1.4 + e * 3.2, 6.5 + e * 4.0)
		look = _center + Vector3(0, 1.3 + e * 0.6, -e * 1.0)
		if not _group_ult and t >= TITLE - 1.6:
			_group_ult = true
			for h in _heroes:
				h.ult_fx.start(END - t)
				h.model.play_power()
		if not _title_done and t >= TITLE:
			_title_done = true
			_shake = 0.5
			_flash.color.a = 1.0
	_shake = maxf(0.0, _shake - delta)
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.5
	_cam.global_position = _cam.global_position.lerp(pos, 1.0 if _cam.global_position == Vector3.ZERO else minf(1.0, delta * 10.0))
	_cam.look_at(look + jitter)


func _start_hero_shot(h: Node3D) -> void:
	h.ult_fx.start(SHOT - 0.2, false)
	h.model.play_power()
	Sfx.play_ult_voice(h, false)
	_card_name.text = h.data.display_name.to_upper()
	_card_role.text = ROLES[clampi(h.data.role, 0, 2)]
	_card_tag.text = h.data.description
	_card_bar.color = h.data.color
	_card.modulate.a = 0.0
	_card.position.x = -60.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_card, "modulate:a", 1.0, 0.25)
	tw.tween_property(_card, "position:x", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _update_ui() -> void:
	var t := _t
	_black.color.a = clampf(1.0 - t / 1.2, 0.0, 1.0) + clampf((t - (END - 0.8)) / 0.8, 0.0, 1.0)
	_card.visible = t >= FIRST_SHOT and t < GROUP - 0.05
	if _card.visible:
		var local := fmod(t - FIRST_SHOT, SHOT)
		if local > SHOT - 0.25:
			_card.modulate.a = (SHOT - local) / 0.25
	_flash.color.a = maxf(0.0, _flash.color.a - get_process_delta_time() * 1.6)
	var title_on := t >= TITLE
	_title.visible = title_on
	_subtitle.visible = title_on
	if title_on:
		var k := clampf((t - TITLE) / 0.25, 0.0, 1.0)
		_title.scale = Vector2.ONE * lerpf(2.4, 1.0, k * k * (3.0 - 2.0 * k))
		_title.pivot_offset = _title.size * 0.5
		_subtitle.modulate.a = clampf((t - TITLE - 0.5) / 0.6, 0.0, 1.0)


func _input(event: InputEvent) -> void:
	if _leaving or _skip_ready > 0.0:
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventJoypadButton and event.pressed) \
		or (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed)
	if pressed:
		get_viewport().set_input_as_handled()
		_go_menu()


func _go_menu() -> void:
	if _leaving:
		return
	_leaving = true
	Music.stop(0.5)
	get_tree().change_scene_to_file(Game.MENU_SCENE)


# ---------------------------------------------------------------- interface
func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	# Bandes cinéma
	for top in [true, false]:
		var band := ColorRect.new()
		band.color = Color.BLACK
		band.anchor_right = 1.0
		band.anchor_top = 0.0 if top else 1.0
		band.anchor_bottom = 0.0 if top else 1.0
		band.offset_top = 0.0 if top else -62.0
		band.offset_bottom = 62.0 if top else 0.0
		root.add_child(band)
	# Carton du héros, en bas à gauche
	var holder := Control.new()
	holder.anchor_top = 1.0
	holder.anchor_bottom = 1.0
	holder.offset_left = 70.0
	holder.offset_top = -250.0
	root.add_child(holder)
	_card = Control.new()
	holder.add_child(_card)
	_card_bar = ColorRect.new()
	_card_bar.size = Vector2(10, 128)
	_card.add_child(_card_bar)
	_card_role = _label(26, Color(1, 1, 1, 0.85))
	_card_role.position = Vector2(28, -4)
	_card.add_child(_card_role)
	_card_name = _label(76, Color.WHITE)
	_card_name.position = Vector2(24, 20)
	_card.add_child(_card_name)
	_card_tag = _label(22, Color(1, 1, 1, 0.9))
	_card_tag.position = Vector2(28, 112)
	_card_tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_tag.custom_minimum_size = Vector2(620, 0)
	_card.add_child(_card_tag)
	# Titre
	_title = _label(150, Color.WHITE)
	_title.text = "X DAMAGE"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_preset(Control.PRESET_CENTER)
	_title.offset_left = -600
	_title.offset_right = 600
	_title.offset_top = -120
	_title.offset_bottom = 60
	_title.add_theme_color_override("font_outline_color", Color(0.95, 0.15, 0.3))
	_title.add_theme_constant_override("outline_size", 22)
	_title.visible = false
	root.add_child(_title)
	_subtitle = _label(30, Color(1, 0.9, 0.5))
	_subtitle.text = "HERO SHOOTER  ·  4 CONTRE 4"
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.set_anchors_preset(Control.PRESET_CENTER)
	_subtitle.offset_left = -600
	_subtitle.offset_right = 600
	_subtitle.offset_top = 70
	_subtitle.offset_bottom = 120
	_subtitle.visible = false
	root.add_child(_subtitle)
	# Indication pour passer
	var skip := _label(18, Color(1, 1, 1, 0.6))
	skip.text = "Appuyez sur une touche ou touchez l'écran pour passer"
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.anchor_top = 1.0
	skip.anchor_bottom = 1.0
	skip.offset_left = -560
	skip.offset_right = -24
	skip.offset_top = -48
	skip.offset_bottom = -20
	skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(skip)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)
	_black = ColorRect.new()
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.color = Color(0, 0, 0, 1)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_black)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", maxi(6, size / 8))
	return l
