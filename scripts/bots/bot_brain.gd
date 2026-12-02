extends Node
## Cerveau d'un bot. Il pilote son héros exactement comme une manette : get_move(), is_fire_held()
## et appuis via hero.press(). Les règles du jeu sont donc les mêmes pour les bots et le joueur.
## Visée « humaine » : temps de réaction, vitesse de rotation limitée, erreur qui varie.

const Teams := preload("res://scripts/core/teams.gd")
const BotAim := preload("res://scripts/bots/bot_aim.gd")

const THINK_INTERVAL := 0.1
const VIEW_RANGE := 45.0
## Par difficulté : facile, normal, difficile.
const PROFILES := [
	{reaction = 0.45, turn = 200.0, error = 5.0, fire_cone = 7.0, abilities = 0.35},
	{reaction = 0.28, turn = 320.0, error = 2.8, fire_cone = 5.0, abilities = 0.6},
	{reaction = 0.16, turn = 480.0, error = 1.4, fire_cone = 3.5, abilities = 0.9},
]

var hero: Node
var mode: Node ## mode de jeu : fournit bot_goal(hero)
var profile: Dictionary
var aim: BotAim
var agent: NavigationAgent3D
var target: Node3D = null

var _move := Vector2.ZERO
var _fire := false
var _seen_since := 0.0
var _think_t := 0.0
var _goal := Vector3.ZERO
var _strafe := 1.0
var _strafe_t := 0.0
var _noise := Vector2.ZERO
var _noise_t := 0.0
var _stuck_t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(owner_hero: Node, game_mode: Node, difficulty: int) -> void:
	hero = owner_hero
	mode = game_mode
	profile = PROFILES[clampi(difficulty, 0, PROFILES.size() - 1)]
	aim = BotAim.new(owner_hero)
	hero.rig = aim
	hero.controller = self
	_rng.randomize()
	# Créés avant l'entrée du héros dans l'arbre (sinon ajout impossible pendant son initialisation).
	agent = NavigationAgent3D.new()
	agent.radius = 0.45
	agent.height = 1.8
	agent.path_desired_distance = 0.7
	agent.target_desired_distance = 0.9
	agent.avoidance_enabled = false
	hero.add_child(agent)
	hero.add_child(self)


func get_move() -> Vector2:
	return _move


func is_fire_held() -> bool:
	return _fire


func _physics_process(delta: float) -> void:
	if not hero.alive:
		_move = Vector2.ZERO
		_fire = false
		target = null
		return
	_think_t -= delta
	if _think_t <= 0.0:
		_think_t = THINK_INTERVAL + _rng.randf() * 0.03
		_think()
	_update_aim(delta)
	_update_move(delta)
	_update_fire()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _think() -> void:
	# Cible : l'ennemi visible le plus proche (préférence pour la cible actuelle).
	var best: Node3D = null
	var best_score := INF
	for h in get_tree().get_nodes_in_group("heroes"):
		if h == hero or not h.alive or not Teams.are_enemies(hero, h):
			continue
		var d: float = hero.global_position.distance_to(h.global_position)
		if d > VIEW_RANGE or not _visible(h):
			continue
		var score := d * (0.7 if h == target else 1.0)
		if score < best_score:
			best_score = score
			best = h
	if best != target:
		target = best
		_seen_since = _now()

	_goal = mode.bot_goal(hero) if mode else hero.global_position
	agent.target_position = _goal

	_strafe_t -= THINK_INTERVAL
	if _strafe_t <= 0.0:
		_strafe_t = _rng.randf_range(0.5, 1.2)
		_strafe = -_strafe if _rng.randf() < 0.7 else _strafe

	if target == null and hero.weapon.ammo < hero.weapon.data.magazine * 0.5:
		hero.press(&"reload")
	if _rng.randf() < profile.abilities * 0.25:
		_use_abilities()


