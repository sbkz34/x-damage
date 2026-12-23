extends Node3D
## Scène de jeu. Deux modes, choisis dans le menu principal :
## - « training » : arène grise, mannequins d'entraînement ;
## - « match » : 4v4, le joueur et 3 bots alliés contre 4 bots, en Point de contrôle (Fête foraine)
##   ou en Convoi (Port des Mouettes), selon Game.match_mode.

const Palette := preload("res://scripts/core/palette.gd")
const Arena := preload("res://scripts/world/arena.gd")
const FeteForaine := preload("res://scripts/world/maps/fete_foraine.gd")
const PortMouettes := preload("res://scripts/world/maps/port_mouettes.gd")
const ConvoyMode := preload("res://scripts/modes/convoy_mode.gd")
const ConvoyPayload := preload("res://scripts/world/convoy_payload.gd")
const PointMarker := preload("res://scripts/world/point_marker.gd")
const Hero := preload("res://scripts/player/hero.gd")
const CameraRig := preload("res://scripts/player/camera_rig.gd")
const TargetDummy := preload("res://scripts/world/target_dummy.gd")
const Fx := preload("res://scripts/world/fx.gd")
const TeamUps := preload("res://scripts/core/team_ups.gd")
const Ambience := preload("res://scripts/world/ambience.gd")
const MatchMusic := preload("res://scripts/core/match_music.gd")
const Barks := preload("res://scripts/core/barks.gd")
const TeamUpIntro := preload("res://scripts/ui/team_up_intro.gd")
const Replay := preload("res://scripts/core/replay.gd")
const ResolutionGovernor := preload("res://scripts/core/resolution_governor.gd")
const Quality := preload("res://scripts/core/quality.gd")
const WorldLight := preload("res://scripts/world/world_light.gd")
const HealthPack := preload("res://scripts/world/health_pack.gd")
const MatchTracker := preload("res://scripts/core/match_tracker.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const PerfOverlay := preload("res://scripts/ui/perf_overlay.gd")
const OptionsMenu := preload("res://scripts/ui/options_menu.gd")
const PlayerInput := preload("res://scripts/player/player_input.gd")
const BotBrain := preload("res://scripts/bots/bot_brain.gd")
const ControlPointMode := preload("res://scripts/modes/control_point_mode.gd")
const ModeHud := preload("res://scripts/ui/mode_hud.gd")
const Teams := preload("res://scripts/core/teams.gd")
const Warmup := preload("res://scripts/core/warmup.gd")
const TouchControls := preload("res://scripts/ui/touch_controls.gd")
const HeroChanger := preload("res://scripts/ui/hero_changer.gd")
const SpawnGates := preload("res://scripts/world/spawn_gates.gd")
const Announcer := preload("res://scripts/ui/announcer.gd")
const MatchStats := preload("res://scripts/modes/match_stats.gd")
const Scoreboard := preload("res://scripts/ui/scoreboard.gd")

var hero: Hero ## héros du joueur
var rig: CameraRig
var mode: ControlPointMode ## mode « match » uniquement
var heroes: Array[Node] = []
var _sun: DirectionalLight3D
var _env: Environment
var hero_changer: HeroChanger
var team_ups: Node ## combos d'équipe
var replay: Node ## action de la partie
var stats: Node ## statistiques de la partie (null à l'entraînement)
var scoreboard: CanvasLayer
var payload: Node3D ## convoi (mode Convoi uniquement)
var map ## script de la carte jouée (FeteForaine ou PortMouettes)


func _ready() -> void:
	_setup_environment()
	add_child(Fx.new())
	add_child(ResolutionGovernor.new())
	var arena := Node3D.new()
	arena.name = "Arena"
	add_child(arena)
	if Game.mode == "match":
		map = PortMouettes if Game.match_mode == "convoy" else FeteForaine
		map.build(arena)
		map.setup_environment(_env, _sun)
	else:
		Arena.build(arena)
		WorldLight.setup_environment(_env, _sun)
	var ambience := Ambience.new()
	ambience.name = "Ambience"
	ambience.map_id = "arena" if Game.mode != "match" else ("port" if Game.match_mode == "convoy" else "fete")
	add_child(ambience)

	Game.player_team = 0
	hero = _make_hero(0, "Toi", Game.player_hero)
	hero.profile_skin = true
	hero.name = "Hero"
	hero.add_to_group("local_hero")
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
		_add_health_packs(map.health_packs())
	else:
		_add_dummy(Vector3(-3, 0, 0), 0.0)
		_add_dummy(Vector3(3, 0, 0), 0.0)
		_add_dummy(Vector3(0, 0, -6), 3.5) # mannequin mobile, pour le suivi de cible
		_add_dummy(Vector3(-18, 2.5, -15), 0.0) # sur la plateforme
		_add_dummy(Vector3(12, 0, 16), 2.0)
		_add_health_packs([[Vector3(-5, 0, 15), false], [Vector3(5, 0, 15), true]])

	var hud := Hud.new()
	hud.hero = hero
	add_child(hud)
	hero_changer = HeroChanger.new()
	hero_changer.hero = hero
	hero_changer.mode = mode
	add_child(hero_changer)
	var touch := TouchControls.new()
	touch.hero = hero
	touch.rig = rig
	touch.hud = hud
	touch.mode = mode
	touch.can_change_hero = hero_changer.can_change
	touch.scoreboard = scoreboard
	touch.hero_change_requested.connect(hero_changer.open)
	add_child(touch)
	var intro := find_child("TeamUpIntro", true, false)
	if intro:
		intro.touch = touch
	hero.hero_changed.connect(func() -> void:
		if hero.model:
			hero.model.set_outline_color(Teams.SELF_OUTLINE))
	add_child(PerfOverlay.new())
	var options := OptionsMenu.new()
	options.in_game = true
	add_child(options)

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
	if Game.match_mode == "convoy":
		mode = ConvoyMode.new()
		mode.set_path(PortMouettes.convoy_path(), PortMouettes.CHECKPOINTS)
	else:
		mode = ControlPointMode.new()
		mode.bot_posts = [FeteForaine.bot_posts(0), FeteForaine.bot_posts(1)]
	mode.name = "Mode"
	heroes.append(hero)
	# Composition de chaque équipe : 1 tank (Brikk ou Bosco), 2 DPS (parmi Zip, Gong et Mira), 1 soutien
	# (Doc Fizz ou Bulle) ; tank et soutien tirés au sort, un de chaque côté. Le joueur prend la place
	# d'un héros de son rôle.
	var tanks := ["brikk", "bosco"]
	tanks.shuffle()
	var supports := ["doc_fizz", "bulle"]
	supports.shuffle()
	for team in 2:
		var dps := ["zip", "gong", "mira"]
		# Parmi trois tirages, on garde celui qui forme le plus de combos d'équipe
		var mates: Array = [tanks[team], supports[team]] + ([Game.player_hero] if team == hero.team else [])
		var most := -1
		for attempt in 3:
			var draw := ["zip", "gong", "mira"]
			draw.shuffle()
			var n_combos := TeamUps.in_team(mates + draw.slice(0, 2)).size()
			if n_combos > most:
				most = n_combos
				dps = draw
		var picks: Array = [tanks[team], dps[0], dps[1], supports[team]]
		if team == hero.team:
			if picks.has(Game.player_hero):
				picks.erase(Game.player_hero)
			else:
				var role: int = hero.data.role
				for id in picks:
					if load("res://heroes/%s.tres" % id).role == role:
						picks.erase(id)
						break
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
	team_ups = TeamUps.new()
	team_ups.name = "TeamUps"
	add_child(team_ups)
	replay = Replay.new()
	replay.name = "Replay"
	add_child(replay)
	mode.spawn_z = map.SPAWN_Z
	mode.safe_zones = [map.safe_zone(0), map.safe_zone(1)]
	add_child(mode)
	# Fin de partie : l'équipe gagnante danse
	mode.match_over.connect(func(winner: int) -> void:
		for h in heroes:
			if h.team == winner and h.alive and h.model:
				h.model.play_dance())
	stats = MatchStats.new()
	stats.setup(mode)
	mode.add_child(stats)
	# Progression : suivi du joueur (les packs de santé sont posés juste après, d'où le différé)
	var tracker := MatchTracker.new()
	tracker.name = "MatchTracker"
	add_child(tracker)
	tracker.setup.call_deferred(hero, mode, stats)
	scoreboard = Scoreboard.new()
	scoreboard.stats = stats
	scoreboard.mode = mode
	scoreboard.viewer = hero
	add_child(scoreboard)
	var announcer := Announcer.new()
	announcer.mode = mode
	announcer.team = hero.team
	announcer.name = "Announcer"
	add_child(announcer)
	var barks := Barks.new()
	barks.name = "Barks"
	add_child(barks)
	barks.setup(heroes, hero, announcer)
	var match_music := MatchMusic.new()
	match_music.name = "MatchMusic"
	match_music.mode = mode
	add_child(match_music)
	var gates := SpawnGates.new()
	gates.mode = mode
	gates.viewer_team = hero.team
	gates.front_z = map.SPAWN_FRONT_Z
	gates.openings = map.SPAWN_OPENINGS
	add_child(gates)
	if mode.kind == "convoy":
		payload = ConvoyPayload.new()
		payload.name = "Convoi"
		payload.mode = mode
		payload.viewer_team = hero.team
		add_child(payload) # hors de « Arena » : pas pris dans le maillage de navigation
	else:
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
	team_ups.activated.connect(mode_hud.show_combo)
	team_ups.setup(heroes)
	replay.setup(heroes, mode, hero)
	var intro := TeamUpIntro.new()
	intro.name = "TeamUpIntro"
	intro.mode = mode
	intro.player = hero
	intro.team_ups = team_ups
	intro.announcer = announcer
	mode_hud.add_child(intro)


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
	Quality.setup_environment(_env)
	get_viewport().msaa_3d = Quality.msaa()
	WorldLight.refresh_quality()


## Packs de santé de la carte : liste de [position, grand ?].
func _add_health_packs(list: Array) -> void:
	for entry in list:
		var pack := HealthPack.new()
		pack.big = entry[1]
		pack.position = entry[0]
		add_child(pack)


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
