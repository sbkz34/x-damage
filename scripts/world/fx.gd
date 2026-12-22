extends MultiMeshInstance3D
## Effets visuels du jeu : étincelles, fumées, éclats, ondes, confettis, traces d'impact.
## Une réserve fixe de particules, dessinées en un seul appel et animées par le shader « fx ».
## Usage : Fx.explosion(position, rayon, couleur), etc. Sans effet s'il n'y a pas de partie en cours.

enum Kind { GLOW, SPARK, PUFF, STAR, RING, CONFETTI, DROP, GROUND_RING, MARK }

const WorldLight := preload("res://scripts/world/world_light.gd")
const Quality := preload("res://scripts/core/quality.gd")
const COUNT := 900
const PARTY := [Color(1.0, 0.25, 0.35), Color(1.0, 0.8, 0.15), Color(0.2, 0.8, 0.9), Color(0.6, 0.35, 1.0), Color(0.4, 0.95, 0.45)]

static var instance: MultiMeshInstance3D
static var _rng := RandomNumberGenerator.new()

var _i := 0
var _now := 0.0
var _mat: ShaderMaterial


func _ready() -> void:
	instance = self
	name = "Fx"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-200, -50, -200), Vector3(400, 150, 400))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mat = ShaderMaterial.new()
	_mat.shader = WorldLight.shader("fx")
	quad.material = _mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = COUNT
	for k in COUNT:
		multimesh.set_instance_custom_data(k, Color(-100, 0.1, 0, 0))


func _exit_tree() -> void:
	if instance == self:
		instance = null


func _process(delta: float) -> void:
	_now += delta
	_mat.set_shader_parameter("now", _now)
	WorldLight.tick(delta)


## Une particule. vel = vitesse (ou normale pour les effets posés sur une surface).
static func emit(kind: Kind, at: Vector3, vel: Vector3, color: Color, life: float, size0: float, size1: float,
		gravity := 0.0, drag := 0.0, stretch := 0.0, spin := 0.0) -> void:
	var fx := instance
	if fx == null:
		return
	var i: int = fx._i
	fx._i = (i + 1) % COUNT
	if vel.length_squared() < 0.000001:
		vel = Vector3(0.0, 0.0001, 0.0)
	fx.multimesh.set_instance_transform(i, Transform3D(Basis(vel, Vector3(size0, size1, gravity), Vector3(drag, spin, stretch)), at))
	var lin := color.srgb_to_linear()
	fx.multimesh.set_instance_color(i, Color(lin.r, lin.g, lin.b, color.a))
	fx.multimesh.set_instance_custom_data(i, Color(fx._now, life, float(kind), _rng.randf()))


static func _n(count: int) -> int:
	return maxi(1, roundi(count * [0.5, 1.0, 1.4][Quality.level()]))


static func _dir(spread := 1.0, axis := Vector3.UP) -> Vector3:
	var r := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
	return (axis * (1.0 - spread) + r * spread).normalized() if spread < 1.0 else r


# --- effets composés ----------------------------------------------------------------------------

## Départ de tir : éclat en étoile, lueur, quelques étincelles vers l'avant.
static func muzzle(at: Vector3, dir: Vector3, color: Color, power: float) -> void:
	emit(Kind.STAR, at + dir * 0.12, dir * 1.5, color.lightened(0.3), 0.07, 0.20 + power * 0.28, 0.10 + power * 0.14)
	emit(Kind.GLOW, at, Vector3.ZERO, color, 0.10, 0.4 + power * 0.6, 0.2)
	for k in _n(int(1 + power * 5)):
		emit(Kind.SPARK, at, (dir + _dir() * 0.35) * _rng.randf_range(5, 11), color.lightened(0.4), 0.13, 0.025, 0.01, 6.0, 5.0, 0.03)
	if power > 0.55:
		for k in _n(3):
			emit(Kind.PUFF, at + dir * 0.2, dir * _rng.randf_range(0.8, 2.4) + _dir() * 0.4, Color(0.9, 0.86, 0.85, 0.5), 0.45, 0.08, 0.3, -0.6, 3.0)
		WorldLight.flash(at, color.lightened(0.2), 4.5, 1.2 * power, 0.09)


