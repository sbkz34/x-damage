extends Node3D
## Arme principale : tir (hitscan ou projectiles), chargeur, rechargement, retour visuel et sonore.
## Le premier tir part dans l'événement d'entrée ; flash et son dans la même image.

const Palette := preload("res://scripts/core/palette.gd")
const Projectile := preload("res://scripts/weapons/projectile.gd")
const Sfx := preload("res://scripts/core/sfx.gd")
const Teams := preload("res://scripts/core/teams.gd")

signal shot
signal reload_started

const MUZZLE := Vector3(0.42, 1.2, -0.7) ## position du canon par rapport au héros

var combo_step := 0 ## corps à corps : 0 = gauche, 1 = droite, 2 = crochet
var _last_melee_ms := -100000
var last_interval := 0.4 ## délai avant le coup suivant, fixé au dernier coup (sert à caler l'animation)
var data: WeaponData
var hero: Node
var ammo := 0
var reload_left := 0.0

var _fire_cd := 0.0
var _muzzle: MeshInstance3D
var _muzzle_t := 0.0
var _impact: MeshInstance3D
var _impact_t := 0.0
var _tracers: Array[MeshInstance3D] = []
var _tracer_i := 0
var _sound: Node ## AudioStreamPlayer (joueur) ou AudioStreamPlayer3D (autres héros), créé au premier tir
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

	var beam := BoxMesh.new()
	beam.size = Vector3.ONE
	var beam_mat := Palette.toon(data.projectile_color.lerp(Color.WHITE, 0.35), true)
	for i in 4:
		var t := MeshInstance3D.new()
		t.mesh = beam
		t.material_override = beam_mat
		t.top_level = true
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		t.visible = false
		add_child(t)
		_tracers.append(t)



func is_reloading() -> bool:
	return reload_left > 0.0


func trigger() -> void:
	_try_fire(false)


func start_reload() -> void:
	if reload_left > 0.0 or ammo >= data.magazine:
		return
	reload_left = data.reload_time
	Sfx.play_hero(hero, "reload", -6.0)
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
	for t in _tracers:
		if t.visible:
			var left: float = t.get_meta("left") - delta
			t.set_meta("left", left)
			t.visible = left > 0.0


## held = tir maintenu (la cadence s'accumule) ; sinon nouvel appui (le délai repart de zéro).
func _try_fire(held: bool) -> bool:
	if _fire_cd > 0.0 or reload_left > 0.0 or hero.rig == null or not hero.can_shoot():
		return false
	if data.kind == WeaponData.Kind.MELEE:
		# Corps à corps : pas de munitions. Enchaînement gauche, droite, crochet (plus fort, plus lent).
		var now := Time.get_ticks_msec()
		combo_step = (combo_step + 1) % 3 if now - _last_melee_ms < 900 and data.combo_finisher > 0.0 else 0
		_last_melee_ms = now
		var interval := data.fire_interval * (1.35 if combo_step == 2 else 0.92) if data.combo_finisher > 0.0 else data.fire_interval
		interval *= hero.fire_interval_mult()
		last_interval = interval
		_fire_cd = (_fire_cd + interval) if held else interval
		_melee()
		return true
	if ammo <= 0:
		start_reload()
		return false
	var shot_interval: float = data.fire_interval * hero.fire_interval_mult()
	last_interval = shot_interval
	_fire_cd = (_fire_cd + shot_interval) if held else shot_interval
	if not hero.has_infinite_ammo():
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
	query.collision_mask = 1 | 2 | 4 # décor, personnages, murs (pas les portes ni les rideaux des bases)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var aim_point: Vector3 = hit.position if not hit.is_empty() else cam_origin + cam_dir * data.max_range

	if data.kind == WeaponData.Kind.HITSCAN:
		# Touche instantanée : le rayon part de la caméra (ce que vise le réticule), avec la dispersion de l'arme.
		# Plusieurs plombs (tromblon) : chacun a sa propre dispersion ; 3 traçantes au plus.
		for i in maxi(data.pellets, 1):
			if data.spread_deg > 0.0:
				query.to = cam_origin + _apply_spread(cam_dir) * data.max_range
				hit = get_world_3d().direct_space_state.intersect_ray(query)
			var end: Vector3 = hit.position if not hit.is_empty() else query.to
			if not hit.is_empty():
				apply_hit(hit.collider, hit.position, (query.to - query.from).normalized())
			if i < 3:
				_tracer(hero.muzzle_position(), end)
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
	_play_shot()
	shot.emit()


func _play_shot() -> void:
	if _sound == null:
		if Sfx.is_local(hero):
			var p := AudioStreamPlayer.new()
			p.volume_db = data.shot_volume_db
			_sound = p
		else:
			var p3 := AudioStreamPlayer3D.new()
			p3.volume_db = data.shot_volume_db
			p3.unit_size = 10.0
			p3.max_distance = 60.0
			_sound = p3
		_sound.stream = Sfx.stream(data.shot_sound)
		_sound.max_polyphony = 4
		add_child(_sound)
	_sound.play()


