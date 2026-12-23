extends CharacterBody3D
## Héros jouable, piloté par sa fiche HeroData (stats, arme, aptitudes, ultime).
## Règles de réactivité :
## - les actions partent à l'appui et sont mémorisées 100 ms si elles ne peuvent pas partir tout de suite ;
## - le premier tir part dans l'événement d'entrée lui-même (voir weapon.gd) ;
## - la physique tourne à 120 Hz, interpolée pour l'affichage.

const Palette := preload("res://scripts/core/palette.gd")
const CameraRig := preload("res://scripts/player/camera_rig.gd")
const Weapon := preload("res://scripts/weapons/weapon.gd")
const AbilityFactory := preload("res://scripts/abilities/factory.gd")
const HeroModel := preload("res://scripts/player/hero_model.gd")
const PlayerInput := preload("res://scripts/player/player_input.gd")
const Teams := preload("res://scripts/core/teams.gd")
const HeadZone := preload("res://scripts/weapons/head_zone.gd")
const FloatText := preload("res://scripts/world/float_text.gd")
const Fx := preload("res://scripts/world/fx.gd")
const Sfx := preload("res://scripts/core/sfx.gd")
const UltFx := preload("res://scripts/player/ult_fx.gd")
const STRIDE := 1.9 ## mètres parcourus entre deux bruits de pas

signal hit_confirmed(killed: bool)
signal headshot_hit(target: Node, killed: bool) ## tir à la tête (émis par l'attaquant, avant hit_confirmed)
signal ability_used(slot: StringName)
signal damaged(amount: int, attacker: Node)
signal died(victim: Node, killer: Node)
signal respawned
signal heal_confirmed(target: Node, amount: int) ## émis par le soigneur
signal healed(amount: int) ## émis par le héros soigné (y compris par lui-même)
signal damage_dealt(target: Node, amount: int) ## émis par l'attaquant
signal eliminated(target: Node) ## émis par l'auteur de l'élimination
signal hero_changed ## le joueur a changé de héros (nouveau kit en place)
signal parried(blocked: int, attacker: Node) ## coup paré pendant la garde
signal guard_changed(on: bool)
signal weapon_shot ## un tir ou un coup est parti (enregistré pour l'action de la partie)
signal combo_changed ## combo d'équipe gagné ou perdu

const GROUND_ACCEL := 70.0
const AIR_ACCEL := 22.0
const MARK_BONUS := 1.15 ## dégâts subis par un ennemi repéré
const PULL_SPEED := 30.0 ## vitesse d'un héros tiré par un grappin
const GRAVITY := 20.0
const COYOTE_TIME := 0.1
const BUFFER_MS := 100
const SLOTS: Array[StringName] = [&"ability_1", &"ability_2", &"ability_3", &"ultimate"]
## Calques de collision propres aux bases : portes fermées pendant le compte à rebours (tout le monde),
## rideau de la base bleue (bloque l'équipe rouge), rideau de la base rouge (bloque l'équipe bleue).
const LAYER_DOORS := 8
const LAYER_SPAWN_BLUE := 16
const LAYER_SPAWN_RED := 32

var data: HeroData
var team := 0
var combo := {} ## combo d'équipe actif qui donne la 3e aptitude (voir TeamUps)
var ult_passive_mult := 1.0
var replaying := false ## rejoue l'action de la partie : positions imposées, physique coupée
var replay_floor := true
var studio := false ## présenté dans un menu : éclairage de studio
var profile_skin := false ## héros du joueur : porte la tenue choisie dans la progression
var dealing_source := "" ## arme ou capacité du coup en cours (lu par la victime)
var dealing_headshot := false
## Coups reçus récemment : [temps ms, attaquant, dégâts, source, tête ?] (pour le récap de mort)
var _damage_log: Array = []
## Récap de la dernière mort (voir _build_death_recap)
var death_recap := {}
const RECAP_WINDOW_MS := 10000
var last_hit_headshot := false ## le dernier coup infligé était un tir à la tête
var _head_bone := -2
var display_name := "" ## nom affiché (fil des éliminations, au-dessus de la tête)
## Visée : caméra du joueur ou visée du bot. Expose yaw, pitch, aim_origin(), aim_direction().
var rig
## Entrées : PlayerInput ou cerveau de bot. Expose get_move() et is_fire_held().
var controller: Node
var alive := true
var weapon: Weapon
var model: HeroModel ## modèle 3D animé (null = capsule de prototypage)
var abilities := {} ## slot -> brique d'aptitude
var hp := 0
var shield := 0.0 ## bouclier temporaire (soin en trop de Doc Fizz), absorbé avant les PV
var ult_charge := 0.0
var safe := false ## dans sa propre base : invulnérable (géré par le mode de jeu)
var pending_data: HeroData = null ## héros choisi pendant la mort, appliqué à la réapparition
var input_locked := false ## menu ouvert par-dessus le jeu : le joueur ne contrôle plus son héros

