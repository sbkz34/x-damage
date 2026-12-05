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
var target: Node3D = null ## ennemi visé
var heal_target: Node3D = null ## allié à soigner (soutien)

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
var _press_slot := &"" ## aptitude à lancer dès que la visée est faite (lancers vers un allié)
var _press_t := 0.0
var _forced: Node3D = null
var _guard := false ## garde maintenue (Gong)
var _guard_hold := 0.0
var _guard_until_reach := false ## garde d'approche : relâchée dès que la cible est à portée
var _hurt := 0.0 ## dégâts reçus récemment (s'estompe)
var _aim_head := false ## vise la tête de la cible actuelle (tirage à chaque nouvelle cible)
var _aim_head_for: Node = null
var _pack: Node3D = null ## pack de santé visé quand on est mal en point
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
	hero.damaged.connect(func(amount: int, _attacker: Node) -> void: _hurt += amount)


func get_move() -> Vector2:
	return _move


func is_fire_held() -> bool:
	return _fire


func is_guard_held() -> bool:
	return _guard


func _physics_process(delta: float) -> void:
	if not hero.alive:
		_move = Vector2.ZERO
		_fire = false
		target = null
		_guard = false
		return
	_hurt = maxf(0.0, _hurt - 40.0 * delta)
	if _guard:
		_guard_hold -= delta
		# Garde relâchée au bout du temps prévu, ou dès que la cible est à portée de poing
		if _guard_hold <= 0.0 or (_guard_until_reach and _target_in_reach()):
			_guard = false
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
		if h == hero or not h.is_targetable() or not Teams.are_enemies(hero, h):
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

	# Soutien : soigner passe avant tout. On ne tire sur l'ennemi que si personne n'a besoin de soin,
	# ou pour se défendre (ennemi tout proche alors qu'on est soi-même mal en point).
	heal_target = null
	var healer: bool = hero.weapon.data.heal > 0
	if healer:
		var threatened: bool = target != null and hero.global_position.distance_to(target.global_position) < 7.0 \
			and float(hero.hp) / hero.data.max_hp < 0.45
		if not threatened:
			var best_need := 0.0
			for h in get_tree().get_nodes_in_group("heroes"):
				if h == hero or not h.alive or Teams.are_enemies(hero, h):
					continue
				var missing: float = h.data.max_hp - h.hp
				var d: float = hero.global_position.distance_to(h.global_position)
				if missing < 10.0 or d > 38.0 or not _visible(h):
					continue
				var need: float = missing / h.data.max_hp - d / 250.0
				if need > best_need:
					best_need = need
					heal_target = h

	_goal = mode.bot_goal(hero) if mode else hero.global_position
	if healer:
		_goal = _support_goal(_goal)
	elif _melee() and target and hero.global_position.distance_to(target.global_position) < 18.0:
		_goal = target.global_position # corps à corps : on fonce sur la cible
	var pack := _health_pack()
	if pack:
		_goal = pack.global_position
	agent.target_position = _goal

	_strafe_t -= THINK_INTERVAL
	if _strafe_t <= 0.0:
		_strafe_t = _rng.randf_range(0.5, 1.2)
		_strafe = -_strafe if _rng.randf() < 0.7 else _strafe

	if target == null and hero.weapon.ammo < hero.weapon.data.magazine * 0.5:
		hero.press(&"reload")
	if _rng.randf() < profile.abilities * 0.25:
		_use_abilities()
	_consider_guard()
	# Lunette (Mira) : visée zoomée sur les cibles lointaines
	if hero.data.scope_fov > 0.0:
		_guard = target != null and target.alive and hero.global_position.distance_to(target.global_position) > 16.0


