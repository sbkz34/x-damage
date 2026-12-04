extends Node3D
## Caméra 3e personne par-dessus l'épaule.
## Règles de réactivité :
## - la rotation est calculée à chaque image (_process), jamais au rythme de la physique ;
## - aucun lissage ni interpolation sur la visée : la valeur du stick est appliquée telle quelle ;
## - la position suit la position interpolée du héros, donc pas de saccade à 120 FPS.
## À la mort du joueur : kill cam (3 s, depuis le corps, tournée vers le tueur), puis vue spectateur
## sur un allié vivant (LB/RB pour changer) jusqu'à la réapparition.

const PIVOT_HEIGHT := 1.55
const SHOULDER := Vector3(0.6, 0.25, 3.2) ## décalage caméra (droite, haut, arrière)
const PITCH_MIN := -1.31 ## -75°
const PITCH_MAX := 1.22 ## 70°
const WALL_MARGIN := 0.25

const AimAssist := preload("res://scripts/player/aim_assist.gd")
const Teams := preload("res://scripts/core/teams.gd")
const KILLCAM_TIME := 3.0

enum View { PLAYER, KILLCAM, SPECTATE }

var target: CharacterBody3D ## héros du joueur
var yaw := 0.0
var pitch := -0.14
var _zoom := 0.0 ## lunette : 0 = vue normale, 1 = zoom complet
var camera: Camera3D
var view: View = View.PLAYER
var killer: Node3D = null ## pendant la kill cam
var spectated: Node3D = null ## pendant la vue spectateur
var _assist := AimAssist.new()
var _view_yaw := 0.0
var _view_pitch := 0.0
var _view_t := 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Passe avant tous les autres nœuds : le tir lit la direction de visée de cette image.
	process_priority = -100
	camera = Camera3D.new()
	camera.fov = 78.0
	camera.near = 0.05
	camera.far = 300.0
	add_child(camera)
	camera.current = true
	camera.fov = Settings.fov
	Settings.changed.connect(func() -> void: camera.fov = Settings.fov)
	if target:
		target.died.connect(_on_player_died)
		target.respawned.connect(func() -> void: view = View.PLAYER)


func _unhandled_input(event: InputEvent) -> void:
	# Souris (tests sur PC) : appliquée dès l'événement, sans attendre l'image suivante.
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var inv := -1.0 if Settings.invert_y else 1.0
		var zs := _zoom_sens()
		yaw -= deg_to_rad(event.relative.x * Settings.mouse_sens) * zs
		pitch -= deg_to_rad(event.relative.y * Settings.mouse_sens) * inv * zs
		pitch = clampf(pitch, PITCH_MIN, PITCH_MAX)
		_update_transform()


## Visée au doigt : appliquée dès l'événement de glissement, comme la souris.
func touch_look(relative: Vector2) -> void:
	if view != View.PLAYER:
		return
	var k := deg_to_rad(Settings.touch_sens / 100.0) * _zoom_sens()
	var inv := -1.0 if Settings.invert_y else 1.0
	yaw = wrapf(yaw - relative.x * k, -PI, PI)
	pitch = clampf(pitch - relative.y * k * inv, PITCH_MIN, PITCH_MAX)
	_update_transform()


## Allié suivant / précédent en vue spectateur (boutons tactiles).
func spectate_step(step: int) -> void:
	if view == View.SPECTATE:
		_start_spectate(step)


func _process(delta: float) -> void:
	if view != View.PLAYER:
		_zoom = 0.0
		camera.fov = Settings.fov
		if target and target.model and not target.model.visible and target.data.scope_fov > 0.0:
			target.model.visible = true
		_process_death_view(delta)
		return
	# Lunette (Mira) : zoom progressif, sensibilité réduite d'autant
	var scope: float = target.data.scope_fov
	_zoom = move_toward(_zoom, 1.0 if scope > 0.0 and target.is_scoped() else 0.0, delta * 7.0)
	camera.fov = lerpf(Settings.fov, scope, _zoom) if scope > 0.0 else Settings.fov
	if scope > 0.0 and target.model:
		target.model.visible = _zoom < 0.5 # en visée, le héros ne masque pas la vue
	var look := Vector2.ZERO if target.input_locked else Controls.get_look_stick()
	look *= _zoom_sens()
	var assist := _assist.process(camera, target, look,
		Controls.get_move(), Settings.aim_assist)
	look = assist.look
	var inv := -1.0 if Settings.invert_y else 1.0
	yaw = wrapf(yaw - look.x * deg_to_rad(Settings.sens_x_deg) * delta + assist.yaw, -PI, PI)
	pitch = clampf(pitch - look.y * inv * deg_to_rad(Settings.sens_y_deg) * delta + assist.pitch,
		PITCH_MIN, PITCH_MAX)
	_update_transform()