var _jump_pressed_ms := -100000
var _pending := {} ## slot -> instant de l'appui (ms), pour le tampon d'entrée
var _coyote := 0.0
var _air_jumps_left := 0
var _heal_fx := 0
var _fall := 0.0 ## vitesse de chute, pour la poussière à la réception
var _heal_frac := 0.0 ## soin fractionnaire en attente (zones de soin)
var _shield_age := 0.0
var _buff_t := 0.0 ## renforcement en cours (ultime de Zip)
var _buff_total := 0.0
var _buff_speed := 1.0
var _buff_damage := 1.0
var _buff_ammo := false
var _buff_lifesteal := 0.0
var _slow := 0.0
var _slow_t := 0.0
var _stun_t := 0.0
var _knock_t := 0.0
var _recent_attackers := {} ## attaquant -> instant (ms) du dernier dégât reçu de lui
var _stride := 0.0
var _recent_healers := {} ## soigneur -> instant (ms) du dernier soin reçu de lui
var _mark_t := 0.0 ## repéré (fléchette, ultime de Mira) : visible à travers les murs, dégâts subis +15 %
var _scoped := false ## visée à la lunette
var _revealed := false
var ult_fx: Node3D ## effets visibles pendant l'ultime ## silhouette visible à travers les murs (pour l'équipe du joueur)
var _pulled_t := 0.0 ## tiré par un grappin : la vitesse est imposée
var _pull_to := Vector3.ZERO
var _guard_t := -1.0 ## temps passé en garde (-1 = pas en garde)
var _guard_cd := 0.0 ## recharge de la garde
var _guard_rearm := true ## la touche doit être relâchée avant de reprendre la garde
var _guard_gained := 0.0 ## bouclier gagné pendant cette garde
var _guard_fx: MeshInstance3D
var _guard_flash := 0.0
var _parry_sound_ms := -100000
var _guard_parried := false ## la garde en cours a paré au moins un coup
var _riposte_t := 0.0 ## riposte après une parade : cadence de frappe augmentée


func _ready() -> void:
	if data == null:
		data = load("res://heroes/zip.tres")
	if display_name == "":
		display_name = data.display_name
	if controller == null:
		controller = PlayerInput.new()
		controller.hero = self
		add_child(controller)
	add_to_group("heroes")
	add_to_group("damageable")
	add_to_group("aim_targets")
	hp = data.max_hp
	collision_layer = 2 # personnages
	collision_mask = base_mask()
	_build_kit()
	ability_used.connect(_animate_ability)
	damaged.connect(func(amount: int, _attacker: Node) -> void:
		if model:
			model.play_hit(amount))


## Ce que le héros heurte : décor, personnages, portes des bases (fermées pendant le compte à rebours)
## et rideau de la base adverse.
## Animation et effets d'une aptitude lancée : roulade pour les dashs, geste de lancer, mains levées
## et effet d'ultime (aura, particules, colonne de lumière) pour l'ultime.
func _animate_ability(slot: StringName) -> void:
	var ability = abilities.get(slot)
	if ability == null:
		return
	var d: AbilityData = ability.data
	if model:
		match d.kind:
			AbilityData.Kind.DASH, AbilityData.Kind.MULTI_DASH:
				model.play_roll()
			AbilityData.Kind.THROWABLE, AbilityData.Kind.SHIELD_ALLY, AbilityData.Kind.HOOK, \
					AbilityData.Kind.MARK, AbilityData.Kind.WAVE, AbilityData.Kind.ZONE, AbilityData.Kind.BARRIER:
				if slot == &"ultimate":
					model.play_power()
				elif d.charge_time <= 0.0: # tir chargé (Mira) : on garde l'arme en joue, recul au départ du tir
					model.play_throw()
			AbilityData.Kind.BUFF:
				model.play_power()
			AbilityData.Kind.CHARGE:
				if data.weapon.kind == WeaponData.Kind.MELEE:
					model.play_punch() # l'uppercut de Gong part avec un crochet
	if slot == &"ultimate" and ult_fx:
		var duration := 1.5
		match d.kind:
			AbilityData.Kind.BUFF:
				duration = d.duration
			AbilityData.Kind.ZONE:
				duration = d.zone_duration
			AbilityData.Kind.LEAP_SLAM:
				duration = 1.2
		ult_fx.start(duration)


func base_mask() -> int:
	return 1 | 2 | LAYER_DOORS | (LAYER_SPAWN_RED if team == 0 else LAYER_SPAWN_BLUE)


func _build_kit() -> void:
	_build_body()
	weapon = Weapon.new()
	weapon.data = data.weapon
	weapon.hero = self
	add_child(weapon)
	abilities[&"ability_1"] = AbilityFactory.create(data.ability_1, self)
	abilities[&"ability_2"] = AbilityFactory.create(data.ability_2, self)
	abilities[&"ability_3"] = AbilityFactory.create(data.ability_3, self)
	abilities[&"ultimate"] = AbilityFactory.create(data.ultimate, self)
	if model:
		weapon.reload_started.connect(model.play_reload)
		weapon.shot.connect(model.play_shot)
	weapon.shot.connect(weapon_shot.emit)
	ult_fx = UltFx.new()
	ult_fx.style = data.ult_fx
	ult_fx.body_radius = data.body_radius
	ult_fx.body_height = data.body_height
	add_child(ult_fx)


## Change de héros sur place (dans sa base ou à la réapparition) : nouveau modèle, arme, aptitudes,
## PV pleins, ultime remis à zéro.
func change_hero(new_data: HeroData) -> void:
	if new_data == null or new_data == data:
		return
	for ability in abilities.values():
		if ability and ability.has_method("cancel"):
			ability.cancel()
	abilities.clear()
	_pending.clear()
	_guard_t = -1.0
	_guard_cd = 0.0
	_riposte_t = 0.0
	_guard_parried = false
	_revealed = false
	_guard_fx = null # MeshInstance3D : supprimée avec les autres ci-dessous
	for child in get_children():
		if child == weapon or child == model or child == ult_fx or child is CollisionShape3D or child is MeshInstance3D:
			remove_child(child)
			child.queue_free()
	model = null
	if display_name == data.display_name:
		display_name = new_data.display_name
	data = new_data
	combo = {}
	hp = data.max_hp
	shield = 0.0
	ult_charge = 0.0
	_build_kit()
	hero_changed.emit()


## Combo d'équipe : troisième aptitude prêtée par un coéquipier (dictionnaire vide = aucun). Les héros
## qui ont déjà une troisième aptitude (Mira) la gardent.
func set_combo(new_combo: Dictionary) -> void:
	if new_combo.get("id", "") == combo.get("id", "") and (combo.is_empty() or abilities.get(&"ability_3") != null):
		return
	combo = new_combo if data.ability_3 == null else {}
	var old = abilities.get(&"ability_3")
	if old and old.has_method("cancel"):
		old.cancel()
	abilities[&"ability_3"] = AbilityFactory.create(slot_data(&"ability_3"), self)
	combo_changed.emit()


## Fiche de l'aptitude d'un emplacement, combo d'équipe compris.
func slot_data(slot: StringName) -> AbilityData:
	if slot == &"ability_3" and not combo.is_empty():
		return load("res://scripts/core/team_ups.gd").ability_for(combo)
	return data.get(String(slot))


## Au sol ? (pendant un rejeu : valeur enregistrée)
func on_ground() -> bool:
	return replay_floor if replaying else is_on_floor()


## Appui sur une action (joueur ou bot). Mémorisé 100 ms s'il ne peut pas partir tout de suite.
func press(action: StringName) -> void:
	if not alive or _stun_t > 0.0:
		return
	match action:
		&"jump":
			_jump_pressed_ms = Time.get_ticks_msec()
		&"fire":
			weapon.trigger()
		&"reload":
			weapon.start_reload()
		_:
			if action in SLOTS:
				_pending[action] = Time.get_ticks_msec()


func _physics_process(delta: float) -> void:
	if not alive:
		# Corps au sol : seule la gravité agit.
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	rotation.y = rig.yaw if rig else rotation.y # le héros regarde là où l'on vise
	var now := Time.get_ticks_msec()
	ult_charge = minf(data.ult_cost, ult_charge + data.ult_passive_rate * ult_passive_mult * delta)
	_slow_t = maxf(0.0, _slow_t - delta)
	if _buff_t > 0.0:
		_buff_t = maxf(0.0, _buff_t - delta)
	_stun_t = maxf(0.0, _stun_t - delta)
	_knock_t = maxf(0.0, _knock_t - delta)
	_mark_t = maxf(0.0, _mark_t - delta)
	var reveal := _mark_t > 0.0 and team != Game.player_team
	if reveal != _revealed and model:
		_revealed = reveal
		model.set_revealed(reveal)
	if data.guard:
		_update_guard(delta)
	_scoped = data.scope_fov > 0.0 and _stun_t <= 0.0 and controller != null \
		and controller.has_method("is_guard_held") and controller.is_guard_held()
	if shield > 0.0:
		_shield_age += delta
		if _shield_age > 3.0:
			shield = maxf(0.0, shield - 15.0 * delta)
	if _pulled_t > 0.0:
		# Tiré par un grappin : glisse vers le point d'arrivée, sans contrôle
		_pulled_t -= delta
		var to := _pull_to - global_position
		to.y = 0.0
		if to.length() < 0.7 or (is_on_wall() and _pulled_t < 0.3):
			_pulled_t = 0.0
			velocity = Vector3.ZERO
		else:
			velocity = to.normalized() * PULL_SPEED + Vector3.UP * (velocity.y - GRAVITY * delta if not is_on_floor() else 0.0)
		move_and_slide()
		return
	if _stun_t > 0.0 or _knock_t > 0.0:
		# Étourdi ou projeté : pas de contrôle, seule la physique agit.
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		elif _knock_t <= 0.0:
			velocity.x = move_toward(velocity.x, 0.0, GROUND_ACCEL * delta)
			velocity.z = move_toward(velocity.z, 0.0, GROUND_ACCEL * delta)
		move_and_slide()
		return

	for slot in SLOTS:
		var ability = abilities[slot]
		if ability == null:
			continue
		ability.tick(delta)
		if _pending.has(slot):
			if now - _pending[slot] > BUFFER_MS:
				_pending.erase(slot)
			elif _can_activate(slot, ability):
				_pending.erase(slot)
				if slot == &"ultimate":
					ult_charge = 0.0
				if is_guarding():
					end_guard() # lancer une aptitude met fin à la garde
				ability.activate()
				if ability.data.sound != "":
					Sfx.play_hero(self, ability.data.sound, -2.0)
				if slot == &"ultimate":
					Sfx.play_ult_voice(self, team != Game.player_team)
				# Effets immédiats de certains ultimes : PV remis au maximum, PV supplémentaires
				if ability.data.restore_hp and hp < data.max_hp:
					var restored := data.max_hp - hp
					hp = data.max_hp
					healed.emit(restored)
				# (Bulle protectrice et Dôme de savon gèrent leur bouclier eux-mêmes)
				if ability.data.bonus_shield > 0 and ability.data.shield_rate <= 0.0 \
						and ability.data.kind != AbilityData.Kind.SHIELD_ALLY:
					add_shield(ability.data.bonus_shield, ability.data.bonus_shield_hold)
				Game.mark(String(slot))
				ability_used.emit(slot)

	var overridden := false
	for ability in abilities.values():
		if ability and ability.overrides_movement():
			ability.physics_update(delta)
			overridden = true
	if not overridden:
		_move(delta, now)
	move_and_slide()


func _move(delta: float, now: int) -> void:
	var on_floor := is_on_floor()
	if on_floor:
		_coyote = COYOTE_TIME
		_air_jumps_left = data.air_jumps
	else:
		_coyote = maxf(0.0, _coyote - delta)
	if on_floor and _fall > 5.5:
		Fx.dust(global_position, int(minf(_fall, 14.0)), 1.2 + _fall * 0.12)
		if rig and rig.has_method("dip"):
			rig.dip(clampf((_fall - 5.5) / 10.0, 0.1, 1.0))
	_fall = -velocity.y if not on_floor else 0.0
	_footsteps(delta, on_floor)
	var wish := wish_direction() * data.move_speed * (1.0 - (_slow if _slow_t > 0.0 else 0.0)) \
		* (_buff_speed if _buff_t > 0.0 else 1.0) * (data.guard_speed if is_guarding() else 1.0) \
		* (data.scope_speed if _scoped else 1.0)
	var accel := GROUND_ACCEL if on_floor else AIR_ACCEL
	var h := Vector2(velocity.x, velocity.z).move_toward(Vector2(wish.x, wish.z), accel * delta)
	velocity.x = h.x
	velocity.z = h.y
	if not on_floor:
		velocity.y -= GRAVITY * delta
	if now - _jump_pressed_ms <= BUFFER_MS:
		if _coyote > 0.0:
			_jump_pressed_ms = -100000
			_coyote = 0.0
			velocity.y = data.jump_velocity
		elif _air_jumps_left > 0:
			# Passif double saut : repart dans la direction du stick.
			_jump_pressed_ms = -100000
			_air_jumps_left -= 1
			velocity.y = data.air_jump_velocity
			velocity.x = wish.x
			velocity.z = wish.z
			Fx.emit(Fx.Kind.GROUND_RING, global_position, Vector3.UP, Color(0.9, 0.95, 1.0), 0.3, 0.2, 0.9)
			Fx.dust(global_position, 5, 1.6)


## Bruits de pas selon la matière et le poids du héros (Zip roule sur ses rollers). Les ennemis
## s'entendent mieux et de plus loin que les alliés : le bruit doit renseigner, pas encombrer.
func _footsteps(delta: float, on_floor: bool) -> void:
	if not on_floor:
		_stride = 0.0
		return
	var rolls := data.model_lift > 0.0
	_stride += Vector2(velocity.x, velocity.z).length() * delta
	if _stride < STRIDE * (1.7 if rolls else 1.0):
		return
	_stride = 0.0
	if velocity.length() > 4.0 and not rolls:
		Fx.dust(global_position, 1, 0.6)
	var sound := "step_roller"
	if not rolls:
		sound = ("step_lourd_" if data.body_height > 2.0 else "step_") + _ground_surface()
	if Sfx.is_local(self):
		Sfx.play_2d(self, sound, -15.0)
	elif team != Game.player_team:
		Sfx.play_3d(self, sound, global_position, 0.0, 34.0)
	else:
		Sfx.play_3d(self, sound, global_position, -10.0, 20.0)


## Matière sous les pieds (voir MapBuilder._surface_of).
func _ground_surface() -> String:
	var hit := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.5, 1))
	if hit.is_empty() or not hit.collider is CollisionObject3D:
		return "pierre"
	var body: CollisionObject3D = hit.collider
	var owner_id := body.shape_find_owner(hit.shape)
	var shape := body.shape_owner_get_owner(owner_id)
	return shape.get_meta("surface", "pierre") if shape else "pierre"


func _can_activate(slot: StringName, ability) -> bool:
	if not ability.ready_to_use():
		return false
	if slot == &"ultimate" and ult_charge < data.ult_cost:
		return false
	for other in abilities.values():
		if other and other != ability and other.overrides_movement() and ability.overrides_movement():
			return false
	return true


## Direction voulue au stick gauche, dans le repère de la caméra (horizontale, longueur ≤ 1).
func wish_direction() -> Vector3:
	var input: Vector2 = controller.get_move() if controller else Vector2.ZERO
	var yaw: float = rig.yaw if rig else rotation.y
	return Basis(Vector3.UP, yaw) * Vector3(input.x, 0.0, input.y)


func forward_flat() -> Vector3:
	var yaw: float = rig.yaw if rig else rotation.y
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func can_shoot() -> bool:
	if not alive or _stun_t > 0.0 or is_guarding() or _pulled_t > 0.0:
		return false
	# On ne tire pas pendant un ultime qui prend le contrôle du déplacement (bond de Brikk…) ;
	# pendant un renforcement (Zip, Gong) ou une zone (Doc Fizz, Bulle), on garde son arme.
	for a in abilities.values():
		if a and a.has_method("blocks_fire") and a.blocks_fire():
			return false # charge en cours (Mira)
	var ult = abilities.get(&"ultimate")
	return not (ult and ult.is_active() and ult.overrides_movement())


## Bout du canon, position lissée (affichage) : point de départ des projectiles.
func muzzle_position() -> Vector3:
	if model and model.gun_tip:
		return model.gun_tip.get_global_transform_interpolated().origin
	return get_global_transform_interpolated() * Weapon.MUZZLE


func ult_ratio() -> float:
	return ult_charge / data.ult_cost if data.ult_cost > 0.0 else 1.0


## Point d'entrée unique des dégâts infligés par ce héros : pas de tir ami, charge l'ultime,
## confirme la touche.
## `source` : nom de l'arme ou de la capacité (pour le récap de mort de la victime).
func deal_damage(target: Object, amount: int, at: Vector3, headshot := false, source := "") -> void:
	if not Teams.are_enemies(self, target) or target.get("safe") == true:
		return
	if _buff_t > 0.0:
		amount = roundi(amount * _buff_damage)
	dealing_source = source
	dealing_headshot = headshot
	var killed: bool = target.take_hit(amount, at, self)
	dealing_source = ""
	dealing_headshot = false
	last_hit_headshot = headshot
	if headshot:
		headshot_hit.emit(target, killed)
	damage_dealt.emit(target, amount)
	if _buff_t > 0.0 and _buff_lifesteal > 0.0:
		heal(amount * _buff_lifesteal, null) # vol de vie pendant le renforcement
	if killed:
		eliminated.emit(target)
		if data.kill_heal > 0:
			heal(data.kill_heal, null) # passif : PV rendus à chaque élimination
		Game.mark("élimination")
	var ult = abilities.get(&"ultimate")
	if not (ult and ult.is_active()):
		ult_charge = minf(data.ult_cost, ult_charge + amount)
	hit_confirmed.emit(killed)


# ---------------------------------------------------------------- Cible (dégâts reçus)
func is_targetable() -> bool:
	return alive and not safe


func aim_point() -> Vector3:
	return get_global_transform_interpolated().origin + Vector3.UP * (data.body_height * 0.6)


## Centre de la tête : suit l'os « Head » du squelette (la tête bouge avec la posture : garde de Gong,
## visée de Mira…). L'os est à la base du crâne, le centre est un peu au-dessus.
func head_point() -> Vector3:
	var sk: Skeleton3D = model.skeleton if model else null
	if sk == null:
		return global_position + Vector3.UP * (data.body_height - 0.22)
	if _head_bone == -2:
		_head_bone = -1
		for i in sk.get_bone_count():
			if sk.get_bone_name(i) == "Head":
				_head_bone = i
				break
	if _head_bone < 0:
		return global_position + Vector3.UP * (data.body_height - 0.22)
	var scale_y := sk.global_transform.basis.get_scale().y
	return (sk.global_transform * sk.get_bone_global_pose(_head_bone)).origin + Vector3.UP * 0.12 * scale_y


## Le tir (point d'impact `at`, direction `dir`) passe-t-il par la tête ?
func is_head_hit(at: Vector3, dir: Vector3) -> bool:
	var c := head_point()
	var r := data.head_radius * (model.skeleton.global_transform.basis.get_scale().y if model and model.skeleton else 1.0)
	return HeadZone.line_hits(at, dir, c, r)


## Retourne true si ce coup élimine le héros.
func take_hit(amount: int, _at: Vector3, attacker: Node = null) -> bool:
	if not alive or safe:
		return false
	if data.frontal_armor > 0.0 and attacker is Node3D:
		var to: Vector3 = attacker.global_position - global_position
		to.y = 0.0
		if to.length() > 0.01 and forward_flat().angle_to(to.normalized()) < deg_to_rad(60.0):
			amount = roundi(amount * (1.0 - data.frontal_armor))
	if attacker:
		_recent_attackers[attacker] = Time.get_ticks_msec()
	if _mark_t > 0.0:
		amount = roundi(amount * MARK_BONUS)
	var blocked := 0
	if is_guarding() and amount > 0:
		blocked = roundi(amount * data.guard_block)
		amount -= blocked
	var absorbed := mini(amount, floori(shield))
	shield -= absorbed
	amount -= absorbed
	hp = maxi(0, hp - amount)
	_log_damage(amount + absorbed, attacker)
	damaged.emit(amount + absorbed, attacker)
	if blocked > 0:
		_on_parry(blocked, attacker)
	if hp == 0:
		_die(attacker)
		return true
	return false


