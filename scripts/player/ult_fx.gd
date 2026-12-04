extends Node3D
## Effets visibles sur un héros pendant son ultime, pour tout le monde (alliés comme ennemis) :
## - au lancement : colonne de lumière et onde au sol à la couleur de l'ultime ;
## - pendant l'ultime : silhouette qui rayonne (liseré lumineux épais qui pulse) et particules propres au héros
##   (traînée d'étincelles pour Zip, braises pour Brikk, bulles de soda pour Doc Fizz, flammes pour Gong,
##   bulles de savon pour Bulle, gerbes d'eau pour Bosco, paillettes dorées pour Mira).
## Tout est créé au premier ultime puis réutilisé ; rien n'est dessiné hors de l'ultime.

const PILLAR_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.2, 1.0);
uniform float fade = 1.0;
void fragment() {
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = tint.rgb * fade * (1.0 - UV.y) * (0.4 + edge) * 1.6;
}
"""

## Réglages par style : couleur, et particules (nombre, durée de vie, taille, vitesse, gravité, rayon
## d'émission, hauteur, couleur de fin, additif ?)
const STYLES := {
	"speed": {glow = Color(1.0, 0.85, 0.1), color = Color(1.0, 0.8, 0.15), end = Color(1.0, 0.35, 0.05), amount = 60, life = 0.5, size = 0.16,
		vel = Vector3(0, 0.3, 2.5), spread = 15.0, gravity = Vector3.ZERO, radius = 0.45, height = 1.0, add = true},
	"embers": {glow = Color(1.0, 0.45, 0.05), color = Color(1.0, 0.6, 0.15), end = Color(0.9, 0.15, 0.05), amount = 40, life = 0.8, size = 0.15,
		vel = Vector3(0, 2.6, 0), spread = 35.0, gravity = Vector3(0, 1.0, 0), radius = 0.55, height = 0.9, add = true},
	"fizz": {glow = Color(0.3, 1.0, 0.4), color = Color(0.45, 1.0, 0.5), end = Color(0.75, 1.0, 0.85), amount = 36, life = 1.2, size = 0.18,
		vel = Vector3(0, 1.6, 0), spread = 20.0, gravity = Vector3(0, 0.6, 0), radius = 0.5, height = 0.7, add = false},
	"flames": {glow = Color(1.0, 0.15, 0.1), color = Color(1.0, 0.75, 0.2), end = Color(0.95, 0.1, 0.06), amount = 60, life = 0.55, size = 0.32,
		vel = Vector3(0, 2.8, 0), spread = 18.0, gravity = Vector3(0, 2.0, 0), radius = 0.38, height = 0.9, add = true},
	"bubbles": {glow = Color(0.4, 0.85, 1.0), color = Color(0.6, 0.92, 1.0), end = Color(1.0, 0.7, 0.95), amount = 30, life = 1.6, size = 0.26,
		vel = Vector3(0, 0.9, 0), spread = 60.0, gravity = Vector3(0, 0.3, 0), radius = 0.7, height = 0.9, add = false},
	"water": {glow = Color(0.15, 0.5, 1.0), color = Color(0.45, 0.8, 1.0), end = Color(0.9, 0.98, 1.0), amount = 56, life = 0.8, size = 0.2,
		vel = Vector3(0, 4.0, 0), spread = 55.0, gravity = Vector3(0, -9.0, 0), radius = 0.5, height = 0.6, add = false},
	"stars": {glow = Color(1.0, 0.8, 0.2), color = Color(1.0, 0.88, 0.35), end = Color(1.0, 1.0, 0.85), amount = 40, life = 0.7, size = 0.17,
		vel = Vector3(0, 0.6, 0), spread = 90.0, gravity = Vector3.ZERO, radius = 0.7, height = 1.0, add = true},
}

static var _pillar_shader: Shader
static var _dot_texture: Texture2D

var style := "stars"
var body_radius := 0.4
var body_height := 1.8

var _left := 0.0
var _total := 1.0
var _burst := 0.0
const Sfx := preload("res://scripts/core/sfx.gd")

var _built := false
var _pillar_gain := 0.55 ## plus discrète sur son propre héros (elle masquerait la vue)
var _glow_color := Color.WHITE
var _pillar: MeshInstance3D
var _pillar_mat: ShaderMaterial
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _particles: CPUParticles3D


func _ready() -> void:
	set_process(false)


func is_running() -> bool:
	return _left > 0.0 or _burst > 0.0


## Lance l'effet pour `duration` secondes (aura et particules), avec la colonne de lumière d'entrée.
func start(duration: float, pillar := true) -> void:
	if not _built:
		_build()
	_pillar_gain = 0.2 if Sfx.is_local(get_parent()) else 0.55
	_total = maxf(duration, 0.6)
	_left = _total
	_burst = 0.55
	_pillar.visible = pillar
	_ring.visible = true
	if not pillar:
		_pillar_gain = 0.0
	_particles.emitting = true
	set_process(true)


func stop() -> void:
	_left = 0.0
	_burst = 0.0
	_set_glow(0.0)
	if _built:
		_pillar.visible = false
		_ring.visible = false
		_particles.emitting = false
	set_process(false)


func _process(delta: float) -> void:
	_left = maxf(0.0, _left - delta)
	_burst = maxf(0.0, _burst - delta)
	# Silhouette lumineuse : apparaît vite, pulse, s'efface sur la dernière demi-seconde
	var fade_in := clampf((_total - _left) / 0.15, 0.0, 1.0)
	var fade_out := clampf(_left / 0.5, 0.0, 1.0)
	var pulse := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.012)
	_set_glow(fade_in * fade_out * pulse * (2.2 + 2.0 * (_burst / 0.55)))
	_particles.emitting = _left > 0.15
	# Entrée : colonne de lumière qui s'élargit et s'efface, onde au sol
	var b := 1.0 - _burst / 0.55
	_pillar.visible = _burst > 0.0
	_ring.visible = _burst > 0.0
	if _burst > 0.0:
		_pillar.scale = Vector3(0.6 + b * 1.4, 1.0 + b * 0.6, 0.6 + b * 1.4)
		_pillar_mat.set_shader_parameter("fade", (1.0 - b) * _pillar_gain)
		var r := 0.5 + b * 3.5
		_ring.scale = Vector3(r, 1.0, r)
		_ring_mat.albedo_color.a = 1.0 - b
	if _left <= 0.0 and _burst <= 0.0 and not _particles.emitting:
		set_process(false)
		_set_glow(0.0)


func _build() -> void:
	var st: Dictionary = STYLES.get(style, STYLES["stars"])
	var color: Color = st.color
	if _pillar_shader == null:
		_pillar_shader = Shader.new()
		_pillar_shader.code = PILLAR_SHADER
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 32
		tex.height = 32
		_dot_texture = tex
	_glow_color = st.glow
	_built = true
	# Colonne de lumière
	var cyl := CylinderMesh.new()
	cyl.top_radius = body_radius * 0.6
	cyl.bottom_radius = body_radius + 0.2
	cyl.height = 5.0
	cyl.radial_segments = 16
	cyl.cap_top = false
	cyl.cap_bottom = false
	_pillar_mat = ShaderMaterial.new()
	_pillar_mat.shader = _pillar_shader
	_pillar_mat.set_shader_parameter("tint", color)
	_pillar = _mesh(cyl, _pillar_mat, Vector3.UP * 2.5)
	# Onde au sol
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 4
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(color, 1.0)
	_ring = _mesh(torus, _ring_mat, Vector3.UP * 0.08)
	# Particules
	_particles = CPUParticles3D.new()
	_particles.amount = st.amount
	_particles.lifetime = st.life
	_particles.local_coords = false # les particules restent en arrière quand le héros avance (traînée)
	_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_particles.emission_sphere_radius = st.radius
	_particles.position = Vector3.UP * body_height * st.height * 0.6
	var vel: Vector3 = st.vel
	_particles.direction = vel.normalized() if vel.length() > 0.0 else Vector3.UP
	_particles.spread = st.spread
	_particles.initial_velocity_min = vel.length() * 0.6
	_particles.initial_velocity_max = vel.length() * 1.2
	_particles.gravity = st.gravity
	_particles.scale_amount_min = 0.6
	_particles.scale_amount_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.3))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	_particles.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, Color(color, 1.0))
	ramp.set_color(1, Color(st.end, 0.0))
	_particles.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * st.size
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.vertex_color_use_as_albedo = true
	pm.albedo_texture = _dot_texture
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if st.add:
		pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.no_depth_test = false
	quad.material = pm
	_particles.mesh = quad
	_particles.emitting = false
	add_child(_particles)


func _set_glow(strength: float) -> void:
	var model = get_parent().get("model")
	if model and model.has_method("set_ult_glow"):
		model.set_ult_glow(_glow_color, strength)


func _mesh(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi
