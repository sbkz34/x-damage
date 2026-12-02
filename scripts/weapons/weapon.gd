extends Node3D
## Arme principale : tir (hitscan ou projectiles), chargeur, rechargement, retour visuel et sonore.
## Le premier tir part dans l'événement d'entrée ; flash et son dans la même image.

const Palette := preload("res://scripts/core/palette.gd")
const Projectile := preload("res://scripts/weapons/projectile.gd")

signal shot
signal reload_started

const MUZZLE := Vector3(0.42, 1.2, -0.7) ## position du canon par rapport au héros

var data: WeaponData
var hero: Node
var ammo := 0
var reload_left := 0.0

var _fire_cd := 0.0
var _muzzle: MeshInstance3D
var _muzzle_t := 0.0
var _impact: MeshInstance3D
var _impact_t := 0.0
var _sound: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	ammo = data.magazine
	_muzzle = MeshInstance3D.new()
	var flash := SphereMesh.new()
	flash.radius = 0.12
	flash.height = 0.24
	_muzzle.mesh = flash
	_muzzle.material_override = Palette.toon(Palette.FLASH, true)
	_muzzle.top_level = true
	_muzzle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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

	_sound = AudioStreamPlayer.new()
	_sound.stream = _make_shot_sound()
	_sound.max_polyphony = 4
	_sound.volume_db = -6.0
	add_child(_sound)


func is_reloading() -> bool:
	return reload_left > 0.0


func trigger() -> void:
	_try_fire(false)


func start_reload() -> void:
	if reload_left > 0.0 or ammo >= data.magazine:
		return
	reload_left = data.reload_time
	reload_started.emit()


func refill() -> void:
	ammo = data.magazine
	reload_left = 0.0


func show_impact(at: Vector3) -> void:
	_impact.global_position = at
	_impact.visible = true
	_impact_t = 0.06


func _process(delta: float) -> void:
	_fire_cd = maxf(_fire_cd - delta, -delta) # jamais de rafale « en retard » après une pause
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			reload_left = 0.0
			ammo = data.magazine
	# Tir maintenu : cadence exacte quel que soit le framerate (plusieurs tirs par image si besoin).
	var guard := 0
	while hero.controller and hero.controller.is_fire_held() and _fire_cd <= 0.0 and guard < 3:
		guard += 1
		if not _try_fire(true):
			break
	if _muzzle_t > 0.0:
		_muzzle_t -= delta
		_muzzle.visible = _muzzle_t > 0.0
	if _impact_t > 0.0:
		_impact_t -= delta
		_impact.visible = _impact_t > 0.0


## held = tir maintenu (la cadence s'accumule) ; sinon nouvel appui (le délai repart de zéro).
func _try_fire(held: bool) -> bool:
	if _fire_cd > 0.0 or reload_left > 0.0 or hero.rig == null or not hero.can_shoot():
		return false
	if ammo <= 0:
		start_reload()
		return false
	_fire_cd = (_fire_cd + data.fire_interval) if held else data.fire_interval
	ammo -= 1
	_shoot()
	if ammo == 0:
		start_reload()
	return true


func _shoot() -> void:
	var rig = hero.rig
	var cam_origin: Vector3 = rig.aim_origin()
	var cam_dir: Vector3 = rig.aim_direction()
	var query := PhysicsRayQueryParameters3D.create(cam_origin, cam_origin + cam_dir * data.max_range)
	var exclude: Array[RID] = [hero.get_rid()]
	for h in get_tree().get_nodes_in_group("heroes"):
		if h != hero and h.get("team") == hero.team and data.heal <= 0:
			exclude.append(h.get_rid())
	for b in get_tree().get_nodes_in_group("barriers"):
		if b.team == hero.team:
			exclude.append(b.get_rid())
	query.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var aim_point: Vector3 = hit.position if not hit.is_empty() else cam_origin + cam_dir * data.max_range

	if data.kind == WeaponData.Kind.HITSCAN:
		if not hit.is_empty():
			if data.heal > 0 and hit.collider.has_method("heal") and hit.collider.get("team") == hero.team:
				hit.collider.heal(data.heal, hero)
			elif hit.collider.has_method("take_hit"):
				hero.deal_damage(hit.collider, data.damage, hit.position)
			show_impact(hit.position)
	else:
		# Le projectile part du canon et converge vers le point visé au centre de l'écran.
		var muzzle_pos: Vector3 = hero.muzzle_position()
		var dir := (aim_point - muzzle_pos).normalized()
		if dir.dot(cam_dir) < 0.5:
			dir = cam_dir
		dir = _apply_spread(dir)
		hero.get_parent().add_child(Projectile.make(muzzle_pos, dir * data.projectile_speed, data, hero))

	_muzzle.global_position = hero.muzzle_position()
	_muzzle.visible = true
	_muzzle_t = 0.05
	_sound.play()
	shot.emit()


func _apply_spread(dir: Vector3) -> Vector3:
	if data.spread_deg <= 0.0:
		return dir
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir).normalized()
	var r := deg_to_rad(data.spread_deg) * sqrt(_rng.randf())
	var a := _rng.randf() * TAU
	return (dir + side * tan(r) * cos(a) + up * tan(r) * sin(a)).normalized()


## Petit « clac » généré par code (aucun fichier audio pour l'instant).
static func _make_shot_sound() -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * 0.05)
	var data_bytes := PackedByteArray()
	data_bytes.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in count:
		var envelope := pow(1.0 - float(i) / count, 4.0)
		var sample := (rng.randf_range(-1.0, 1.0) * 0.6 + sin(i * 0.35) * 0.4) * envelope
		data_bytes.encode_s16(i * 2, int(sample * 22000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data_bytes
	return wav
