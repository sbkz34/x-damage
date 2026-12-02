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

signal hit_confirmed(killed: bool)
signal ability_used(slot: StringName)

const GROUND_ACCEL := 70.0
const AIR_ACCEL := 22.0
const GRAVITY := 20.0
const COYOTE_TIME := 0.1
const BUFFER_MS := 100
const SLOTS: Array[StringName] = [&"ability_1", &"ability_2", &"ultimate"]

var data: HeroData
var rig: CameraRig
var weapon: Weapon
var model: HeroModel ## modèle 3D animé (null = capsule de prototypage)
var abilities := {} ## slot -> brique d'aptitude
var hp := 0
var ult_charge := 0.0

var _jump_pressed_ms := -100000
var _pending := {} ## slot -> instant de l'appui (ms), pour le tampon d'entrée
var _coyote := 0.0
var _air_jumps_left := 0


func _ready() -> void:
	if data == null:
		data = load("res://heroes/zip.tres")
	hp = data.max_hp
	collision_layer = 2 # personnages
	collision_mask = 1 | 2 # décor + personnages
	_build_body()
	weapon = Weapon.new()
	weapon.data = data.weapon
	weapon.hero = self
	add_child(weapon)
	abilities[&"ability_1"] = AbilityFactory.create(data.ability_1, self)
	abilities[&"ability_2"] = AbilityFactory.create(data.ability_2, self)
	abilities[&"ultimate"] = AbilityFactory.create(data.ultimate, self)
	if model:
		weapon.reload_started.connect(model.play_reload)
		ability_used.connect(func(slot: StringName) -> void:
			if slot == &"ability_2":
				model.play_throw())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("jump"):
		_jump_pressed_ms = Time.get_ticks_msec()
	elif event.is_action_pressed("fire"):
		weapon.trigger()
	elif event.is_action_pressed("reload"):
		weapon.start_reload()
	else:
		for slot in SLOTS:
			if event.is_action_pressed(slot):
				_pending[slot] = Time.get_ticks_msec()


func _physics_process(delta: float) -> void:
	rotation.y = rig.yaw if rig else rotation.y # le héros regarde là où l'on vise
	var now := Time.get_ticks_msec()
	ult_charge = minf(data.ult_cost, ult_charge + data.ult_passive_rate * delta)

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
				ability.activate()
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
	var wish := wish_direction() * data.move_speed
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
	var input := Controls.get_move()
	var yaw := rig.yaw if rig else rotation.y
	return Basis(Vector3.UP, yaw) * Vector3(input.x, 0.0, input.y)


func forward_flat() -> Vector3:
	var yaw := rig.yaw if rig else rotation.y
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func can_shoot() -> bool:
	var ult = abilities.get(&"ultimate")
	return not (ult and ult.is_active())


## Bout du canon, position lissée (affichage) : point de départ des projectiles.
func muzzle_position() -> Vector3:
	if model and model.gun_tip:
		return model.gun_tip.get_global_transform_interpolated().origin
	return get_global_transform_interpolated() * Weapon.MUZZLE


func ult_ratio() -> float:
	return ult_charge / data.ult_cost if data.ult_cost > 0.0 else 1.0


## Point d'entrée unique des dégâts infligés par ce héros : charge l'ultime et confirme la touche.
func deal_damage(target: Object, amount: int, at: Vector3) -> void:
	var killed: bool = target.take_hit(amount, at)
	var ult = abilities.get(&"ultimate")
	if not (ult and ult.is_active()):
		ult_charge = minf(data.ult_cost, ult_charge + amount)
	hit_confirmed.emit(killed)


func _build_body() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)

	if data.model_scene:
		model = HeroModel.new()
		model.hero = self
		add_child(model)
		model.setup(data.model_scene, data.outfit_script)
		model.position.y = data.model_lift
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
