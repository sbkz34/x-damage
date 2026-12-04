extends Node3D
## Le convoi : suit le parcours donné par le mode (position et direction), avec une collision mobile
## (on peut s'abriter derrière, les tirs s'y arrêtent). Anneau au sol = zone pour pousser ou bloquer :
## couleur de l'équipe qui attaque quand il avance, jaune clignotant quand il est bloqué, gris à l'arrêt.
## Sons : « tchouf » de vapeur en avançant, sifflet au départ et à chaque point de passage.

const Teams := preload("res://scripts/core/teams.gd")
const Sfx := preload("res://scripts/core/sfx.gd")
const PortMouettes := preload("res://scripts/world/maps/port_mouettes.gd")

var mode: Node
var viewer_team := 0

var _body: AnimatableBody3D
var _model: Node3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _chug: AudioStreamPlayer3D
var _chug_t := 0.0
var _yaw := 0.0
var _t := 0.0
var _last_phase := -1


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_model = Node3D.new()
	add_child(_model)
	PortMouettes.build_payload(_model)
	# Collision mobile : châssis + chaudière + cabine
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	for part in [[Vector3(0, 1.05, 0.0), Vector3(2.0, 1.9, 4.0)], [Vector3(0, 2.4, -1.2), Vector3(2.0, 0.6, 1.4)]]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part[1]
		cs.shape = box
		cs.position = part[0]
		_body.add_child(cs)
	# Anneau de la zone de poussée
	var torus := TorusMesh.new()
	torus.inner_radius = mode.PUSH_RADIUS - 0.14
	torus.outer_radius = mode.PUSH_RADIUS + 0.06
	torus.rings = 64
	torus.ring_segments = 6
	_ring = MeshInstance3D.new()
	_ring.mesh = torus
	_ring.scale = Vector3(1, 0.3, 1)
	_ring.position.y = 0.06
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_chug = AudioStreamPlayer3D.new()
	_chug.stream = Sfx.stream("convoy_chug", 1.1)
	_chug.volume_db = -4.0
	_chug.unit_size = 6.0
	_chug.max_distance = 45.0
	_chug.position = Vector3(0, 2.2, 1.2)
	add_child(_chug)
	mode.checkpoint_reached.connect(func(_team: int, _i: int) -> void: _whistle())
	_snap()


func _whistle() -> void:
	Sfx.play_3d(self, "convoy_whistle", global_position + Vector3.UP * 3.0, 2.0, 120.0)


func _snap() -> void:
	var dir: Vector3 = mode.payload_dir()
	_yaw = atan2(dir.x, dir.z)
	_apply(1.0)


func _physics_process(delta: float) -> void:
	_apply(delta)
	var phase: int = mode.phase
	if phase != _last_phase:
		if phase == mode.Phase.SETUP:
			_snap() # nouvelle manche : retour au départ, dans l'autre sens
		elif phase == mode.Phase.PLAYING:
			_whistle()
		_last_phase = phase
	if mode.moving != 0:
		_chug_t -= delta
		if _chug_t <= 0.0:
			_chug_t = 0.42 if mode.moving > 0 else 0.7
			_chug.play()


func _apply(delta: float) -> void:
	var pos: Vector3 = mode.payload_position()
	var dir: Vector3 = mode.payload_dir()
	var target := atan2(dir.x, dir.z)
	_yaw = lerp_angle(_yaw, target, minf(1.0, delta * 4.0))
	var xf := Transform3D(Basis(Vector3.UP, _yaw), pos)
	global_transform = xf
	_ring.global_transform = Transform3D(Basis.from_scale(Vector3(1, 0.3, 1)), pos + Vector3.UP * 0.06)


func _process(delta: float) -> void:
	_t += delta
	var c := Color(0.55, 0.55, 0.6)
	if mode.phase == mode.Phase.PLAYING:
		if mode.contested:
			c = Color(1.0, 0.82, 0.2).lerp(Color.WHITE, 0.5 + 0.5 * sin(_t * 12.0))
		elif mode.moving > 0:
			c = Teams.color_for(mode.attacker, viewer_team)
		elif mode.blockers > 0:
			c = Teams.color_for(mode.defender(), viewer_team)
	_ring_mat.albedo_color = c