## Coup au corps à corps : touche chaque ennemi dans le cône devant le réticule, à portée de bras,
## sans mur entre les deux.
func _melee() -> void:
	var origin: Vector3 = hero.aim_point()
	var fwd: Vector3 = hero.rig.aim_direction()
	var finisher: bool = data.combo_finisher > 0.0 and combo_step == 2
	if data.lunge > 0.0 and hero.is_on_floor():
		# Petit bond vers l'avant : aide à rester au contact
		var flat := Vector3(fwd.x, 0.0, fwd.z).normalized()
		hero.velocity += flat * data.lunge * (1.5 if finisher else 1.0)
	var space := get_world_3d().direct_space_state
	for node in get_tree().get_nodes_in_group("damageable"):
		if node == hero or not node.is_targetable() or not Teams.are_enemies(hero, node):
			continue
		var to: Vector3 = node.aim_point() - origin
		var d := to.length()
		if d > data.max_range + 0.4:
			continue
		if d > 0.4 and rad_to_deg(fwd.angle_to(to)) > data.melee_arc_deg:
			continue
		var q := PhysicsRayQueryParameters3D.create(origin, node.aim_point())
		q.collision_mask = 1 | 4
		q.exclude = [hero.get_rid()]
		if not space.intersect_ray(q).is_empty():
			continue
		if finisher:
			# Crochet : plus de dégâts, repousse
			hero.deal_damage(node, roundi(data.damage * data.combo_finisher * hero.weapon_damage_mult()), node.aim_point(), false, data.display_name)
			if node.has_method("knockback"):
				node.knockback(Vector3(to.x, 0.0, to.z).normalized() * 7.0 + Vector3.UP * 3.0)
			show_impact(node.aim_point() - to.normalized() * 0.3)
			if data.impact_sound != "":
				Sfx.play_3d(hero, data.impact_sound, node.aim_point(), data.impact_volume_db + 3.0)
		else:
			apply_hit(node, node.aim_point() - to.normalized() * 0.3)
	_play_shot() # l'animation du coup suit le signal « shot » (direct et crochet en alternance)
	shot.emit()


## Effet d'une touche (balle hitscan ou projectile) : soin d'un allié ou dégâts, dégâts de zone, impact, son.
## `dir` : direction du tir (sert à savoir s'il passe par la tête ; zéro = pas de tir à la tête).
func apply_hit(collider: Object, at: Vector3, dir := Vector3.ZERO) -> void:
	if data.heal > 0 and collider.has_method("heal") and not Teams.are_enemies(hero, collider):
		collider.heal(data.heal, hero)
	elif collider.has_method("take_hit"):
		var head: bool = data.headshot_mult > 1.0 and dir != Vector3.ZERO and collider.has_method("is_head_hit") \
			and Teams.are_enemies(hero, collider) and collider.is_head_hit(at, dir)
		hero.deal_damage(collider, roundi(data.damage * hero.weapon_damage_mult() * (data.headshot_mult if head else 1.0)), at, head, data.display_name)
		if data.hit_slow > 0.0 and collider.has_method("apply_slow") and Teams.are_enemies(hero, collider):
			collider.apply_slow(data.hit_slow, data.hit_slow_time)
	if data.splash_radius > 0.0:
		for node in get_tree().get_nodes_in_group("damageable"):
			if node == collider or not node.is_targetable() or not Teams.are_enemies(hero, node):
				continue
			var dist := at.distance_to(node.aim_point())
			if dist <= data.splash_radius:
				var ratio := data.splash_ratio * (1.0 - 0.5 * dist / data.splash_radius)
				hero.deal_damage(node, roundi(data.damage * ratio), node.aim_point(), false, data.display_name)
	show_impact(at)
	if data.impact_sound != "":
		Sfx.play_3d(hero.get_parent(), data.impact_sound, at, data.impact_volume_db)


## Traînée lumineuse très brève entre le canon et le point touché (réserve de quelques traits réutilisés).
func _tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.3:
		return
	var t: MeshInstance3D = _tracers[_tracer_i]
	_tracer_i = (_tracer_i + 1) % _tracers.size()
	var dir := (to - from) / length
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var basis := Basis.looking_at(dir, up)
	var width := clampf(data.projectile_size * 0.12, 0.03, 0.1)
	t.global_transform = Transform3D(basis.scaled(Vector3(width, width, length)), from.lerp(to, 0.5))
	t.visible = true
	t.set_meta("left", 0.045)


func _apply_spread(dir: Vector3) -> Vector3:
	if data.spread_deg <= 0.0:
		return dir
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir).normalized()
	var r := deg_to_rad(data.spread_deg) * sqrt(_rng.randf())
	var a := _rng.randf() * TAU
	return (dir + side * tan(r) * cos(a) + up * tan(r) * sin(a)).normalized()