func _use_abilities() -> void:
	var dist_goal: float = hero.global_position.distance_to(_goal)
	var a1 = hero.abilities.get(&"ability_1")
	var a2 = hero.abilities.get(&"ability_2")
	var target_dist: float = hero.global_position.distance_to(target.global_position) if target else INF
	if target and hero.ult_ratio() >= 1.0 and target_dist < 10.0:
		hero.press(&"ultimate")
	elif target and a2 and a2.ready_to_use() and target_dist > 5.0 and target_dist < 16.0:
		hero.press(&"ability_2")
	elif a1 and a1.ready_to_use() and (
			(target == null and dist_goal > 14.0)
			or (target and hero.hp < hero.data.max_hp * 0.35)):
		hero.press(&"ability_1")


func _visible(h: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(aim.aim_origin(), h.aim_point())
	query.collision_mask = 1 # seul le décor bloque la vue
	return hero.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _update_aim(delta: float) -> void:
	_noise_t -= delta
	if _noise_t <= 0.0:
		_noise_t = _rng.randf_range(0.25, 0.5)
		_noise = Vector2(_rng.randfn(0.0, profile.error), _rng.randfn(0.0, profile.error * 0.6))
	var desired_yaw := aim.yaw
	var desired_pitch := 0.0
	if target:
		var origin := aim.aim_origin()
		var point: Vector3 = target.aim_point()
		var dist := origin.distance_to(point)
		var speed: float = hero.weapon.data.projectile_speed
		if hero.weapon.data.kind == WeaponData.Kind.PROJECTILE and speed > 0.0:
			point += target.velocity * (dist / speed) # anticipation
		var dir := (point - origin).normalized()
		desired_yaw = atan2(-dir.x, -dir.z) + deg_to_rad(_noise.x)
		desired_pitch = asin(clampf(dir.y, -1.0, 1.0)) + deg_to_rad(_noise.y)
	else:
		var v := Vector3(hero.velocity.x, 0.0, hero.velocity.z)
		if v.length() > 1.0:
			desired_yaw = atan2(-v.x, -v.z)
	var turn := deg_to_rad(profile.turn) * delta
	aim.yaw = wrapf(aim.yaw + clampf(wrapf(desired_yaw - aim.yaw, -PI, PI), -turn, turn), -PI, PI)
	aim.pitch = move_toward(aim.pitch, desired_pitch, turn)


func _update_move(delta: float) -> void:
	var pos: Vector3 = hero.global_position
	var dir := Vector3.ZERO
	if not agent.is_navigation_finished():
		dir = agent.get_next_path_position() - pos
	elif pos.distance_to(_goal) > 0.8:
		dir = _goal - pos
	dir.y = 0.0
	var world := dir.normalized() if dir.length() > 0.2 else Vector3.ZERO
	if target:
		var to_target: Vector3 = target.global_position - pos
		to_target.y = 0.0
		if to_target.length() < 20.0:
			var side := Vector3(-to_target.z, 0.0, to_target.x).normalized() * _strafe
			world = (world * 0.6 + side).normalized()
	var local := Basis(Vector3.UP, aim.yaw).inverse() * world
	_move = Vector2(local.x, local.z).limit_length(1.0)

	# Bloqué contre un obstacle : on saute.
	var horizontal := Vector2(hero.velocity.x, hero.velocity.z).length()
	if _move.length() > 0.5 and horizontal < 1.0 and hero.is_on_floor():
		_stuck_t += delta
		if _stuck_t > 0.4:
			_stuck_t = 0.0
			hero.press(&"jump")
	else:
		_stuck_t = 0.0


func _update_fire() -> void:
	_fire = false
	if target == null or not target.alive or hero.weapon.is_reloading():
		return
	if _now() - _seen_since < profile.reaction:
		return
	var to: Vector3 = (target.aim_point() - aim.aim_origin()).normalized()
	_fire = rad_to_deg(aim.aim_direction().angle_to(to)) < profile.fire_cone