func _log_damage(amount: int, attacker: Node) -> void:
	if amount <= 0:
		return
	var now := Time.get_ticks_msec()
	var src: String = attacker.get("dealing_source") if attacker and attacker.get("dealing_source") != null else ""
	var head: bool = attacker.get("dealing_headshot") == true if attacker else false
	_damage_log.append([now, attacker, amount, src, head])
	while _damage_log.size() > 0 and now - int(_damage_log[0][0]) > RECAP_WINDOW_MS:
		_damage_log.pop_front()


## Récap de mort : le coup fatal (attaquant, arme ou capacité, tête ?) et, par ennemi, les dégâts
## reçus pendant les 10 dernières secondes (détaillés par source), du plus au moins dangereux.
func _build_death_recap(killer: Node) -> Dictionary:
	var now := Time.get_ticks_msec()
	var per := {}
	for e in _damage_log:
		if now - int(e[0]) > RECAP_WINDOW_MS:
			continue
		var who: Node = e[1] if is_instance_valid(e[1]) else null
		var key: Variant = who if who else "zone"
		if not per.has(key):
			per[key] = {attacker = who, total = 0, sources = {}, heads = 0}
		var line: Dictionary = per[key]
		line.total += int(e[2])
		var src: String = e[3] if e[3] != "" else ("Zone ennemie" if who == null else "Capacité")
		line.sources[src] = int(line.sources.get(src, 0)) + int(e[2])
		if e[4]:
			line.heads += 1
	var lines := per.values()
	lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.total > b.total)
	var last: Array = _damage_log.back() if _damage_log.size() > 0 else []
	return {
		killer = killer,
		final_source = (last[3] if last.size() > 0 and last[3] != "" else ""),
		final_headshot = last.size() > 0 and last[4] == true,
		lines = lines,
		total = lines.reduce(func(acc: int, l: Dictionary) -> int: return acc + l.total, 0),
	}


func _die(killer: Node) -> void:
	Game.mark("mort de " + display_name)
	death_recap = _build_death_recap(killer)
	_damage_log.clear()
	alive = false
	_mark_t = 0.0
	if ult_fx:
		ult_fx.stop()
	if _revealed and model:
		_revealed = false
		model.set_revealed(false)
	_pending.clear()
	if is_guarding():
		end_guard()
	for ability in abilities.values():
		if ability and ability.has_method("cancel"):
			ability.cancel()
	collision_layer = 0 # après les annulations, qui rétablissent les collisions normales
	collision_mask = 1
	if model:
		model.set_dead(true)
	Fx.elimination(aim_point(), data.color)
	Sfx.play_hero(self, "death", -3.0)
	died.emit(self, killer)


## Soin reçu. Le soigneur gagne de la charge d'ultime ; s'il a le passif « bouclier », le soin en
## trop devient un bouclier temporaire.
func heal(amount: float, healer: Node = null) -> void:
	if not alive or amount <= 0.0:
		return
	_heal_frac += amount
	var whole := floori(_heal_frac)
	if whole <= 0:
		return
	_heal_frac -= whole
	var applied := mini(whole, data.max_hp - hp)
	hp += applied
	var overflow := whole - applied
	var shielded := 0
	if healer and overflow > 0 and healer.data.overheal_max > 0:
		var before := shield
		# Plafond du bouclier de soin, sans rogner un bouclier plus grand déjà présent (ultime de Doc Fizz)
		shield = maxf(shield, minf(healer.data.overheal_max, shield + overflow))
		shielded = roundi(shield - before)
		_shield_age = 0.0
	if healer and healer != self and healer.get("ult_charge") != null:
		healer.ult_charge = minf(healer.data.ult_cost, healer.ult_charge + applied)
	if applied + shielded > 0:
		healed.emit(applied + shielded)
		_heal_fx += applied + shielded
		if _heal_fx >= 12:
			Fx.heal(aim_point(), clampi(_heal_fx / 8, 2, 12))
			_heal_fx = 0
		if healer and healer != self:
			_recent_healers[healer] = Time.get_ticks_msec()
	if healer and healer != self and applied + shielded > 0:
		healer.heal_confirmed.emit(self, applied + shielded)


## Renforcement temporaire : vitesse, dégâts, munitions illimitées (le chargeur est rempli tout de suite).
func start_buff(duration: float, speed_mult: float, damage_mult: float, infinite_ammo: bool, lifesteal := 0.0) -> void:
	_buff_lifesteal = lifesteal
	_buff_t = duration
	_buff_total = duration
	_buff_speed = speed_mult
	_buff_damage = damage_mult
	_buff_ammo = infinite_ammo
	if infinite_ammo and weapon:
		weapon.refill()


func end_buff() -> void:
	_buff_t = 0.0


func buff_left() -> float:
	return _buff_t