## Garde : quand on encaisse beaucoup en approchant d'une cible qu'on ne peut pas encore frapper,
## ou brièvement au contact quand on est mal en point.
func _consider_guard() -> void:
	if not hero.data.guard or _guard or hero.is_guarding() or hero.guard_cooldown_left() > 0.0:
		return
	if _hurt < 30.0 or target == null or _rng.randf() > profile.abilities:
		return
	if not _target_in_reach():
		# En approche sous le feu : garde jusqu'au contact
		_guard = true
		_guard_until_reach = true
		_guard_hold = _rng.randf_range(0.9, 1.9)
	elif float(hero.hp) / hero.data.max_hp < 0.5 and _hurt > 70.0:
		# Au contact et mal en point : courte garde pour encaisser, puis contre-attaque
		_guard = true
		_guard_until_reach = false
		_guard_hold = _rng.randf_range(0.5, 0.9)


func _target_in_reach() -> bool:
	return target != null and target.alive \
		and hero.aim_point().distance_to(target.aim_point()) < hero.weapon.data.max_range + 0.6


## Le soutien suit ses alliés à quelques mètres derrière eux (l'allié à soigner en priorité, sinon
## celui qui est le plus près du point), au lieu de foncer seul sur le point.
func _support_goal(default_goal: Vector3) -> Vector3:
	var follow: Node3D = heal_target
	if follow == null:
		var best := INF
		for h in get_tree().get_nodes_in_group("heroes"):
			if h == hero or not h.alive or Teams.are_enemies(hero, h):
				continue
			var d: float = h.global_position.distance_to(default_goal)
			if d < best:
				best = d
				follow = h
	if follow == null:
		return default_goal
	var back: Vector3 = hero.global_position - follow.global_position
	back.y = 0.0
	if back.length() < 0.5:
		back = Vector3.BACK
	return follow.global_position + back.normalized() * 4.5


## Pack de santé à aller chercher : quand on est mal en point (moins de 45 % des PV, ou 60 % sans
## ennemi en vue), le pack disponible le plus proche à moins de 30 m. On y va jusqu'à l'avoir pris,
## ou jusqu'à ce qu'il disparaisse (ramassé par un autre) ou qu'on ait été soigné autrement.
func _health_pack() -> Node3D:
	var ratio: float = float(hero.hp) / hero.data.max_hp
	if is_instance_valid(_pack) and _pack.available() and ratio < 0.9:
		return _pack
	_pack = null
	if ratio >= (0.6 if target == null else 0.45):
		return null
	var best := 30.0
	for p in get_tree().get_nodes_in_group("health_packs"):
		if not p.available():
			continue
		var d: float = hero.global_position.distance_to(p.global_position)
		if d < best:
			best = d
			_pack = p
	return _pack


func _melee() -> bool:
	return hero.weapon.data.kind == WeaponData.Kind.MELEE


func _use_abilities() -> void:
	if _press_slot != &"":
		return
	for slot in [&"ultimate", &"ability_3", &"ability_2", &"ability_1"]:
		var a = hero.abilities.get(slot)
		if a == null or not a.ready_to_use():
			continue
		if slot == &"ultimate" and hero.ult_ratio() < 1.0:
			continue
		var aim_at = _ability_target(a.data)
		if aim_at == null:
			continue
		if aim_at is Node3D:
			# Lancer vers un allié : on vise d'abord, on lance juste après.
			_forced = aim_at
			_press_slot = slot
			_press_t = 0.35
		else:
			hero.press(slot)
		return


