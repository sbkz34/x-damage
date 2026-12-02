extends CharacterBody3D
## Héros de test (phase 0) : déplacement, saut, dash (aptitude 1) et arme hitscan.
## Règles de réactivité :
## - les actions partent à l'appui et sont mémorisées 100 ms si elles ne peuvent pas partir tout de suite ;
## - le premier tir part dans l'événement d'entrée lui-même, avec flash, son et indicateur dans la même image ;
## - la physique tourne à 120 Hz, interpolée pour l'affichage.

const Palette := preload("res://scripts/core/palette.gd")
const CameraRig := preload("res://scripts/player/camera_rig.gd")

signal fired(hit: bool, killed: bool)

const MOVE_SPEED := 6.0
const GROUND_ACCEL := 70.0
const AIR_ACCEL := 22.0
const GRAVITY := 20.0
const JUMP_VELOCITY := 7.2
const COYOTE_TIME := 0.1
const BUFFER_MS := 100

const DASH_SPEED := 17.0
const DASH_TIME := 0.16
const DASH_COOLDOWN := 3.0

const FIRE_INTERVAL := 0.1 ## 10 tirs par seconde
const DAMAGE := 20
const RANGE := 150.0

var rig: CameraRig
var dash_cooldown_left := 0.0

var _jump_pressed_ms := -100000
var _dash_pressed_ms := -100000
var _coyote := 0.0
var _dash_left := 0.0
var _dash_velocity := Vector3.ZERO
var _fire_cd := 0.0
var _muzzle: MeshInstance3D
var _muzzle_t := 0.0
var _impact: MeshInstance3D
var _impact_t := 0.0
var _shot_sound: AudioStreamPlayer


func _ready() -> void:
	_build_body()
	_build_feedback()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("jump"):
		_jump_pressed_ms = Time.get_ticks_msec()
	elif event.is_action_pressed("ability_1"):
		_dash_pressed_ms = Time.get_ticks_msec()
	elif event.is_action_pressed("fire"):
		_try_fire()


func _process(delta: float) -> void:
	_fire_cd -= delta
	if Input.is_action_pressed("fire") and _fire_cd <= 0.0:
		_try_fire()
	if _muzzle_t > 0.0:
		_muzzle_t -= delta
		_muzzle.visible = _muzzle_t > 0.0
	if _impact_t > 0.0:
		_impact_t -= delta
		_impact.visible = _impact_t > 0.0


func _physics_process(delta: float) -> void:
	var yaw := rig.yaw if rig else rotation.y
	rotation.y = yaw # le héros regarde toujours là où l'on vise
	var input := Controls.get_move()
	var wish := Basis(Vector3.UP, yaw) * Vector3(input.x, 0.0, input.y) * MOVE_SPEED
	var now := Time.get_ticks_msec()
	var on_floor := is_on_floor()

	_coyote = COYOTE_TIME if on_floor else maxf(0.0, _coyote - delta)
	dash_cooldown_left = maxf(0.0, dash_cooldown_left - delta)

	if now - _dash_pressed_ms <= BUFFER_MS and dash_cooldown_left <= 0.0:
		_dash_pressed_ms = -100000
		var dir := wish.normalized() if wish.length() > 0.1 else -global_basis.z
		dir.y = 0.0
		_dash_velocity = dir.normalized() * DASH_SPEED
		_dash_left = DASH_TIME
		dash_cooldown_left = DASH_COOLDOWN

	if _dash_left > 0.0:
		_dash_left -= delta
		velocity = _dash_velocity
	else:
		var accel := GROUND_ACCEL if on_floor else AIR_ACCEL
		var h := Vector2(velocity.x, velocity.z).move_toward(Vector2(wish.x, wish.z), accel * delta)
		velocity.x = h.x
		velocity.z = h.y
		if not on_floor:
			velocity.y -= GRAVITY * delta
		if now - _jump_pressed_ms <= BUFFER_MS and _coyote > 0.0:
			_jump_pressed_ms = -100000
			_coyote = 0.0
			velocity.y = JUMP_VELOCITY

	move_and_slide()


func _try_fire() -> void:
	if _fire_cd > 0.0 or rig == null:
		return
	_fire_cd = FIRE_INTERVAL
	var from := rig.aim_origin()
	var query := PhysicsRayQueryParameters3D.create(from, from + rig.aim_direction() * RANGE)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var hit_target := false
	var killed := false
	if not hit.is_empty():
		var collider: Object = hit.collider
		if collider.has_method("take_hit"):
			hit_target = true
			killed = collider.take_hit(DAMAGE, hit.position)
		_impact.global_position = hit.position
		_impact.visible = true
		_impact_t = 0.06
	# Retour immédiat dans la même image : flash, son, indicateur de touche.
	_muzzle.visible = true
	_muzzle_t = 0.05
	_shot_sound.play()
	fired.emit(hit_target, killed)


func _build_body() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)

	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.4
	body_mesh.height = 1.8
	body.mesh = body_mesh
	body.position.y = 0.9
	body.material_override = Palette.toon(Palette.HERO)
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


func _build_feedback() -> void:
	_muzzle = MeshInstance3D.new()
	var flash := SphereMesh.new()
	flash.radius = 0.12
	flash.height = 0.24
	_muzzle.mesh = flash
	_muzzle.material_override = Palette.toon(Palette.FLASH, true)
	_muzzle.position = Vector3(0.42, 1.2, -0.7)
	_muzzle.visible = false
	add_child(_muzzle)

	_impact = MeshInstance3D.new()
	var spark := SphereMesh.new()
	spark.radius = 0.08
	spark.height = 0.16
	_impact.mesh = spark
	_impact.material_override = Palette.toon(Palette.FLASH, true)
	_impact.top_level = true
	_impact.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_impact.visible = false
	add_child(_impact)

	_shot_sound = AudioStreamPlayer.new()
	_shot_sound.stream = _make_shot_sound()
	_shot_sound.max_polyphony = 4
	_shot_sound.volume_db = -6.0
	add_child(_shot_sound)


## Petit « clac » généré par code (aucun fichier audio pour la phase 0).
static func _make_shot_sound() -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * 0.05)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in count:
		var envelope := pow(1.0 - float(i) / count, 4.0)
		var sample := (rng.randf_range(-1.0, 1.0) * 0.6 + sin(i * 0.35) * 0.4) * envelope
		data.encode_s16(i * 2, int(sample * 22000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav
