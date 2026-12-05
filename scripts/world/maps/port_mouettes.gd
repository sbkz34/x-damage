extends RefCounted
## Carte « Port des Mouettes » (mode Convoi). Un quai de port de commerce, matin ensoleillé.
## Vue de dessus, x vers la droite, z vers la base bleue (+z) ; base rouge en -z.
## Le convoi est une petite locomotive de quai qui roule sur des rails peints au sol :
##   départ devant la porte bleue → virage à gauche → longe le parc à conteneurs → traverse le centre
##   → virage → longe le parc rouge → arrivée devant la porte rouge (et l'inverse pour l'autre équipe).
## La carte est symétrique par rotation d'un demi-tour autour du centre (x, z) → (-x, -z) : les deux
## équipes ont le même parcours, chacune depuis sa base. Les bases sont aussi symétriques gauche/droite.
## Moitié bleue :
## - à gauche du parcours : le parc à conteneurs (couloirs de contournement, piles de conteneurs) ;
## - à droite : l'entrepôt (grand bloc) et son quai de chargement surélevé (rampes, vue sur le rail) ;
## - au centre : la capitainerie (petit bâtiment) de chaque côté du rail.
## Packs de santé (par moitié) : un grand au fond du parc à conteneurs (récompense du contournement),
## des petits sur le quai de chargement, derrière la capitainerie et à l'entrée du parc.
## Décor de fond (sans collision) : la mer de chaque côté, des grues portiques, un cargo, un phare.

const Builder := preload("res://scripts/world/map_builder.gd")

const NAME := "Port des Mouettes"
const HALF_X := 30.0
const HALF_Z := 48.0
const SPAWN_Z := 44.0
const WALL_H := 6.0
const SPAWN_FRONT_Z := 38.0 ## façade des bases (sorties)
## Sorties de chaque base : [x début, x fin, hauteur]
const SPAWN_OPENINGS := [[-9.0, -5.0, 4.0], [-2.5, 2.5, 5.0], [5.0, 9.0, 4.0]]
## Points de passage (fractions du parcours) ; l'arrivée est au bout.
const CHECKPOINTS := [0.36, 0.68]
const RAIL_Y := 0.0
## Packs de santé : [position, grand ?] pour la moitié bleue (+z) ; l'autre moitié est son demi-tour.
const HEALTH_PACKS_HALF := [
	[Vector3(-24.0, 0.0, 9.5), true], # parc à conteneurs, entre les piles
	[Vector3(9.0, 1.5, 24.5), false], # quai de chargement surélevé
	[Vector3(13.2, 0.0, 3.0), false], # derrière la capitainerie
	[Vector3(-19.0, 0.0, 25.0), false], # entrée du parc à conteneurs, côté base
]


static func health_packs() -> Array:
	var out := []
	for p in HEALTH_PACKS_HALF:
		out.append(p)
		out.append([Vector3(-p[0].x, p[0].y, -p[0].z), p[1]])
	return out

const CONCRETE := Color(0.78, 0.76, 0.72)
const ASPHALT := Color(0.34, 0.35, 0.4)
const SAFETY := Color(1.0, 0.78, 0.12)
const ORANGE := Color(0.96, 0.48, 0.16)
const RED := Color(0.88, 0.22, 0.24)
const BLUE := Color(0.2, 0.46, 0.9)
const NAVY := Color(0.16, 0.24, 0.42)
const TEAL := Color(0.12, 0.66, 0.66)
const GREEN := Color(0.3, 0.66, 0.32)
const YELLOW := Color(1.0, 0.8, 0.22)
const PURPLE := Color(0.5, 0.32, 0.72)
const WHITE := Color(0.96, 0.96, 0.94)
const CREAM := Color(0.96, 0.92, 0.82)
const WOOD := Color(0.62, 0.42, 0.26)
const DARK_WOOD := Color(0.36, 0.24, 0.16)
const STEEL := Color(0.58, 0.62, 0.68)
const DARK := Color(0.15, 0.15, 0.19)
const BRICK := Color(0.74, 0.36, 0.28)
const BULB := Color(1.0, 0.9, 0.6)
const CONTAINER_COLORS := [ORANGE, BLUE, GREEN, RED, TEAL, YELLOW, PURPLE]

const S := Builder.Mat.STRIPE
const G := Builder.Mat.GLOW

const SKY_SHADER := """
shader_type sky;
uniform vec3 top : source_color = vec3(0.22, 0.5, 0.92);
uniform vec3 horizon : source_color = vec3(0.78, 0.9, 1.0);
uniform vec3 ground : source_color = vec3(0.2, 0.45, 0.6);
void sky() {
	float y = EYEDIR.y;
	COLOR = y > 0.0 ? mix(horizon, top, sqrt(min(y * 1.4, 1.0))) : mix(horizon, ground, min(-y * 5.0, 1.0));
}
"""

