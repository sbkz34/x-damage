extends Node3D
## Scène de jeu. Deux modes, choisis dans le menu principal :
## - « training » : arène grise, mannequins d'entraînement ;
## - « match » : 4v4 en Point de contrôle, le joueur et 3 bots alliés contre 4 bots.

const Palette := preload("res://scripts/core/palette.gd")
const Arena := preload("res://scripts/world/arena.gd")
const FeteForaine := preload("res://scripts/world/maps/fete_foraine.gd")
const PointMarker := preload("res://scripts/world/point_marker.gd")
const Hero := preload("res://scripts/player/hero.gd")
const CameraRig := preload("res://scripts/player/camera_rig.gd")
const TargetDummy := preload("res://scripts/world/target_dummy.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const PerfOverlay := preload("res://scripts/ui/perf_overlay.gd")
const OptionsMenu := preload("res://scripts/ui/options_menu.gd")
const PlayerInput := preload("res://scripts/player/player_input.gd")
const BotBrain := preload("res://scripts/bots/bot_brain.gd")
const ControlPointMode := preload("res://scripts/modes/control_point_mode.gd")
const ModeHud := preload("res://scripts/ui/mode_hud.gd")
const Teams := preload("res://scripts/core/teams.gd")
const Warmup := preload("res://scripts/core/warmup.gd")

var hero: Hero ## héros du joueur
var rig: CameraRig
var mode: ControlPointMode ## mode « match » uniquement
var heroes: Array[Node] = []
var _sun: DirectionalLight3D
var _env: Environment


func _ready() -> void:
	_setup_environment()
	var arena := Node3D.new()
	arena.name = "Arena"
	add_child(arena)
	if Game.mode == "match":
		FeteForaine.build(arena)
		FeteForaine.setup_environment(_env, _sun)
	else:
		Arena.build(arena)

	Game.player_team = 0
	hero = _make_hero(0, "Toi", Game.player_hero)
	hero.name = "Hero"
	hero.position = Vector3(0, 0, 20)
	add_child(hero)
	rig = CameraRig.new()
	rig.name = "CameraRig"
	rig.target = hero
	add_child(rig)
	hero.rig = rig

	if Game.mode == "match":
		_bake_navigation(arena)
		_setup_match()
	else:
		_add_dummy(Vector3(-3, 0, 0), 0.0)
		_add_dummy(Vector3(3, 0, 0), 0.0)
		_add_dummy(Vector3(0, 0, -6), 3.5) # mannequin mobile, pour le suivi de cible
		_add_dummy(Vector3(-18, 2.5, -15), 0.0) # sur la plateforme
		_add_dummy(Vector3(12, 0, 16), 2.0)

	var hud := Hud.new()
	hud.hero = hero
	add_child(hud)
	add_child(PerfOverlay.new())
	add_child(OptionsMenu.new())

	Settings.changed.connect(_on_settings_changed)
	_on_settings_changed()

	var warmup := Warmup.new()
	warmup.camera = rig.camera
	add_child(warmup)


func _make_hero(team: int, display_name: String, hero_id: String) -> Hero:
	var h := Hero.new()
	h.data = load("res://heroes/%s.tres" % hero_id)
	h.team = team
	h.display_name = display_name
	return h


func _setup_match() -> void:
	mode = ControlPointMode.new()
	mode.name = "Mode"
	heroes.append(hero)
	# Composition de chaque équipe : 1 tank, 2 DPS, 1 soutien (le joueur prend une des places).
	var composition := ["brikk", "zip", "zip", "doc_fizz"]
	for team in 2:
		var picks := composition.duplicate()
		if team == hero.team:
			picks.erase(Game.player_hero)
		var used := {}
		for id in picks:
			used[id] = used.get(id, 0) + 1
			var d: HeroData = load("res://heroes/%s.tres" % id)
			var n: String = d.display_name + ("" if used[id] == 1 else " %d" % used[id])
			var bot := _make_hero(team, n, id)
			var brain := BotBrain.new()
			brain.setup(bot, mode, Settings.bot_difficulty)
			add_child(bot)
			heroes.append(bot)
	for h in heroes:
		if h.model:
			h.model.set_outline_color(Teams.SELF_OUTLINE if h == hero else Teams.color_for(h.team, hero.team))
	mode.setup(heroes)
	mode.spawn_z = FeteForaine.SPAWN_Z
	add_child(mode)
	var marker := PointMarker.new()
	marker.mode = mode
	marker.viewer_team = hero.team
	marker.radius = ControlPointMode.RADIUS
	marker.position = ControlPointMode.POINT + Vector3(0, FeteForaine.DECK_Y + 0.03, 0)
	add_child(marker)
	var mode_hud := ModeHud.new()
	mode_hud.mode = mode
	mode_hud.player = hero
	add_child(mode_hud)


## Maillage de navigation des bots, calculé au lancement à partir des collisions du décor.
func _bake_navigation(arena: Node3D) -> void:
	var nav := NavigationMesh.new()
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = 1
	nav.agent_radius = 0.5
	nav.agent_height = 2.0
	nav.agent_max_climb = 0.25
	nav.agent_max_slope = 40.0
	nav.cell_size = 0.25
	nav.cell_height = 0.25
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, source, arena)
	NavigationServer3D.bake_from_source_geometry_data(nav, source)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nav
	add_child(region)


func _unhandled_input(event: InputEvent) -> void:
	# Tests sur PC : la souris est capturée au premier clic.
	if event is InputEventMouseButton and event.pressed and not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_settings_changed() -> void:
	_sun.shadow_enabled = Settings.shadows


func _add_dummy(pos: Vector3, strafe: float) -> void:
	var dummy := TargetDummy.new()
	dummy.position = pos
	dummy.strafe_amplitude = strafe
	add_child(dummy)


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.72, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.95)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_env = env
	add_child(world_env)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-55, -35, 0)
	_sun.light_energy = 1.1
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 40.0
	add_child(_sun)
