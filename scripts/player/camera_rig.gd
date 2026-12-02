extends Node3D
## Caméra 3e personne par-dessus l'épaule.
## Règles de réactivité :
## - la rotation est calculée à chaque image (_process), jamais au rythme de la physique ;
## - aucun lissage ni interpolation sur la visée : la valeur du stick est appliquée telle quelle ;
## - la position suit la position interpolée du héros, donc pas de saccade à 120 FPS.

const PIVOT_HEIGHT := 1.55
const SHOULDER := Vector3(0.6, 0.25, 3.2) ## décalage caméra (droite, haut, arrière)
const PITCH_MIN := -1.31 ## -75°
const PITCH_MAX := 1.22 ## 70°
const WALL_MARGIN := 0.25

const AimAssist := preload("res://scripts/player/aim_assist.gd")

var target: CharacterBody3D
var yaw := 0.0
var pitch := -0.14
var camera: Camera3D
var _assist := AimAssist.new()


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


func _unhandled_input(event: InputEvent) -> void:
	# Souris (tests sur PC) : appliquée dès l'événement, sans attendre l'image suivante.
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var inv := -1.0 if Settings.invert_y else 1.0
		yaw -= deg_to_rad(event.relative.x * Settings.mouse_sens)
		pitch -= deg_to_rad(event.relative.y * Settings.mouse_sens) * inv
		pitch = clampf(pitch, PITCH_MIN, PITCH_MAX)
		_update_transform()


func _process(delta: float) -> void:
	var look := Controls.get_look_stick()
	var assist := _assist.process(camera, target.get_rid() if target else RID(), look,
		Controls.get_move(), Settings.aim_assist)
	look = assist.look
	var inv := -1.0 if Settings.invert_y else 1.0
	yaw = wrapf(yaw - look.x * deg_to_rad(Settings.sens_x_deg) * delta + assist.yaw, -PI, PI)
	pitch = clampf(pitch - look.y * inv * deg_to_rad(Settings.sens_y_deg) * delta + assist.pitch,
		PITCH_MIN, PITCH_MAX)
	_update_transform()


func aim_origin() -> Vector3:
	return camera.global_position


func aim_direction() -> Vector3:
	return -camera.global_basis.z


func _update_transform() -> void:
	if target == null:
		return
	var pivot := target.get_global_transform_interpolated().origin + Vector3.UP * PIVOT_HEIGHT
	var b := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	global_transform = Transform3D(b, pivot)
	# La caméra se rapproche si un mur se trouve entre elle et le héros.
	var desired := pivot + b * SHOULDER
	var query := PhysicsRayQueryParameters3D.create(pivot, desired)
	query.exclude = [target.get_rid()]
	query.collision_mask = 1 # seulement le décor : les personnages ne repoussent pas la caméra
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var cam_pos := desired
	if not hit.is_empty():
		cam_pos = hit.position + (pivot - desired).normalized() * WALL_MARGIN
	camera.global_transform = Transform3D(b, cam_pos)