const GROUND_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
uniform vec3 slab : source_color = vec3(0.78, 0.76, 0.72);
uniform vec3 joint : source_color = vec3(0.6, 0.58, 0.55);
uniform vec3 paint : source_color = vec3(1.0, 0.78, 0.12);
uniform vec2 half_size = vec2(30.0, 48.0);
varying vec3 wp;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	// Dalles de béton de 3 m, nuancées, joints fins
	vec2 cell = floor(p / 3.0);
	vec2 g = abs(fract(p / 3.0) - 0.5);
	vec3 col = slab * (0.93 + 0.09 * hash(cell));
	col = mix(col, joint, step(0.47, max(g.x, g.y)));
	// Bandes jaunes de sécurité le long des quais
	float edge = abs(abs(p.x) - (half_size.x - 1.2));
	col = mix(col, paint, step(edge, 0.18));
	// Hachures devant les bases
	float base_band = abs(abs(p.y) - 36.4);
	float hatch = step(0.5, fract((p.x + p.y) * 0.5));
	col = mix(col, mix(paint, vec3(0.15), hatch), step(base_band, 0.8) * step(abs(p.x), 11.5));
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode unshaded, specular_disabled, shadows_disabled;
uniform vec3 deep : source_color = vec3(0.1, 0.45, 0.62);
uniform vec3 light : source_color = vec3(0.3, 0.72, 0.82);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float w = sin(p.x * 0.35 + TIME * 0.9) * sin(p.y * 0.28 - TIME * 0.7);
	float glint = step(0.93, sin(p.x * 1.3 + p.y * 0.6 + TIME * 1.5) * w);
	ALBEDO = mix(deep, light, 0.35 + 0.25 * w) + vec3(glint * 0.25);
}
"""


## Zone protégée de la base d'une équipe (bleue en +z, rouge en -z).
static func safe_zone(team: int) -> AABB:
	var z0 := SPAWN_FRONT_Z if team == 0 else -HALF_Z - 0.5
	return AABB(Vector3(-12.0, -2.0, z0), Vector3(24.0, 14.0, HALF_Z + 0.5 - SPAWN_FRONT_Z))


## Parcours du convoi de l'équipe bleue (de sa base vers la base rouge), virages arrondis.
static func convoy_path() -> PackedVector3Array:
	var half := [Vector3(0, RAIL_Y, 33.5), Vector3(0, RAIL_Y, 27.0), Vector3(-12, RAIL_Y, 19.0), Vector3(-12, RAIL_Y, 9.0)]
	var corners: Array = half.duplicate()
	corners.append(Vector3.ZERO)
	for i in range(half.size() - 1, -1, -1):
		var p: Vector3 = half[i]
		corners.append(Vector3(-p.x, p.y, -p.z))
	# Arrondi de chaque angle : courbe de Bézier entre 3,5 m avant et 3,5 m après
	var out := PackedVector3Array()
	out.append(corners[0])
	for i in range(1, corners.size() - 1):
		var a: Vector3 = corners[i - 1]
		var c: Vector3 = corners[i]
		var n: Vector3 = corners[i + 1]
		var din := (c - a).normalized()
		var dout := (n - c).normalized()
		if din.dot(dout) > 0.999:
			out.append(c)
			continue
		var r := minf(3.5, minf(a.distance_to(c), c.distance_to(n)) * 0.45)
		var p0 := c - din * r
		var p2 := c + dout * r
		for k in 7:
			var t := k / 6.0
			out.append(p0.lerp(c, t).lerp(c.lerp(p2, t), t))
	out.append(corners[corners.size() - 1])
	return out


static func build(parent: Node3D) -> void:
	var b := Builder.new(parent)
	_ground(b, parent)
	_perimeter(b)
	_rails(b)
	for s in [1.0, -1.0]:
		_base(b, s)
		_container_yard(b, s)
		_warehouse(b, s)
		_path_cover(b, s)
		_center(b, s)
	_backdrop(b, parent)
	b.finish()


## Ambiance : matin clair au bord de la mer.
static func setup_environment(env: Environment, sun: DirectionalLight3D) -> void:
	var sky_mat := ShaderMaterial.new()
	var sky_shader := Shader.new()
	sky_shader.code = SKY_SHADER
	sky_mat.shader = sky_shader
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.88, 0.98)
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.15
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.directional_shadow_max_distance = 45.0


## Position dans la moitié s (s = 1 : moitié bleue ; s = -1 : la même, tournée d'un demi-tour).
static func _at(s: float, x: float, y: float, z: float) -> Vector3:
	return Vector3(x * s, y, z * s)


## Rotation (en degrés) d'une forme de la moitié s.
static func _yaw(s: float, deg: float) -> Vector3:
	return Vector3(0, deg + (0.0 if s > 0.0 else 180.0), 0)


# --- sol, eau et quais ----------------------------------------------------------------------

static func _ground(b: Builder, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALF_X * 2 + 6, HALF_Z * 2 + 8)
	mi.mesh = plane
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GROUND_SHADER
	mat.shader = sh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	b.solid_box(Vector3(0, -0.5, 0), Vector3(HALF_X * 2 + 2, 1, HALF_Z * 2 + 2))
	# La mer, de chaque côté (et au loin)
	var water := MeshInstance3D.new()
	var wplane := PlaneMesh.new()
	wplane.size = Vector2(420, 420)
	water.mesh = wplane
	var wmat := ShaderMaterial.new()
	var wsh := Shader.new()
	wsh.code = WATER_SHADER
	wmat.shader = wsh
	water.material_override = wmat
	water.position = Vector3(0, -1.6, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)
	# Bord de quai : tranche de béton au-dessus de l'eau
	var no := {col = false}
	for side in [-1.0, 1.0]:
		b.box(Vector3(side * (HALF_X + 3.0), -0.8, 0), Vector3(0.6, 1.6, HALF_Z * 2 + 8), CONCRETE.darkened(0.25), no)
	for side in [-1.0, 1.0]:
		b.box(Vector3(0, -0.8, side * (HALF_Z + 4.0)), Vector3(HALF_X * 2 + 6, 1.6, 0.6), CONCRETE.darkened(0.25), no)


static func _perimeter(b: Builder) -> void:
	var t := 0.6
	# Collisions : quatre murs invisibles (le quai reste dégagé pour voir la mer)
	b.solid_box(Vector3(HALF_X + t * 0.5, WALL_H * 0.5, 0), Vector3(t, WALL_H, HALF_Z * 2 + 2 * t))
	b.solid_box(Vector3(-HALF_X - t * 0.5, WALL_H * 0.5, 0), Vector3(t, WALL_H, HALF_Z * 2 + 2 * t))
	b.solid_box(Vector3(0, WALL_H * 0.5, HALF_Z + t * 0.5), Vector3(HALF_X * 2, WALL_H, t))
	b.solid_box(Vector3(0, WALL_H * 0.5, -HALF_Z - t * 0.5), Vector3(HALF_X * 2, WALL_H, t))
	var no := {col = false}
	# Garde-corps de quai : poteaux et deux lisses, bornes d'amarrage
	for side in [-1.0, 1.0]:
		var x: float = side * (HALF_X + 0.3)
		for z in range(-46, 47, 4):
			b.cyl(Vector3(x, 0.55, z), 0.06, 0.06, 1.1, WHITE, {seg = 6, col = false})
		for y in [0.55, 1.05]:
			b.box(Vector3(x, y, 0), Vector3(0.08, 0.08, HALF_Z * 2), RED if y > 1.0 else WHITE, no)
		for z in [-38.0, -22.0, -6.0, 10.0, 26.0, 42.0]:
			var p := Vector3(side * (HALF_X + 1.6), 0, z)
			b.cyl(p + Vector3(0, 0.3, 0), 0.32, 0.26, 0.6, DARK, {seg = 10, col = false})
			b.cyl(p + Vector3(0, 0.66, 0), 0.42, 0.42, 0.12, DARK, {seg = 10, col = false})


## Rails peints du parcours (les deux sens se superposent : c'est le même tracé).
static func _rails(b: Builder) -> void:
	var pts := convoy_path()
	var no := {col = false}
	var since := 0.0
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var c: Vector3 = pts[i]
		var seg := a.distance_to(c)
		if seg < 0.01:
			continue
		var dir := (c - a) / seg
		var deg := rad_to_deg(atan2(dir.x, dir.z))
		var side := Vector3(dir.z, 0, -dir.x)
		var mid := (a + c) * 0.5
		# Ballast sombre sous les rails
		b.box(mid + Vector3(0, 0.012, 0), Vector3(2.0, 0.02, seg + 0.3), ASPHALT, no.merged({rot = Vector3(0, deg, 0)}))
		for r in [-0.55, 0.55]:
			b.box(mid + side * r + Vector3(0, 0.06, 0), Vector3(0.12, 0.06, seg + 0.06), STEEL, no.merged({rot = Vector3(0, deg, 0)}))
		# Traverses tous les 0,9 m
		var d := 0.9 - since
		while d < seg:
			var p := a + dir * d
			b.box(p + Vector3(0, 0.03, 0), Vector3(1.6, 0.05, 0.28), DARK_WOOD, no.merged({rot = Vector3(0, deg, 0)}))
			d += 0.9
		since = seg - (d - 0.9)
	# Points de passage : bandes jaunes en travers du rail, côté bleu et côté rouge
	var cum := [0.0]
	for i in range(1, pts.size()):
		cum.append(cum[i - 1] + pts[i - 1].distance_to(pts[i]))
	var total: float = cum[cum.size() - 1]
	for f in CHECKPOINTS:
		for target in [total * f, total * (1.0 - f)]:
			var i := 1
			while i < pts.size() - 1 and cum[i] < target:
				i += 1
			var t: float = (target - cum[i - 1]) / maxf(cum[i] - cum[i - 1], 0.001)
			var p: Vector3 = pts[i - 1].lerp(pts[i], t)
			var dir: Vector3 = (pts[i] - pts[i - 1]).normalized()
			var deg := rad_to_deg(atan2(dir.x, dir.z))
			b.box(p + Vector3(0, 0.035, 0), Vector3(4.2, 0.03, 0.5), SAFETY, no.merged({rot = Vector3(0, deg, 0)}))
			for r in [-2.6, 2.6]:
				var q: Vector3 = p + Vector3(dir.z, 0, -dir.x) * r
				b.cyl(q + Vector3(0, 0.45, 0), 0.16, 0.16, 0.9, SAFETY, {seg = 8, mat = S, stripes = 3, col = false})


# --- bases ------------------------------------------------------------------------------------

static func _base(b: Builder, s: float) -> void:
	var zf := SPAWN_FRONT_Z * s
	var wall := NAVY
	# Façade : murs entre les sorties, linteaux au-dessus
	for seg in [[-12.0, -9.0], [-5.0, -2.5], [2.5, 5.0], [9.0, 12.0]]:
		var cx: float = (seg[0] + seg[1]) * 0.5
		b.box(Vector3(cx, 3.0, zf), Vector3(seg[1] - seg[0], 6.0, 0.8), wall)
	for o in SPAWN_OPENINGS:
		var w: float = o[1] - o[0]
		var cx: float = (o[0] + o[1]) * 0.5
		b.box(Vector3(cx, (6.0 + o[2]) * 0.5, zf), Vector3(w, 6.0 - o[2], 0.8), wall)
	# Corniche et enseigne de la capitainerie du port
	b.box(Vector3(0, 6.2, zf), Vector3(24.4, 0.4, 1.1), CREAM, {col = false})
	b.box(Vector3(0, 7.2, zf), Vector3(8.0, 1.6, 0.4), TEAL, {col = false})
	b.box(Vector3(0, 7.2, zf - 0.22 * s), Vector3(6.8, 0.9, 0.05), WHITE, {col = false})
	for i in 9:
		b.ball(Vector3(-3.2 + i * 0.8, 7.2, zf - 0.26 * s), 0.13, BULB, {mat = G, seg = 6})
	# Bandes de couleur au-dessus des portes
	for o in SPAWN_OPENINGS:
		var cx: float = (o[0] + o[1]) * 0.5
		b.box(Vector3(cx, o[2] + 0.12, zf - 0.42 * s), Vector3(o[1] - o[0], 0.25, 0.05), SAFETY, {mat = S, stripes = 4, col = false})
	# Murs latéraux et toit en dents de scie (visuel)
	for side in [-1.0, 1.0]:
		b.box(Vector3(side * 12.0, 3.0, (SPAWN_FRONT_Z + 5.0) * s), Vector3(0.8, 6.0, 10.0), wall)
		b.box(Vector3(side * 12.0, 6.2, (SPAWN_FRONT_Z + 5.0) * s), Vector3(1.1, 0.4, 10.2), CREAM, {col = false})
	for i in 3:
		var z := (SPAWN_FRONT_Z + 2.0 + i * 3.2) * s
		b.prism(Vector3(0, 7.0, z), Vector3(3.2, 1.6, 24.0), STEEL.lightened(0.15),
			{rot = Vector3(0, 90 if s > 0 else -90, 0), apex = 0.0, col = false})
	# Fond de la base : mur, casiers, caisses
	b.box(Vector3(0, 3.0, HALF_Z * s), Vector3(24.0, 6.0, 0.6), wall.darkened(0.2), {col = false})
	for x in [-8.0, -4.0, 4.0, 8.0]:
		b.box(Vector3(x, 1.1, (HALF_Z - 0.8) * s), Vector3(3.0, 2.2, 1.0), STEEL, {col = false})
	b.box(Vector3(-10.0, 0.6, (SPAWN_FRONT_Z + 3.0) * s), Vector3(1.2, 1.2, 1.2), WOOD)
	b.box(Vector3(10.0, 0.6, (SPAWN_FRONT_Z + 3.0) * s), Vector3(1.2, 1.2, 1.2), WOOD)
	# Bouées de sauvetage sur la façade
	for x in [-10.5, 10.5]:
		b.cyl(Vector3(x, 2.6, zf - 0.45 * s), 0.5, 0.5, 0.15, RED, {rot = Vector3(90, 0, 0), seg = 12, mat = S, stripes = 4, col = false})


# --- parc à conteneurs (à gauche du parcours, côté de la base) --------------------------------

static func _container(b: Builder, p: Vector3, along_z: bool, color: Color, s: float) -> void:
	var size := Vector3(2.5, 2.6, 6.0) if along_z else Vector3(6.0, 2.6, 2.5)
	b.box(p + Vector3(0, 1.3, 0), size, color, {mat = S, stripes = 9})
	# Portes au bout et cadre sombre
	var end := Vector3(0, 0, size.z * 0.5 + 0.02) if along_z else Vector3(size.x * 0.5 + 0.02, 0, 0)
	var door := Vector3(size.x - 0.3, 2.3, 0.05) if along_z else Vector3(0.05, 2.3, size.z - 0.3)
	for e in [end, -end]:
		b.box(p + e + Vector3(0, 1.3, 0), door, color.darkened(0.25), {col = false})
	b.box(p + Vector3(0, 2.62, 0), size + Vector3(0.06, 0.04, 0.06) * Vector3(1, 0, 1) + Vector3(0, 0.04, 0),
		color.darkened(0.35), {col = false})


static func _container_yard(b: Builder, s: float) -> void:
	var c := CONTAINER_COLORS
	var i0 := 0 if s > 0 else 3
	# Rangée du fond (près de la base)
	_container(b, _at(s, -22, 0, 30), false, c[(i0 + 0) % 7], s)
	_container(b, _at(s, -24.5, 0, 26.5), false, c[(i0 + 1) % 7], s)
	_container(b, _at(s, -24.5, 2.6, 26.5), false, c[(i0 + 2) % 7], s)
	# Pile haute au milieu du parc, conteneur couché à côté pour y grimper (au double saut)
	_container(b, _at(s, -25.5, 0, 16.0), true, c[(i0 + 3) % 7], s)
	_container(b, _at(s, -25.5, 2.6, 16.0), true, c[(i0 + 4) % 7], s)
	_container(b, _at(s, -21.0, 0, 13.0), true, c[(i0 + 5) % 7], s)
	# Rangée côté centre
	_container(b, _at(s, -20.0, 0, 4.5), false, c[(i0 + 6) % 7], s)
	_container(b, _at(s, -27.0, 0, 6.0), true, c[(i0 + 2) % 7], s)
	# Caisses et palettes dans les allées
	for p in [Vector3(-18.0, 0, 21.0), Vector3(-17.0, 0, 9.5), Vector3(-28.0, 0, 22.0)]:
		_crates(b, _at(s, p.x, 0, p.z), s)
	_lamp(b, _at(s, -16.5, 0, 25.0))
	_lamp(b, _at(s, -16.5, 0, 2.0))


static func _crates(b: Builder, p: Vector3, s: float) -> void:
	b.box(p + Vector3(0, 0.55, 0), Vector3(1.1, 1.1, 1.1), WOOD)
	b.box(p + Vector3(1.15 * s, 0.45, 0.2 * s), Vector3(0.9, 0.9, 0.9), WOOD.lightened(0.1))
	b.box(p + Vector3(0.1 * s, 1.45, -0.1 * s), Vector3(0.75, 0.7, 0.75), DARK_WOOD, {rot = _yaw(s, 20)})
	b.box(p + Vector3(0, 0.08, 1.0 * s), Vector3(1.2, 0.16, 1.0), WOOD.darkened(0.15))


# --- entrepôt et quai de chargement (à droite du parcours) ------------------------------------

static func _warehouse(b: Builder, s: float) -> void:
	# Grand entrepôt en briques, toit en pente (visuel)
	var c := _at(s, 22.5, 0, 22.0)
	b.box(c + Vector3(0, 4.5, 0), Vector3(11.0, 9.0, 16.0), BRICK)
	b.prism(c + Vector3(0, 9.7, 0), Vector3(11.0, 1.4, 16.0), DARK.lightened(0.25), {col = false})
	for k in 4:
		var z := -6.0 + k * 4.0
		b.box(c + Vector3(-5.55 * s, 5.5, z * s), Vector3(0.06, 1.4, 2.2), BULB.darkened(0.25), {col = false})
	# Grande porte de chargement côté quai
	b.box(c + Vector3(-5.55 * s, 2.4, -3.0 * s), Vector3(0.06, 3.6, 4.0), STEEL, {mat = S, stripes = 8, col = false})
	b.box(c + Vector3(-5.6 * s, 4.4, -3.0 * s), Vector3(0.08, 0.4, 4.4), SAFETY, {col = false})
	# Quai de chargement surélevé (1,5 m), entre le rail et l'entrepôt
	var dock := _at(s, 11.5, 0, 22.5)
	b.box(dock + Vector3(0, 0.75, 0), Vector3(11.0, 1.5, 9.0), CONCRETE.darkened(0.1))
	b.box(dock + Vector3(0, 1.52, 0), Vector3(11.0, 0.04, 9.0), CONCRETE.lightened(0.05), {col = false})
	b.box(dock + Vector3(-5.52 * s, 1.35, 0), Vector3(0.06, 0.2, 9.0), SAFETY, {mat = S, stripes = 10, col = false})
	# Rampe vers le centre (descend vers -z) et rampe vers le rail (descend vers -x)
	_ramp(b, _at(s, 13.0, 0, 15.5), 4.0, 5.0, 1.5, _yaw(s, 0))
	_ramp(b, _at(s, 3.5, 0, 25.0), 3.5, 5.0, 1.5, _yaw(s, 90))
	# Couverture sur le quai : caisses et un conteneur
	_container(b, _at(s, 15.0, 1.5, 24.5), true, CONTAINER_COLORS[2 if s > 0 else 5], s)
	b.box(_at(s, 8.0, 2.1, 19.5), Vector3(1.2, 1.2, 1.2), WOOD)
	b.box(_at(s, 9.3, 2.0, 19.6), Vector3(1.0, 1.0, 1.0), WOOD.lightened(0.1))
	# Chariot élévateur au pied du quai
	_forklift(b, _at(s, 10.0, 0, 13.5), s)


## Rampe : largeur, longueur au sol, hauteur ; le haut est du côté +z local avant rotation.
static func _ramp(b: Builder, p: Vector3, width: float, run: float, rise: float, rot: Vector3) -> void:
	var angle := rad_to_deg(atan2(rise, run))
	var slope := sqrt(run * run + rise * rise)
	var basis := Basis.from_euler(rot * PI / 180.0)
	# Dalle inclinée (avec collision), posée de façon que son bord bas touche le sol
	var center := p + basis * Vector3(0, rise * 0.5 - 0.1, 0)
	b.box(center, Vector3(width, 0.2, slope), CONCRETE.darkened(0.05), {rot = rot + Vector3(-angle, 0, 0)})
	# Joue de la rampe (visuel)
	for side in [-1.0, 1.0]:
		b.box(p + basis * Vector3(side * width * 0.5, rise * 0.3, 0.0), Vector3(0.12, rise * 0.6, run * 0.95), SAFETY,
			{rot = rot, col = false})


static func _forklift(b: Builder, p: Vector3, s: float) -> void:
	var no := {col = false}
	var r := _yaw(s, 30)
	var basis := Basis.from_euler(r * PI / 180.0)
	b.box(p + basis * Vector3(0, 0.75, 0), Vector3(1.3, 1.0, 2.0), YELLOW, {rot = r})
	b.box(p + basis * Vector3(0, 1.9, -0.3), Vector3(1.2, 0.1, 1.2), DARK, no.merged({rot = r}))
	for x in [-0.55, 0.55]:
		b.box(p + basis * Vector3(x, 1.4, -0.3), Vector3(0.08, 1.0, 0.08), DARK, no.merged({rot = r}))
		b.box(p + basis * Vector3(x * 0.6, 1.4, 1.1), Vector3(0.1, 2.6, 0.1), STEEL, no.merged({rot = r}))
		b.box(p + basis * Vector3(x * 0.6, 0.12, 1.7), Vector3(0.14, 0.06, 1.1), STEEL, no.merged({rot = r}))
	for x in [-0.66, 0.66]:
		for z in [-0.6, 0.6]:
			b.cyl(p + basis * Vector3(x, 0.32, z), 0.32, 0.32, 0.22, DARK, no.merged({rot = r + Vector3(0, 0, 90), seg = 10}))


# --- couvertures le long du rail ---------------------------------------------------------------

static func _path_cover(b: Builder, s: float) -> void:
	# À l'intérieur du premier virage : caisses et palettes
	_crates(b, _at(s, -7.0, 0, 30.0), s)
	# De l'autre côté du virage : bidons
	for p in [Vector3(-5.0, 0, 17.0), Vector3(-4.2, 0, 16.2), Vector3(-5.6, 0, 16.0)]:
		_barrel(b, _at(s, p.x, 0, p.z), BLUE if p.x > -4.5 else RED)
	# Muret de sacs le long de la ligne droite (à droite et à gauche du rail)
	_low_wall(b, _at(s, -6.8, 0, 13.0), _yaw(s, 0), 3.0)
	_low_wall(b, _at(s, -17.0, 0, 16.0), _yaw(s, 0), 2.6)
	# Filets et casiers de pêche
	b.box(_at(s, -15.6, 0.45, 22.0), Vector3(1.6, 0.9, 1.2), TEAL.darkened(0.2))
	b.box(_at(s, -15.6, 1.1, 22.0), Vector3(1.5, 0.4, 1.1), TEAL.darkened(0.35), {col = false})
	_lamp(b, _at(s, -9.5, 0, 24.5))
	_lamp(b, _at(s, 4.0, 0, 32.0))


static func _barrel(b: Builder, p: Vector3, color: Color) -> void:
	b.cyl(p + Vector3(0, 0.55, 0), 0.42, 0.42, 1.1, color, {seg = 10})
	b.cyl(p + Vector3(0, 0.75, 0), 0.44, 0.44, 0.08, color.darkened(0.3), {seg = 10, col = false})


## Muret bas (couverture accroupie à hauteur de poitrine) : briques claires et chaperon.
static func _low_wall(b: Builder, p: Vector3, rot: Vector3, length: float) -> void:
	b.box(p + Vector3(0, 0.6, 0), Vector3(0.7, 1.2, length), CREAM.darkened(0.08), {rot = rot})
	b.box(p + Vector3(0, 1.25, 0), Vector3(0.85, 0.12, length + 0.15), CONCRETE.darkened(0.2), {rot = rot, col = false})


# --- centre ------------------------------------------------------------------------------------

static func _center(b: Builder, s: float) -> void:
	# Capitainerie : petit bâtiment avec toit et fenêtres, à côté du rail
	var c := _at(s, 9.5, 0, 4.0)
	b.box(c + Vector3(0, 1.8, 0), Vector3(4.6, 3.6, 4.0), WHITE)
	b.box(c + Vector3(0, 3.75, 0), Vector3(5.2, 0.3, 4.6), RED)
	b.prism(c + Vector3(0, 4.4, 0), Vector3(5.2, 1.0, 4.6), RED, {col = false})
	b.box(c + Vector3(0, 2.2, -2.02 * s), Vector3(3.0, 1.0, 0.05), BULB.darkened(0.3), {col = false})
	b.box(c + Vector3(-2.32 * s, 1.2, 0), Vector3(0.05, 2.2, 1.2), DARK_WOOD, {col = false})
	# Mât à drapeau
	b.cyl(c + Vector3(1.8 * s, 5.5, 1.6 * s), 0.06, 0.06, 4.0, WHITE, {seg = 6, col = false})
	b.box(c + Vector3(1.8 * s + 0.5, 7.1, 1.6 * s), Vector3(1.0, 0.6, 0.04), TEAL, {col = false})
	# Conteneur au centre, en biais du rail
	_container(b, _at(s, -3.0, 0, 9.5), false, CONTAINER_COLORS[4 if s > 0 else 1], s)
	# Bancs et bitte d'amarrage décorative
	_low_wall(b, _at(s, 3.0, 0, 5.5), _yaw(s, 53), 2.4)
	_lamp(b, _at(s, 6.0, 0, 9.0))


static func _lamp(b: Builder, p: Vector3) -> void:
	b.cyl(p + Vector3(0, 2.4, 0), 0.12, 0.12, 4.8, DARK, {seg = 6})
	b.cyl(p + Vector3(0, 0.2, 0), 0.28, 0.24, 0.4, DARK, {seg = 8, col = false})
	b.box(p + Vector3(0, 4.9, 0), Vector3(0.5, 0.3, 0.5), DARK, {col = false})
	b.box(p + Vector3(0, 4.68, 0), Vector3(0.4, 0.15, 0.4), BULB, {mat = G, col = false})


# --- décor de fond -----------------------------------------------------------------------------

static func _backdrop(b: Builder, _parent: Node3D) -> void:
	var no := {col = false}
	# Grues portiques sur les quais (bleue à droite côté +z, rouge à gauche côté -z, et inversement)
	for s in [1.0, -1.0]:
		var base := _at(s, 37.0, 0, 18.0)
		var col: Color = BLUE if s > 0 else RED
		for dz in [-4.0, 4.0]:
			for dx in [-3.0, 3.0]:
				b.box(base + Vector3(dx, 9.0, dz), Vector3(0.7, 18.0, 0.7), col, no)
		b.box(base + Vector3(0, 18.5, 0), Vector3(30.0, 1.4, 1.2), col, no)
		b.box(base + Vector3(2.0 * s, 17.0, 0), Vector3(3.0, 2.0, 2.4), YELLOW, no)
		for dz in [-4.0, 4.0]:
			b.box(base + Vector3(0, 12.0, dz), Vector3(6.6, 0.6, 0.6), col, no)
		# Cargo amarré
		var ship := _at(s, 60.0, 0, -10.0)
		b.box(ship + Vector3(0, 2.0, 0), Vector3(12.0, 6.0, 58.0), NAVY, no)
		b.box(ship + Vector3(0, 5.2, 0), Vector3(12.2, 0.6, 58.2), RED, no)
		b.box(ship + Vector3(0, 9.0, -22.0 * s), Vector3(10.0, 7.0, 8.0), WHITE, no)
		for k in 5:
			for h in 2:
				b.box(ship + Vector3(0, 6.8 + h * 2.6, (-12.0 + k * 6.5) * s), Vector3(10.0, 2.5, 6.0),
					CONTAINER_COLORS[(k * 2 + h) % 7], no.merged({mat = S, stripes = 8}))
	# Phare rayé, au bout de la jetée
	var lh := Vector3(-48, 0, -62)
	b.cyl(lh + Vector3(0, 9.0, 0), 3.0, 2.0, 18.0, WHITE, no.merged({mat = S, stripes = 5, seg = 16}))
	b.cyl(lh + Vector3(0, 19.2, 0), 2.3, 2.3, 2.4, BULB, no.merged({mat = G, seg = 12}))
	b.cyl(lh + Vector3(0, 21.4, 0), 2.6, 0.4, 2.0, RED, no.merged({seg = 12}))
	b.box(Vector3(-48, -0.4, -40), Vector3(4.0, 1.2, 40.0), CONCRETE.darkened(0.2), no)
	# Ville au loin, derrière les bases
	for s in [1.0, -1.0]:
		for k in 9:
			var x := -40.0 + k * 10.0
			var h := 8.0 + float((k * 37) % 11)
			var col: Color = [CREAM, BRICK, TEAL.lightened(0.3), YELLOW.lightened(0.2), WHITE][k % 5]
			b.box(Vector3(x, h * 0.5, (HALF_Z + 14.0 + (k % 3) * 4.0) * s), Vector3(8.5, h, 8.0), col, no)
			b.prism(Vector3(x, h + 1.0, (HALF_Z + 14.0 + (k % 3) * 4.0) * s), Vector3(9.0, 2.0, 8.4), BRICK.darkened(0.2),
				no.merged({rot = Vector3(0, 90, 0)}))


# --- convoi ------------------------------------------------------------------------------------

## Locomotive de quai (le convoi), construite autour de l'origine, avant vers +z.
static func build_payload(parent: Node3D) -> void:
	var b := Builder.new(parent)
	var no := {col = false}
	# Châssis et roues
	b.box(Vector3(0, 0.55, 0), Vector3(1.9, 0.35, 3.8), DARK, no)
	for z in [-1.2, 0.0, 1.2]:
		for x in [-0.98, 0.98]:
			b.cyl(Vector3(x, 0.45, z), 0.45, 0.45, 0.16, RED, no.merged({rot = Vector3(0, 0, 90), seg = 14}))
			b.cyl(Vector3(x * 1.02, 0.45, z), 0.16, 0.16, 0.18, YELLOW, no.merged({rot = Vector3(0, 0, 90), seg = 8}))
	b.box(Vector3(0, 0.45, 0), Vector3(2.15, 0.08, 2.6), STEEL, no)
	# Chaudière
	b.cyl(Vector3(0, 1.35, 0.55), 0.78, 0.78, 2.4, TEAL, no.merged({rot = Vector3(90, 0, 0), seg = 16}))
	for z in [-0.3, 0.55, 1.4]:
		b.cyl(Vector3(0, 1.35, z), 0.82, 0.82, 0.1, YELLOW, no.merged({rot = Vector3(90, 0, 0), seg = 16}))
	b.cyl(Vector3(0, 1.35, 1.78), 0.7, 0.7, 0.1, DARK, no.merged({rot = Vector3(90, 0, 0), seg = 16}))
	b.ball(Vector3(0, 1.45, 1.86), 0.2, BULB, no.merged({mat = G}))
	# Cheminée et dôme
	b.cyl(Vector3(0, 2.4, 1.2), 0.22, 0.34, 0.9, DARK, no.merged({seg = 10}))
	b.cyl(Vector3(0, 2.9, 1.2), 0.42, 0.42, 0.14, YELLOW, no.merged({seg = 10}))
	b.ball(Vector3(0, 2.15, 0.2), 0.32, YELLOW, no)
	# Cabine
	b.box(Vector3(0, 1.55, -1.2), Vector3(1.9, 1.7, 1.3), RED, no)
	b.box(Vector3(0, 2.5, -1.2), Vector3(2.2, 0.18, 1.6), DARK, no)
	for x in [-0.96, 0.96]:
		b.box(Vector3(x, 1.9, -1.2), Vector3(0.04, 0.6, 0.8), BULB.darkened(0.2), no)
	# Chasse-pierres
	b.prism(Vector3(0, 0.38, 2.05), Vector3(1.8, 0.5, 0.4), RED, no.merged({rot = Vector3(-90, 0, 0)}))
	# Fanion du convoi
	b.cyl(Vector3(0.7, 3.0, -1.6), 0.03, 0.03, 0.9, WHITE, no.merged({seg = 6}))
	b.box(Vector3(0.95, 3.25, -1.6), Vector3(0.5, 0.32, 0.03), YELLOW, no)
	b.finish()