## null = ne pas utiliser ; true = utiliser maintenant ; Node3D = viser ce héros puis utiliser.
func _ability_target(d: AbilityData) -> Variant:
	var td: float = hero.global_position.distance_to(target.global_position) if target else INF
	var hp_ratio: float = float(hero.hp) / hero.data.max_hp
	match d.kind:
		AbilityData.Kind.DASH:
			if (target == null and hero.global_position.distance_to(_goal) > 14.0) or (target and hp_ratio < 0.35):
				return true
		AbilityData.Kind.MULTI_DASH, AbilityData.Kind.LEAP_SLAM:
			if target and td < (10.0 if d.kind == AbilityData.Kind.MULTI_DASH else 13.0):
				return true
			# Ultime qui remet les PV au maximum : aussi une bouée de secours
			if d.restore_hp and target and td < 20.0 and hp_ratio < 0.3:
				return true
		AbilityData.Kind.THROWABLE:
			if d.heal > 0:
				var ally := _injured_ally(18.0, 0.65)
				if ally:
					return ally
			elif d.charge_time > 0.0 and d.throw_gravity <= 0.0:
				# Tir tendu chargé (Mira) : à moyenne et longue portée
				if target and td > 5.0 and td < 40.0:
					return true
			elif target and td > 5.0 and td < 16.0:
				return true
		AbilityData.Kind.BARRIER:
			if target and td < 25.0 and (hp_ratio < 0.75 or _visible_enemies() >= 2):
				return true
		AbilityData.Kind.CHARGE:
			if target and td > 2.5 and td < 9.0:
				return true
		AbilityData.Kind.BUFF:
			if target and td < 22.0:
				return true
		AbilityData.Kind.SHIELD_ALLY:
			var ally := _injured_ally(d.radius, 0.6)
			if ally:
				return ally
			if target and hp_ratio < 0.55:
				return true # sur soi-même
		AbilityData.Kind.HOOK:
			# Grappin : cible à portée, bien dans le viseur (l'ancre part tout droit)
			if target and td > 4.0 and td < d.radius - 1.0 and _aim_error(target) < 0.1:
				return true
		AbilityData.Kind.MARK:
			# Fléchette : cible bien visée, pas encore repérée
			if target and td < d.radius - 2.0 and not target.is_marked() and _aim_error(target) < 0.08:
				return true
		AbilityData.Kind.SPRING:
			# Ressort : fuir un ennemi trop proche, ou prendre de la hauteur de temps en temps
			if target and (td < 6.0 or (hp_ratio < 0.4 and td < 12.0)):
				return true
		AbilityData.Kind.WAVE:
			# Vague : au moins deux ennemis devant, ou un seul quand on est mal en point
			var ahead := _enemies_in_lane(d.radius * 0.8, d.width * 0.5)
			if ahead >= 2 or (ahead >= 1 and hp_ratio < 0.35):
				return true
		AbilityData.Kind.ZONE:
			if d.placed_on_self:
				if _injured_allies_near(d.radius, 0.6) >= 2 or (hp_ratio < 0.4 and target):
					return true
			elif target and td > 4.0 and td < 14.0:
				return true
	return null


## Écart angulaire (radians) entre la visée du bot et le centre de la cible.
func _aim_error(node: Node3D) -> float:
	var to: Vector3 = node.aim_point() - hero.rig.aim_origin()
	return hero.rig.aim_direction().angle_to(to)


## Ennemis visibles dans un couloir devant le bot (longueur, demi-largeur).
func _enemies_in_lane(length: float, half_width: float) -> int:
	var fwd: Vector3 = hero.forward_flat()
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	var n := 0
	for h in get_tree().get_nodes_in_group("heroes"):
		if not h.alive or h.team == hero.team or h.get("safe") == true:
			continue
		var rel: Vector3 = h.global_position - hero.global_position
		var along := rel.dot(fwd)
		if along > 1.0 and along < length and absf(rel.dot(side)) < half_width:
			n += 1
	return n


func _injured_ally(max_dist: float, below: float) -> Node3D:
	var best: Node3D = null
	var worst := below
	for h in get_tree().get_nodes_in_group("heroes"):
		if h == hero or not h.alive or Teams.are_enemies(hero, h):
			continue
		var ratio: float = float(h.hp) / h.data.max_hp
		if ratio < worst and hero.global_position.distance_to(h.global_position) < max_dist and _visible(h):
			worst = ratio
			best = h
	return best


func _injured_allies_near(radius: float, below: float) -> int:
	var n := 0
	for h in get_tree().get_nodes_in_group("heroes"):
		if h.alive and not Teams.are_enemies(hero, h) and float(h.hp) / h.data.max_hp < below \
				and hero.global_position.distance_to(h.global_position) <= radius:
			n += 1
	return n


func _visible_enemies() -> int:
	var n := 0
	for h in get_tree().get_nodes_in_group("heroes"):
		if h.is_targetable() and Teams.are_enemies(hero, h) and hero.global_position.distance_to(h.global_position) < VIEW_RANGE \
				and _visible(h):
			n += 1
	return n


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
	var focus := _aim_focus()
	if focus:
		var origin := aim.aim_origin()
		var point: Vector3 = focus.aim_point()
		var w_head: float = hero.weapon.data.headshot_mult
		if focus != _aim_head_for:
			_aim_head_for = focus
			# Les armes qui récompensent la tête la visent parfois (souvent pour la tireuse d'élite)
			_aim_head = w_head > 1.0 and Teams.are_enemies(hero, focus) and _rng.randf() < (0.5 if w_head >= 2.0 else 0.2)
		if _aim_head and focus.has_method("head_point"):
			point = focus.head_point()
		var dist := origin.distance_to(point)
		var w: WeaponData = hero.weapon.data
		if w.kind == WeaponData.Kind.PROJECTILE and w.projectile_speed > 0.0:
			var t := dist / w.projectile_speed
			point += focus.velocity * t # anticipation
			point.y += 0.5 * w.projectile_gravity * t * t # compense la chute du projectile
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


## Qui viser : l'allié d'un lancer en attente, sinon l'allié à soigner, sinon l'ennemi.
func _aim_focus() -> Node3D:
	if _press_slot != &"" and is_instance_valid(_forced) and _forced.alive:
		return _forced
	if heal_target and heal_target.alive:
		return heal_target
	return target


func _update_move(delta: float) -> void:
	var pos: Vector3 = hero.global_position
	var dir := Vector3.ZERO
	if not agent.is_navigation_finished():
		dir = agent.get_next_path_position() - pos
		dir.y = 0.0
		# Point du chemin déjà atteint à plat, mais jugé trop loin à cause de la hauteur approximative du
		# maillage de navigation (au pied d'une rampe, par exemple) : on vise directement le but.
		if dir.length() < 0.3:
			dir = _goal - pos
	elif pos.distance_to(_goal) > 0.8:
		dir = _goal - pos
	dir.y = 0.0
	var world := dir.normalized() if dir.length() > 0.2 else Vector3.ZERO
	if target:
		var to_target: Vector3 = target.global_position - pos
		to_target.y = 0.0
		if _melee() and to_target.length() < 18.0:
			world = to_target.normalized() if to_target.length() > 1.2 else Vector3.ZERO
		elif to_target.length() < 20.0:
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
	if _guard and hero.data.guard:
		return # en garde, Gong ne frappe pas (la lunette, elle, n'empêche pas de tirer)
	if _press_slot != &"":
		_press_t -= get_physics_process_delta_time()
		if _press_t <= 0.0:
			var ab = hero.abilities.get(_press_slot)
			if ab and "forced_target" in ab:
				ab.forced_target = _forced # bouclier sur l'allié que le bot vient de viser
			hero.press(_press_slot)
			_press_slot = &""
			_forced = null
		return
	var focus := _aim_focus()
	if focus == null or not focus.alive or hero.weapon.is_reloading():
		return
	if focus == target and _now() - _seen_since < profile.reaction:
		return
	if _melee() and hero.aim_point().distance_to(focus.aim_point()) > hero.weapon.data.max_range + 0.3:
		return # hors de portée de bras
	var to: Vector3 = (focus.aim_point() - aim.aim_origin()).normalized()
	var cone: float = profile.fire_cone * (1.5 if focus != target else 1.0)
	if _melee():
		cone = hero.weapon.data.melee_arc_deg * 0.8
	_fire = rad_to_deg(aim.aim_direction().angle_to(to)) < cone