## Coup au but sur un héros : éclats à la couleur de l'arme (plus gros à la tête ou à l'élimination).
static func body_hit(at: Vector3, away: Vector3, color: Color, strong := false) -> void:
	emit(Kind.STAR, at, Vector3.ZERO, color.lightened(0.5), 0.10, 0.5 if strong else 0.26, 0.2)
	for k in _n(10 if strong else 4):
		emit(Kind.SPARK, at, (away + _dir() * 0.9) * _rng.randf_range(3, 9), color.lightened(0.35), 0.22, 0.035, 0.0, 9.0, 3.5, 0.035)
	if strong:
		emit(Kind.RING, at, Vector3.ZERO, color.lightened(0.3), 0.22, 0.1, 0.9)


## Impact sur le décor : poussière, éclats qui rebondissent, trace qui reste quelques secondes.
static func wall_hit(at: Vector3, normal: Vector3, color: Color, size := 1.0) -> void:
	emit(Kind.GLOW, at + normal * 0.05, Vector3.ZERO, color, 0.09, 0.35 * size, 0.1)
	for k in _n(4):
		emit(Kind.SPARK, at, (normal + _dir() * 0.8) * _rng.randf_range(2, 7) * size, color.lightened(0.4), 0.2, 0.025, 0.0, 12.0, 2.0, 0.03)
	emit(Kind.PUFF, at + normal * 0.08, normal * 0.9, Color(0.85, 0.78, 0.72, 0.55), 0.4, 0.07 * size, 0.26 * size, -0.3, 2.0)
	emit(Kind.MARK, at, normal, Color(0.05, 0.04, 0.06, 0.6), 6.0, 0.09 * size, 0.09 * size)


static func explosion(at: Vector3, radius: float, color: Color, smoke := true) -> void:
	WorldLight.flash(at + Vector3.UP * 0.4, color.lightened(0.25), radius * 2.6, 3.2, 0.32)
	emit(Kind.STAR, at, Vector3.ZERO, color.lightened(0.6), 0.14, radius * 0.9, radius * 0.5)
	emit(Kind.GLOW, at, Vector3.ZERO, color, 0.35, radius * 1.5, radius * 0.6)
	emit(Kind.RING, at, Vector3.ZERO, color.lightened(0.4), 0.28, radius * 0.2, radius * 1.05)
	emit(Kind.GROUND_RING, _ground(at), Vector3.UP, color.lightened(0.3), 0.45, 0.3, radius * 1.15)
	for k in _n(18):
		emit(Kind.SPARK, at, _dir() * _rng.randf_range(0.5, 1.0) * radius * 5.0, color.lightened(_rng.randf() * 0.5), _rng.randf_range(0.25, 0.55), 0.05, 0.0, 10.0, 2.4, 0.04)
	if smoke:
		for k in _n(11): # boules de feu qui virent à la fumée
			var d := _dir()
			d.y = absf(d.y)
			var warm := color.lerp(Color(1.0, 0.9, 0.6), _rng.randf() * 0.5)
			emit(Kind.PUFF, at + d * radius * 0.2, d * radius * _rng.randf_range(1.2, 2.6), Color(warm, 0.95), _rng.randf_range(0.25, 0.42), radius * 0.16, radius * 0.34, -1.5, 3.5)
		for k in _n(7):
			var d := _dir()
			d.y = absf(d.y) * 0.8
			var g := _rng.randf_range(0.35, 0.6)
			emit(Kind.PUFF, at + d * radius * 0.35, d * radius * 0.9, Color(g, g * 0.92, g * 0.98, 0.7), _rng.randf_range(0.6, 1.1), radius * 0.12, radius * 0.36, -1.2, 2.0)
		emit(Kind.MARK, _ground(at), Vector3.UP, Color(0.06, 0.04, 0.06, 0.75), 7.0, radius * 0.45, radius * 0.45)


## Gerbe liquide ou de bulles (soda, savon, eau).
static func splash(at: Vector3, radius: float, color: Color) -> void:
	emit(Kind.RING, at, Vector3.ZERO, color.lightened(0.4), 0.3, 0.1, radius)
	emit(Kind.GROUND_RING, _ground(at), Vector3.UP, color.lightened(0.3), 0.4, 0.2, radius)
	for k in _n(18):
		var d := _dir()
		d.y = absf(d.y) + 0.35
		emit(Kind.DROP, at, d * _rng.randf_range(2.0, 5.5), Color(color.lightened(_rng.randf() * 0.4), 0.85), _rng.randf_range(0.35, 0.7), 0.11, 0.03, 11.0, 0.6)


## Onde de choc au sol (atterrissage, coup lourd).
static func shockwave(at: Vector3, radius: float, color: Color) -> void:
	emit(Kind.GROUND_RING, at + Vector3.UP * 0.03, Vector3.UP, color, 0.4, 0.3, radius)
	emit(Kind.GROUND_RING, at + Vector3.UP * 0.05, Vector3.UP, color.lightened(0.5), 0.28, 0.2, radius * 0.7)
	for k in _n(16):
		var a := TAU * k / _n(16)
		var d := Vector3(cos(a), 0.25, sin(a))
		emit(Kind.PUFF, at + d * 0.4 + Vector3.UP * 0.1, d * radius * 2.2, Color(0.82, 0.72, 0.64, 0.7), 0.55, 0.14, 0.42, -0.2, 3.2)


static func dust(at: Vector3, amount: int, speed := 1.4) -> void:
	for k in _n(amount):
		var a := _rng.randf() * TAU
		emit(Kind.PUFF, at + Vector3.UP * 0.06, Vector3(cos(a), 0.35, sin(a)) * speed * _rng.randf_range(0.6, 1.2), Color(0.85, 0.76, 0.68, 0.5), 0.4, 0.06, 0.2, -0.3, 3.0)


## Traînée d'un déplacement rapide.
static func streak(at: Vector3, vel: Vector3, color: Color) -> void:
	var off := _dir() * 0.45
	emit(Kind.SPARK, at + off, -vel * 0.12, color.lightened(0.3), 0.26, 0.05, 0.0, 0.0, 2.0, 0.35)


static func trail_dot(at: Vector3, color: Color, size: float, life := 0.25) -> void:
	emit(Kind.GLOW, at, Vector3.ZERO, color, life, size, size * 0.15)


static func heal(at: Vector3, amount := 5) -> void:
	for k in _n(amount):
		emit(Kind.GLOW, at + Vector3(_rng.randf_range(-0.45, 0.45), _rng.randf_range(-0.7, 0.5), _rng.randf_range(-0.45, 0.45)),
			Vector3.UP * _rng.randf_range(0.8, 1.9), Color(0.35, 1.0, 0.55), 0.6, 0.13, 0.02, 0.0, 0.8)


## Élimination : le héros éclate en confettis (on est dans un dessin animé).
static func elimination(at: Vector3, color: Color) -> void:
	emit(Kind.STAR, at, Vector3.ZERO, color.lightened(0.6), 0.16, 1.5, 0.7)
	emit(Kind.RING, at, Vector3.ZERO, color.lightened(0.3), 0.35, 0.2, 1.9)
	WorldLight.flash(at, color, 5.0, 1.6, 0.25)
	for k in _n(26):
		var d := _dir()
		d.y = absf(d.y) + 0.4
		emit(Kind.CONFETTI, at, d * _rng.randf_range(2.5, 7.0), PARTY[k % 5] if k % 3 else color, _rng.randf_range(0.9, 1.7), 0.11, 0.09, 5.5, 2.2)
	for k in _n(6):
		emit(Kind.PUFF, at, _dir() * 2.2, Color(1, 1, 1, 0.75), 0.5, 0.2, 0.5, -0.6, 3.0)


static func confetti_rain(at: Vector3, spread: float, count: int) -> void:
	for k in _n(count):
		emit(Kind.CONFETTI, at + Vector3(_rng.randf_range(-spread, spread), _rng.randf_range(0, 2), _rng.randf_range(-spread, spread)),
			Vector3(_rng.randf_range(-0.6, 0.6), -0.6, _rng.randf_range(-0.6, 0.6)), PARTY[k % 5], _rng.randf_range(2.0, 3.5), 0.07, 0.07, 0.7, 0.4)


## Feu d'artifice dans le ciel.
static func firework(at: Vector3, color: Color) -> void:
	emit(Kind.GLOW, at, Vector3.ZERO, color, 0.5, 9.0, 3.0)
	for k in _n(46):
		var d := _dir()
		emit(Kind.SPARK, at, d * _rng.randf_range(9.0, 13.0), color.lightened(_rng.randf() * 0.4), _rng.randf_range(1.0, 1.7), 0.22, 0.03, 3.0, 1.5, 0.12)


static func respawn(at: Vector3, color: Color) -> void:
	emit(Kind.GROUND_RING, at + Vector3.UP * 0.05, Vector3.UP, color, 0.6, 0.2, 1.8)
	for k in _n(18):
		var a := _rng.randf() * TAU
		emit(Kind.SPARK, at + Vector3(cos(a) * 0.6, 0.1, sin(a) * 0.6), Vector3.UP * _rng.randf_range(2, 6), color.lightened(0.3), 0.6, 0.04, 0.0, 0.0, 1.2, 0.08)


static func _ground(at: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 5.0, 1)
	if instance == null:
		return at
	var hit := instance.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else at