## Facteur de sensibilité en visée à la lunette (proportionnel au zoom).
func _zoom_sens() -> float:
	if _zoom <= 0.0 or target == null:
		return 1.0
	return lerpf(1.0, target.data.scope_fov / maxf(Settings.fov, 1.0), _zoom)


## Part du zoom de la lunette (0 → 1), pour l'interface.
func zoom_ratio() -> float:
	return _zoom


func aim_origin() -> Vector3:
	return camera.global_position


func aim_direction() -> Vector3:
	return -camera.global_basis.z


func _update_transform() -> void:
	if target:
		_place(target, yaw, pitch)


# ---------------------------------------------------------------- Kill cam et spectateur
func _on_player_died(_victim: Node, by: Node) -> void:
	_view_yaw = yaw
	_view_pitch = pitch
	if by is Node3D and by != target:
		killer = by
		view = View.KILLCAM
		_view_t = KILLCAM_TIME
	else:
		_start_spectate(0)


func _process_death_view(delta: float) -> void:
	if view == View.KILLCAM:
		_view_t -= delta
		if is_instance_valid(killer):
			var dir: Vector3 = killer.aim_point() - (target.global_position + Vector3.UP * target.data.camera_height)
			_turn_towards(atan2(-dir.x, -dir.z), atan2(dir.y, Vector2(dir.x, dir.z).length()) - 0.08, 5.0, delta)
		_place(target, _view_yaw, _view_pitch)
		if _view_t <= 0.0:
			_start_spectate(0)
		return
	# Spectateur
	if Input.is_action_just_pressed("ability_1"):
		_start_spectate(-1)
	elif Input.is_action_just_pressed("ability_2"):
		_start_spectate(1)
	if spectated == null or not spectated.alive:
		_start_spectate(0)
	if spectated and spectated.rig:
		_turn_towards(spectated.rig.yaw, spectated.rig.pitch, 10.0, delta)
		_place(spectated, _view_yaw, _view_pitch)
	else:
		_place(target, _view_yaw, _view_pitch)


## Passe à l'allié vivant suivant (step = -1 / 1) ou garde l'actuel s'il est en vie (step = 0).
func _start_spectate(step: int) -> void:
	view = View.SPECTATE
	var allies: Array[Node3D] = []
	for h in get_tree().get_nodes_in_group("heroes"):
		if h != target and h.alive and not Teams.are_enemies(target, h):
			allies.append(h)
	if allies.is_empty():
		spectated = null
		return
	var i := allies.find(spectated)
	if i < 0:
		i = 0
	else:
		i = wrapi(i + step, 0, allies.size())
	spectated = allies[i]


func _turn_towards(to_yaw: float, to_pitch: float, rate: float, delta: float) -> void:
	var k := minf(1.0, rate * delta)
	_view_yaw = lerp_angle(_view_yaw, to_yaw, k)
	_view_pitch = lerpf(_view_pitch, clampf(to_pitch, PITCH_MIN, PITCH_MAX), k)


func _place(subject: Node3D, at_yaw: float, at_pitch: float) -> void:
	var hd = subject.get("data")
	var height: float = hd.camera_height if hd else PIVOT_HEIGHT
	var distance: float = (hd.camera_distance if hd else SHOULDER.z) * Settings.cam_distance
	var pivot := subject.get_global_transform_interpolated().origin + Vector3.UP * height
	var b := Basis.from_euler(Vector3(at_pitch, at_yaw, 0.0))
	global_transform = Transform3D(b, pivot)
	# La caméra se rapproche si un mur se trouve entre elle et le héros.
	var desired := pivot + b * Vector3(Settings.cam_shoulder, SHOULDER.y, distance)
	var query := PhysicsRayQueryParameters3D.create(pivot, desired)
	query.exclude = [subject.get_rid()]
	query.collision_mask = 1 # seulement le décor : les personnages ne repoussent pas la caméra
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var cam_pos := desired
	if not hit.is_empty():
		cam_pos = hit.position + (pivot - desired).normalized() * WALL_MARGIN
	camera.global_transform = Transform3D(b, cam_pos)