func buff_ratio() -> float:
	return _buff_t / _buff_total if _buff_total > 0.0 else 0.0


func has_infinite_ammo() -> bool:
	return _buff_t > 0.0 and _buff_ammo


# ---------------------------------------------------------------- Garde (Gong)
## La garde dure tant que la touche est maintenue, au plus data.guard_duration secondes. Elle réduit
## les dégâts reçus ; les dégâts parés deviennent du bouclier (plafonné par garde).
func _update_guard(delta: float) -> void:
	_guard_cd = maxf(0.0, _guard_cd - delta)
	_riposte_t = maxf(0.0, _riposte_t - delta)
	_guard_flash = maxf(0.0, _guard_flash - delta)
	var held: bool = controller != null and controller.has_method("is_guard_held") and controller.is_guard_held()
	var blocked_now := _stun_t > 0.0 or _knock_t > 0.0 or _movement_overridden()
	if is_guarding():
		_guard_t += delta
		if not held or _guard_t >= data.guard_duration or blocked_now:
			end_guard()
	elif held and _guard_rearm and _guard_cd <= 0.0 and not blocked_now:
		_guard_t = 0.0
		_guard_gained = 0.0
		_guard_parried = false
		_guard_rearm = false
		_pending.erase(&"fire")
		Sfx.play_hero(self, "barrier_up", -8.0)
		_set_guard_visual(true)
		guard_changed.emit(true)
	if not held:
		_guard_rearm = true
	if _guard_fx and _guard_fx.visible:
		var pulse := 1.0 + _guard_flash * 0.6
		_guard_fx.scale = Vector3.ONE * pulse
		var m := _guard_fx.material_override as ShaderMaterial
		# Plus discrète sur son propre héros (ne pas gêner la vue)
		var base := 0.2 if Sfx.is_local(self) else 0.45
		m.set_shader_parameter("strength", base * (1.0 - 0.4 * guard_ratio_used()) + _guard_flash * 3.0)


func end_guard() -> void:
	if not is_guarding():
		return
	_guard_t = -1.0
	_guard_cd = data.guard_cooldown
	if _guard_gained > 0.0:
		hold_shield(3.0) # le bouclier gagné tient encore 3 s après la garde
	if _guard_parried and alive and data.guard_riposte_time > 0.0:
		# Riposte : la garde a paré au moins un coup, les frappes s'accélèrent un moment
		_riposte_t = data.guard_riposte_time
		Sfx.play_hero(self, "charge", -8.0)
	_set_guard_visual(false)
	guard_changed.emit(false)


## Multiplicateur du délai entre deux tirs ou coups (< 1 pendant la riposte).
func fire_interval_mult() -> float:
	return 1.0 / data.guard_riposte_rate if _riposte_t > 0.0 else 1.0


## Riposte en cours : part de la durée restante (0 = pas de riposte).
func riposte_ratio() -> float:
	return _riposte_t / data.guard_riposte_time if _riposte_t > 0.0 and data.guard_riposte_time > 0.0 else 0.0


func is_guarding() -> bool:
	return _guard_t >= 0.0


func guard_cooldown_left() -> float:
	return _guard_cd


## Part de la durée de garde déjà utilisée (0 → 1).
func guard_ratio_used() -> float:
	return clampf(_guard_t / data.guard_duration, 0.0, 1.0) if is_guarding() else 0.0


func _movement_overridden() -> bool:
	for ability in abilities.values():
		if ability and ability.overrides_movement():
			return true
	return false


func _on_parry(blocked: int, attacker: Node) -> void:
	var gain := minf(blocked * data.guard_shield_ratio, data.guard_shield_max - _guard_gained)
	if gain > 0.0:
		_guard_gained += gain
		shield += gain
		hold_shield(3.0)
		healed.emit(roundi(gain))
	_guard_flash = 0.12
	_guard_parried = true
	var now := Time.get_ticks_msec()
	if now - _parry_sound_ms > 110:
		_parry_sound_ms = now
		Sfx.play_hero(self, "brick_impact", -5.0)
	parried.emit(blocked, attacker)


const GUARD_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.2, 1.0);
uniform float strength = 0.55;
void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float bands = 0.75 + 0.25 * sin(UV.y * 40.0 - TIME * 6.0);
	ALBEDO = tint.rgb;
	ALPHA = clamp(pow(rim, 3.0) * strength * bands * 1.6, 0.0, 1.0);
}
"""


## Aura dorée autour du héros pendant la garde (créée au premier usage).
func _set_guard_visual(on: bool) -> void:
	if model:
		model.set_guard(on)
	if _guard_fx == null:
		if not on:
			return
		var mesh := SphereMesh.new()
		mesh.radius = data.body_radius + 0.35
		mesh.height = data.body_height + 0.2
		mesh.radial_segments = 20
		mesh.rings = 10
		var shader := Shader.new()
		shader.code = GUARD_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = shader
		_guard_fx = MeshInstance3D.new()
		_guard_fx.mesh = mesh
		_guard_fx.material_override = mat
		_guard_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_guard_fx.position = Vector3.UP * (data.body_height * 0.55)
		add_child(_guard_fx)
	_guard_fx.visible = on


## Empêche le bouclier de s'épuiser pendant encore « hold » secondes.
func hold_shield(hold: float) -> void:
	_shield_age = minf(_shield_age, 3.0 - hold)


## PV supplémentaires temporaires (bouclier), qui tiennent « hold » secondes avant de s'épuiser.
func add_shield(amount: float, hold: float) -> void:
	shield += amount
	_shield_age = 3.0 - hold
	healed.emit(roundi(amount))


func apply_slow(amount: float, duration: float) -> void:
	if data.steady:
		return # pied marin
	_slow = maxf(_slow if _slow_t > 0.0 else 0.0, amount)
	_slow_t = maxf(_slow_t, duration)


func apply_stun(duration: float) -> void:
	_stun_t = maxf(_stun_t, duration)
	_pending.clear()


## Tiré par un grappin jusqu'à `point` (au plus `duration` secondes). Interrompt les aptitudes de
## déplacement en cours.
func pull_to(point: Vector3, duration: float) -> void:
	if data.steady or not alive:
		return
	_pull_to = point
	_pulled_t = duration
	_pending.clear()
	for ability in abilities.values():
		if ability and ability.is_active() and ability.overrides_movement():
			ability.cancel()


## Repéré pendant `duration` secondes : visible à travers les murs par l'équipe adverse, dégâts subis +15 %.
func mark(duration: float) -> void:
	if alive:
		_mark_t = maxf(_mark_t, duration)


func is_marked() -> bool:
	return _mark_t > 0.0


func is_scoped() -> bool:
	return _scoped and alive


## Multiplicateur des dégâts de l'arme (visée à la lunette).
func weapon_damage_mult() -> float:
	return data.scope_damage_mult if is_scoped() else 1.0


func is_pulled() -> bool:
	return _pulled_t > 0.0


## `force` : projection qui s'applique même au passif « pied marin » (zone protégée des bases).
func knockback(impulse: Vector3, force := false) -> void:
	if data.steady and not force:
		return # pied marin
	velocity = impulse
	_knock_t = 0.35


## Vrai si `who` a blessé ce héros, ou soigné `killer`, dans les `window_ms` dernières millisecondes
## (règle de l'assistance d'élimination).
func assisted_by(who: Node, killer: Node, window_ms := 6000) -> bool:
	var now := Time.get_ticks_msec()
	if now - _recent_attackers.get(who, -100000) <= window_ms:
		return true
	if killer and killer.get("_recent_healers") != null:
		return now - killer._recent_healers.get(who, -100000) <= window_ms
	return false


func is_stunned() -> bool:
	return _stun_t > 0.0


## Réapparition : PV pleins, munitions pleines, l'ultime est conservé.
func respawn(at: Vector3, facing_yaw: float) -> void:
	alive = true
	hp = data.max_hp
	_recent_attackers.clear()
	shield = 0.0
	_slow_t = 0.0
	_stun_t = 0.0
	_knock_t = 0.0
	_pulled_t = 0.0
	_mark_t = 0.0
	_buff_t = 0.0
	_guard_cd = 0.0
	if pending_data:
		change_hero(pending_data)
		pending_data = null
	collision_layer = 2
	collision_mask = base_mask()
	velocity = Vector3.ZERO
	global_position = at
	rotation.y = facing_yaw
	if rig:
		rig.yaw = facing_yaw
		rig.pitch = 0.0
	weapon.refill()
	reset_physics_interpolation()
	if model:
		model.set_dead(false)
	Fx.respawn(at, Teams.color_for(team, Game.player_team))
	Game.mark("réapparition")
	respawned.emit()


func _build_body() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = data.body_radius
	capsule.height = data.body_height
	shape.shape = capsule
	shape.position.y = data.body_height * 0.5
	add_child(shape)

	if data.model_scene:
		model = HeroModel.new()
		model.hero = self
		add_child(model)
		model.setup(data.model_scene, data.outfit_script)
		if profile_skin:
			model.apply_skin(Profile.SKINS[Profile.skin_for(data.resource_path.get_file().get_basename())])
		model.position.y = data.model_lift
		model.scale = Vector3.ONE * data.model_scale
		return
	# Capsule de prototypage en attendant le modèle 3D.
	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.4
	body_mesh.height = 1.8
	body.mesh = body_mesh
	body.position.y = 0.9
	body.material_override = Palette.toon(data.color)
	add_child(body)

	var visor := MeshInstance3D.new()
	var visor_mesh := BoxMesh.new()
	visor_mesh.size = Vector3(0.5, 0.16, 0.12)
	visor.mesh = visor_mesh
	visor.position = Vector3(0.0, 1.5, -0.35)
	visor.material_override = Palette.toon(Palette.HERO_DARK)
	add_child(visor)

	var gun := MeshInstance3D.new()
	var gun_mesh := BoxMesh.new()
	gun_mesh.size = Vector3(0.12, 0.14, 0.6)
	gun.mesh = gun_mesh
	gun.position = Vector3(0.42, 1.2, -0.32)
	gun.material_override = Palette.toon(Palette.HERO_DARK)
	add_child(gun)
