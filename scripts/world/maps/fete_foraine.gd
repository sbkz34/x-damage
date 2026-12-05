extends RefCounted
## Carte « Fête foraine » (Point de contrôle). Vue de dessus, x vers la droite, z vers la base bleue :
## - centre : le manège, sur une estrade en pente douce ; c'est le point (rayon 4 m) ;
## - gauche : l'allée des stands, couloir abrité entre deux rangées de stands ;
## - droite : la piste d'autos tamponneuses, surélevée de 1,6 m (rampes côté bases, Zip y monte au double saut) ;
## - entre chaque base et le point : train fantôme (on le traverse : couloir sombre de la porte côté
##   chemin central jusqu'à une sortie sur l'allée des stands), fontaine, stand de chamboule-tout
##   (escalier jusqu'à son toit, poste en hauteur face au point), caisses ;
## - packs de santé : un grand dans le train fantôme, des petits dans l'allée, sur la piste et près
##   du chamboule-tout (aucun sur le point, pour qu'il faille s'en éloigner pour se soigner).
## - bases : une cour fermée avec trois sorties, sous une arche d'entrée.
## La carte est symétrique par rapport au plan z = 0 : chaque équipe a la même moitié.
## Décor de fond (sans collision) : grande roue, montagnes russes, chapiteau, tour de chute libre, arbres.

const Builder := preload("res://scripts/world/map_builder.gd")
const Spinner := preload("res://scripts/world/spinner.gd")

const NAME := "Fête foraine"
const HALF_X := 34.0
const HALF_Z := 50.0
const SPAWN_Z := 44.0
const WALL_H := 5.0
const POINT_RADIUS := 4.0
const DECK_Y := 0.4 ## hauteur du plancher du manège
const SPAWN_FRONT_Z := 36.0 ## façade des bases (sorties)
## Sorties de chaque base : [x début, x fin, hauteur] (gauche, arche, droite)
const SPAWN_OPENINGS := [[-10.0, -7.0, 4.0], [-3.85, 3.85, 5.7], [7.0, 10.0, 4.0]]
## Packs de santé : [position, grand ?] pour la moitié bleue (+z) ; la moitié rouge est le miroir.
const HEALTH_PACKS_HALF := [
	[Vector3(-11.9, 0.0, 19.7), true], # train fantôme, coin intérieur côté point
	[Vector3(-24.0, 0.0, 15.0), false], # allée des stands
	[Vector3(28.2, 1.6, 6.0), false], # piste d'autos tamponneuses
	[Vector3(14.6, 0.0, 15.5), false], # entre le chamboule-tout et la rampe de la piste
]
## Postes tenus par les bots en dehors du point (moitié bleue ; miroir pour la rouge) :
## « perch » = toit du chamboule-tout, « flank » = sortie de l'allée vers le point, « rink » = piste.
const BOT_POSTS_HALF := {
	"perch": [Vector3(9.0, 3.4, 21.0), Vector3(11.5, 3.4, 21.4)],
	"flank": [Vector3(-20.5, 0.0, 9.0), Vector3(-14.0, 0.0, 2.0)],
	"rink": [Vector3(19.5, 1.6, 3.0), Vector3(21.0, 1.6, 8.0)],
}
## Hauteur du toit du chamboule-tout (poste en hauteur)
const ROOF_Y := 3.4


static func health_packs() -> Array:
	var out := []
	for p in HEALTH_PACKS_HALF:
		out.append(p)
		out.append([Vector3(p[0].x, p[0].y, -p[0].z), p[1]])
	return out


## Postes de la moitié d'une équipe (bleue = 0 en +z).
static func bot_posts(team: int) -> Dictionary:
	var s := 1.0 if team == 0 else -1.0
	var out := {}
	for k in BOT_POSTS_HALF:
		out[k] = BOT_POSTS_HALF[k].map(func(v: Vector3) -> Vector3: return Vector3(v.x, v.y, v.z * s))
	return out


## Zone protégée de la base d'une équipe (bleue en +z, rouge en -z).
static func safe_zone(team: int) -> AABB:
	var z0 := SPAWN_FRONT_Z if team == 0 else -HALF_Z - 0.5
	return AABB(Vector3(-14.0, -2.0, z0), Vector3(28.0, 14.0, HALF_Z + 0.5 - SPAWN_FRONT_Z))

const RED := Color(0.9, 0.22, 0.25)
const YELLOW := Color(1.0, 0.78, 0.2)
const BLUE := Color(0.22, 0.5, 0.95)
const TEAL := Color(0.15, 0.72, 0.7)
const PURPLE := Color(0.5, 0.3, 0.75)
const DEEP_PURPLE := Color(0.4, 0.24, 0.6)
const PINK := Color(1.0, 0.52, 0.72)
const GOLD := Color(0.95, 0.72, 0.28)
const WOOD := Color(0.66, 0.44, 0.27)
const DARK_WOOD := Color(0.38, 0.24, 0.16)
const CREAM := Color(0.98, 0.94, 0.86)
const STEEL := Color(0.6, 0.63, 0.7)
const DARK := Color(0.16, 0.14, 0.2)
const BULB := Color(1.0, 0.88, 0.55)
const WATER := Color(0.45, 0.82, 1.0)
const LEAF := Color(0.36, 0.62, 0.3)

const S := Builder.Mat.STRIPE
const G := Builder.Mat.GLOW

const SKY_SHADER := """
shader_type sky;
uniform vec3 top : source_color = vec3(0.32, 0.52, 0.9);
uniform vec3 horizon : source_color = vec3(1.0, 0.8, 0.62);
uniform vec3 ground : source_color = vec3(0.55, 0.62, 0.45);
void sky() {
	float y = EYEDIR.y;
	COLOR = y > 0.0 ? mix(horizon, top, sqrt(min(y * 1.6, 1.0))) : mix(horizon, ground, min(-y * 4.0, 1.0));
}
"""

const GROUND_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
uniform vec3 paving : source_color = vec3(0.86, 0.72, 0.53);
uniform vec3 grout : source_color = vec3(0.72, 0.58, 0.42);
uniform vec3 brick : source_color = vec3(0.78, 0.42, 0.33);
uniform vec3 brick_dark : source_color = vec3(0.62, 0.3, 0.25);
uniform vec3 grass : source_color = vec3(0.42, 0.66, 0.34);
uniform vec2 half_size = vec2(34.0, 50.0);
varying vec3 wp;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	// Dalles de 2 m, légèrement nuancées, joints fins
	vec2 cell = floor(p * 0.5);
	vec2 g = abs(fract(p * 0.5) - 0.5);
	vec3 col = paving * (0.94 + 0.08 * hash(cell));
	col = mix(col, grout, step(0.465, max(g.x, g.y)));
	// Place du manège : anneaux de briques
	float d = length(p);
	if (d < 11.0) {
		float ring = floor(d);
		float ang = atan(p.y, p.x) / 6.2831853 * (12.0 + ring * 6.0);
		float joint = max(step(0.9, fract(d)), step(0.93, fract(ang + ring * 0.5)));
		vec3 b = mix(brick, brick_dark, step(0.5, hash(vec2(ring, floor(ang)))) * 0.6);
		col = mix(b, grout, joint);
		col = mix(col, vec3(0.96, 0.9, 0.78), step(10.6, d));
	}
	// Herbe hors de l'enceinte
	if (abs(p.x) > half_size.x || abs(p.y) > half_size.y) {
		col = grass * (0.92 + 0.1 * hash(floor(p)));
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
"""


static func build(parent: Node3D) -> void:
	var b := Builder.new(parent)
	_ground(b, parent)
	_perimeter(b)
	_carousel(b, parent)
	_plaza_center(b)
	for s in [1.0, -1.0]:
		_spawn_yard(b, s)
		_mid(b, s)
		_alley(b, s)
		_plaza_ring(b, s)
	_rink(b)
	_backdrop(b, parent)
	b.finish()


## Ambiance : fin d'après-midi dorée.
static func setup_environment(env: Environment, sun: DirectionalLight3D) -> void:
	# Ciel : simple dégradé (beaucoup moins coûteux sur téléphone que le ciel procédural de Godot)
	var sky_mat := ShaderMaterial.new()
	var sky_shader := Shader.new()
	sky_shader.code = SKY_SHADER
	sky_mat.shader = sky_shader
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY # calculé une seule fois
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.8, 0.92)
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	sun.light_color = Color(1.0, 0.88, 0.72)
	sun.light_energy = 1.15
	sun.rotation_degrees = Vector3(-40, -62, 0)
	sun.directional_shadow_max_distance = 45.0


# --- sol et enceinte ------------------------------------------------------------------------

static func _ground(b: Builder, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(260, 280)
	mi.mesh = plane
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GROUND_SHADER
	mat.shader = sh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	# Le sol jouable s'arrête aux palissades (le maillage de navigation reste petit).
	b.solid_box(Vector3(0, -0.5, 0), Vector3(HALF_X * 2 + 2, 1, HALF_Z * 2 + 2))


static func _perimeter(b: Builder) -> void:
	var t := 0.6
	# Collisions : quatre grands murs
	b.solid_box(Vector3(HALF_X + t * 0.5, WALL_H * 0.5, 0), Vector3(t, WALL_H, HALF_Z * 2 + 2 * t))
	b.solid_box(Vector3(-HALF_X - t * 0.5, WALL_H * 0.5, 0), Vector3(t, WALL_H, HALF_Z * 2 + 2 * t))
	b.solid_box(Vector3(0, WALL_H * 0.5, HALF_Z + t * 0.5), Vector3(HALF_X * 2, WALL_H, t))
	b.solid_box(Vector3(0, WALL_H * 0.5, -HALF_Z - t * 0.5), Vector3(HALF_X * 2, WALL_H, t))
	# Palissade peinte : panneaux alternés, poteaux, chaperon crème et ampoules
	var no := {col = false}
	for side in [-1.0, 1.0]:
		var x: float = side * (HALF_X + t * 0.5)
		var i := 0
		for z in range(-50, 50, 4):
			b.box(Vector3(x, WALL_H * 0.5, z + 2), Vector3(t, WALL_H, 4), RED if i % 2 == 0 else YELLOW, no)
			b.box(Vector3(x, WALL_H * 0.5 + 0.2, z), Vector3(t + 0.3, WALL_H + 0.4, 0.5), DARK_WOOD, no)
			b.ball(Vector3(x - side * 0.1, WALL_H + 0.55, z + 2), 0.14, BULB, {mat = G, seg = 6})
			i += 1
		b.box(Vector3(x, WALL_H + 0.1, 0), Vector3(t + 0.2, 0.3, HALF_Z * 2), CREAM, no)
		var zz: float = side * (HALF_Z + t * 0.5)
		i = 0
		for xx in range(-34, 34, 4):
			b.box(Vector3(xx + 2, WALL_H * 0.5, zz), Vector3(4, WALL_H, t), YELLOW if i % 2 == 0 else RED, no)
			b.box(Vector3(xx, WALL_H * 0.5 + 0.2, zz), Vector3(0.5, WALL_H + 0.4, t + 0.3), DARK_WOOD, no)
			b.ball(Vector3(xx + 2, WALL_H + 0.55, zz - side * 0.1), 0.14, BULB, {mat = G, seg = 6})
			i += 1
		b.box(Vector3(0, WALL_H + 0.1, zz), Vector3(HALF_X * 2, 0.3, t + 0.2), CREAM, no)


# --- le manège (le point) -------------------------------------------------------------------

static func _carousel(b: Builder, parent: Node3D) -> void:
	# Estrade en pente douce (praticable de partout), plancher, colonne centrale
	b.cyl(Vector3(0, DECK_Y * 0.5, 0), 8.2, 6.8, DECK_Y, RED, {seg = 32, mat = S, stripes = 16})
	b.cyl(Vector3(0, DECK_Y + 0.01, 0), 6.8, 6.8, 0.02, CREAM, {seg = 32, col = false})
	b.cyl(Vector3(0, DECK_Y + 0.02, 0), 2.0, 2.0, 0.02, PINK, {seg = 24, col = false})
	b.cyl(Vector3(0, 2.7, 0), 0.9, 0.9, 4.6, GOLD, {seg = 16, mat = S, stripes = 6})
	b.cyl(Vector3(0, 1.0, 0), 1.15, 1.15, 1.2, PURPLE, {seg = 16})
	# Toit (tourne lentement, sans collision mobile : une collision fixe le remplace)
	var top := b.pivot("carousel_top", Transform3D.IDENTITY)
	var o := {group = "carousel_top", col = false}
	b.cyl(Vector3(0, 6.3, 0), 7.7, 0.35, 2.6, RED, o.merged({mat = S, stripes = 12, seg = 24}))
	b.cyl(Vector3(0, 4.95, 0), 7.75, 7.75, 0.7, YELLOW, o.merged({mat = S, stripes = 24, seg = 24}))
	b.cyl(Vector3(0, 4.57, 0), 7.7, 7.7, 0.04, GOLD, o.merged({seg = 24})) # cache le dessous rayé
	b.ball(Vector3(0, 7.75, 0), 0.45, GOLD, o)
	b.prism(Vector3(0.45, 8.6, 0), Vector3(0.9, 0.6, 0.05), RED, o.merged({apex = 0.0, rot = Vector3(0, 0, -90)}))
	b.cyl(Vector3(0, 8.3, 0), 0.05, 0.05, 1.1, DARK, o)
	for i in 32:
		var a := TAU * i / 32.0
		b.ball(Vector3(sin(a) * 7.85, 4.6, cos(a) * 7.85), 0.13, BULB, o.merged({mat = G, seg = 6}))
	b.solid_cyl(Vector3(0, 6.0, 0), 7.7, 2.8)
	var spin := Spinner.new()
	spin.target = top
	spin.speed = 0.25
	parent.add_child(spin)

	# Chevaux de bois sur leurs barres (couvert à hauteur de poitrine)
	var horse_colors := [CREAM, PINK, TEAL, YELLOW]
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var p := Vector3(sin(a) * 4.9, 0, cos(a) * 4.9)
		var deg := rad_to_deg(a) + 90.0
		var c: Color = horse_colors[i % 4]
		var lift := 0.25 if i % 2 == 0 else -0.05
		b.cyl(p + Vector3(0, 2.7, 0), 0.07, 0.07, 4.6, GOLD, {seg = 6})
		var fwd := Basis(Vector3.UP, a + PI * 0.5) * Vector3(0, 0, 1)
		b.box(p + Vector3(0, 1.45 + lift, 0), Vector3(0.42, 0.55, 1.2), c, {rot = Vector3(0, deg, 0), col = false})
		b.box(p + fwd * 0.62 + Vector3(0, 1.85 + lift, 0), Vector3(0.3, 0.75, 0.32), c, {rot = Vector3(-25, deg, 0), col = false})
		b.box(p + fwd * 0.82 + Vector3(0, 2.15 + lift, 0), Vector3(0.28, 0.3, 0.55), c, {rot = Vector3(0, deg, 0), col = false})
		b.box(p + Vector3(0, 1.76 + lift, 0), Vector3(0.46, 0.08, 0.5), RED, {rot = Vector3(0, deg, 0), col = false})
		for leg in [-0.4, 0.4]:
			b.box(p + fwd * leg + Vector3(0, 0.95 + lift, 0), Vector3(0.12, 0.6, 0.14), c,
				{rot = Vector3(25 if leg > 0 else -25, deg, 0), col = false})
		b.solid_box(p + Vector3(0, 1.45, 0), Vector3(0.5, 1.1, 1.3), Vector3(0, deg, 0))
	# Carrosses (couvert bas sur le point)
	var coach_colors := [BLUE, PURPLE, TEAL, PINK]
	for i in 4:
		var a := TAU * i / 4.0
		var radial := Vector3(sin(a), 0, cos(a))
		var p := radial * 2.75
		var deg := rad_to_deg(a)
		var c: Color = coach_colors[i]
		b.box(p + Vector3(0, DECK_Y + 0.45, 0), Vector3(1.9, 0.9, 1.0), c, {rot = Vector3(0, deg, 0)})
		b.box(p + radial * 0.45 + Vector3(0, DECK_Y + 1.1, 0), Vector3(1.9, 0.6, 0.18), c, {rot = Vector3(0, deg, 0)})
		b.box(p + Vector3(0, DECK_Y + 0.92, 0), Vector3(2.0, 0.08, 1.1), GOLD, {rot = Vector3(0, deg, 0), col = false})


## Panneau photo et lampadaires sur l'axe z = 0 (communs aux deux moitiés).
static func _plaza_center(b: Builder) -> void:
	# Panneau « passe-tête » côté stands
	b.box(Vector3(-12.6, 1.4, 0), Vector3(0.3, 2.8, 3.6), TEAL)
	b.box(Vector3(-12.75, 1.4, 0), Vector3(0.12, 3.1, 3.9), YELLOW, {col = false})
	for z in [-0.8, 0.8]:
		b.cyl(Vector3(-12.44, 2.1, z), 0.32, 0.32, 0.05, DARK, {rot = Vector3(0, 0, 90), col = false, seg = 12})
	# Lampadaires de l'allée, au milieu
	_lamp(b, Vector3(-24, 0, 0))
	_lamp(b, Vector3(-11, 0, 0))
	_lamp(b, Vector3(11, 0, 0))


static func _plaza_ring(b: Builder, s: float) -> void:
	# Chariot à pop-corn (gauche) et à barbe à papa (droite)
	_cart(b, Vector3(-9, 0, 10 * s), RED, YELLOW)
	_cart(b, Vector3(9, 0, 10 * s), PINK, PINK.lerp(CREAM, 0.5))
	# Caisses
	b.box(Vector3(-4.2, 0.5, 14 * s), Vector3(2.2, 1.0, 1.1), WOOD)
	b.box(Vector3(4.6, 0.6, 13.6 * s), Vector3(1.2, 1.2, 1.2), WOOD)
	b.box(Vector3(4.7, 1.6, 13.6 * s), Vector3(0.8, 0.8, 0.8), DARK_WOOD, {rot = Vector3(0, 20 * s, 0)})
	# Banc face au manège, côté piste
	b.box(Vector3(12.4, 0.45, 6 * s), Vector3(0.7, 0.15, 2.4), WOOD, {col = false})
	b.box(Vector3(12.75, 0.8, 6 * s), Vector3(0.12, 0.6, 2.4), WOOD, {col = false})
	b.solid_box(Vector3(12.5, 0.55, 6 * s), Vector3(0.8, 1.1, 2.4))
	# Lampadaires et guirlandes autour de la place
	for x in [-11.0, 11.0]:
		_lamp(b, Vector3(x, 0, 11 * s))
	_garland(b, Vector3(-11, 4.4, 11 * s), Vector3(11, 4.4, 11 * s), 1.0)
	_garland(b, Vector3(-11, 4.4, 11 * s), Vector3(-11, 4.4, 0), 0.6)
	_garland(b, Vector3(11, 4.4, 11 * s), Vector3(11, 4.4, 0), 0.6)


# --- bases ------------------------------------------------------------------------------------

static func _spawn_yard(b: Builder, s: float) -> void:
	var zf := 36.0 * s
	# Façade : murs, guichets et arche ; sorties à gauche (x -10..-7), au centre (-4..4), à droite (7..10)
	for seg in [[-14.0, -10.0], [10.0, 14.0]]:
		var cx: float = (seg[0] + seg[1]) * 0.5
		b.box(Vector3(cx, 2.0, zf), Vector3(seg[1] - seg[0], 4.0, 0.8), BLUE, {mat = S, stripes = 3})
		b.box(Vector3(cx, 4.1, zf), Vector3(seg[1] - seg[0] + 0.2, 0.25, 1.0), CREAM, {col = false})
	for side in [-1.0, 1.0]:
		# Guichet (x 4..7) : cabine, toit, vitre éclairée
		var gx: float = side * 5.5
		b.box(Vector3(gx, 1.6, zf), Vector3(3.0, 3.2, 2.4), RED)
		b.prism(Vector3(gx, 3.6, zf), Vector3(3.4, 0.9, 2.8), YELLOW, {rot = Vector3(0, 90, 0), col = false})
		b.box(Vector3(gx, 1.8, zf - 1.22 * s), Vector3(1.8, 0.9, 0.05), BULB, {mat = G, col = false})
		# Piliers de l'arche
		b.cyl(Vector3(side * 4.3, 3.25, zf), 0.45, 0.45, 6.5, RED, {mat = S, stripes = 4, seg = 12})
		b.ball(Vector3(side * 4.3, 6.7, zf), 0.5, GOLD)
		# Mur latéral de la cour
		b.box(Vector3(side * 14.0, 2.0, (36.0 + 7.0) * s), Vector3(0.8, 4.0, 14.0), BLUE, {mat = S, stripes = 4})
		b.box(Vector3(side * 14.0, 4.1, (36.0 + 7.0) * s), Vector3(1.0, 0.25, 14.2), CREAM, {col = false})
	# Fronton de l'arche avec ampoules
	b.box(Vector3(0, 6.3, zf), Vector3(9.6, 1.0, 0.8), YELLOW)
	b.box(Vector3(0, 7.5, zf), Vector3(6.4, 1.6, 0.4), RED, {col = false})
	for i in 13:
		var x := -4.6 + i * (9.2 / 12.0)
		b.ball(Vector3(x, 5.75, zf - 0.45 * s), 0.13, BULB, {mat = G, seg = 6})
	for i in 9:
		var x := -3.0 + i * 0.75
		b.ball(Vector3(x, 8.4, zf), 0.12, BULB, {mat = G, seg = 6})
	# Auvent dans la cour (visuel)
	for x in [-6.0, 6.0]:
		for z in [40.0, 48.0]:
			b.cyl(Vector3(x, 2.5, z * s), 0.1, 0.1, 5.0, DARK, {col = false, seg = 6})
	b.box(Vector3(0, 5.1, 44 * s), Vector3(13, 0.15, 9), TEAL, {mat = S, stripes = 5, col = false})

	# Coins : chapiteau (droite), roulottes (gauche)
	b.cyl(Vector3(24, 1.75, 43 * s), 6.0, 6.0, 3.5, PURPLE, {mat = S, stripes = 14, seg = 24})
	b.cyl(Vector3(24, 5.5, 43 * s), 6.6, 0.3, 4.0, RED, {mat = S, stripes = 12, seg = 24, col = false})
	b.cyl(Vector3(24, 8.0, 43 * s), 0.06, 0.06, 1.4, DARK, {col = false})
	b.prism(Vector3(24.4, 8.5, 43 * s), Vector3(0.8, 0.5, 0.05), YELLOW, {apex = 0.0, rot = Vector3(0, 0, -90), col = false})
	for c in [[-24.0, 40.0, TEAL], [-23.0, 46.5, PINK]]:
		_caravan(b, Vector3(c[0], 0, c[1] * s), c[2])


static func _caravan(b: Builder, p: Vector3, color: Color) -> void:
	b.box(p + Vector3(0, 1.75, 0), Vector3(8, 2.5, 3), color)
	b.cyl(p + Vector3(0, 3.0, 0), 1.5, 1.5, 8.0, CREAM, {rot = Vector3(0, 0, 90), col = false, seg = 12})
	for x in [-2.5, 0.0, 2.5]:
		b.box(p + Vector3(x, 2.1, 1.52), Vector3(1.2, 0.8, 0.05), BULB, {mat = G, col = false})
		b.box(p + Vector3(x, 2.1, -1.52), Vector3(1.2, 0.8, 0.05), BULB, {mat = G, col = false})
	for x in [-2.6, 2.6]:
		for z in [-1.55, 1.55]:
			b.cyl(p + Vector3(x, 0.55, z), 0.55, 0.55, 0.3, DARK, {rot = Vector3(90, 0, 0), col = false})


# --- entre les bases et le point --------------------------------------------------------------

static func _mid(b: Builder, s: float) -> void:
	# Train fantôme : grand bâtiment qui bloque la vue entre la base et le point
	var tp := Vector3(-9, 0, 23 * s)
	_ghost_train_shell(b, tp, s)
	b.box(tp + Vector3(0, 6.3, 0), Vector3(10.6, 0.6, 10.6), PURPLE, {mat = S, stripes = 9, col = false})
	b.box(tp + Vector3(-3, 8.2, 3 * s), Vector3(3, 3.4, 3), DEEP_PURPLE, {col = false})
	b.cyl(tp + Vector3(-3, 10.9, 3 * s), 2.3, 0.1, 2.0, DARK, {col = false, seg = 4, rot = Vector3(0, 45, 0)})
	b.ball(tp + Vector3(-3, 8.6, 3 * s - 1.55 * s), 0.35, BULB, {mat = G})
	# Entrée (côté chemin central) : yeux lumineux au-dessus de la porte, rails qui entrent
	for z in [-0.6, 0.6]:
		b.ball(tp + Vector3(5.08, 4.4, z), 0.22, Color(0.6, 1.0, 0.4), {mat = G, seg = 6})
	b.box(tp + Vector3(5.1, 3.9, 0), Vector3(0.12, 0.2, 2.6), Color(0.6, 1.0, 0.4), {mat = G, col = false})
	for z in [-0.7, 0.7]:
		b.box(tp + Vector3(6.5, 0.04, z), Vector3(3, 0.08, 0.1), STEEL, {col = false})
	# Façade côté point : fantômes peints
	for x in [-3.0, 0.0, 3.0]:
		b.ball(tp + Vector3(x, 3.6, -5.05 * s), 0.7, CREAM, {col = false, seg = 8})
		b.box(tp + Vector3(x, 2.8, -5.05 * s), Vector3(1.3, 1.4, 0.1), CREAM, {col = false})
		for e in [-0.25, 0.25]:
			b.ball(tp + Vector3(x + e, 3.7, -5.15 * s), 0.15, DARK, {col = false, seg = 6})
		b.ball(tp + Vector3(x, 3.3, -5.15 * s), 0.13, DARK, {col = false, seg = 6})

	# Fontaine (couvert bas, on peut monter sur la margelle)
	var fp := Vector3(2, 0, 24 * s)
	b.cyl(fp + Vector3(0, 0.4, 0), 2.8, 2.8, 0.8, CREAM, {seg = 24})
	b.cyl(fp + Vector3(0, 0.82, 0), 2.5, 2.5, 0.06, WATER, {seg = 24, col = false})
	b.cyl(fp + Vector3(0, 1.8, 0), 0.35, 0.35, 2.0, CREAM, {seg = 10})
	b.cyl(fp + Vector3(0, 2.9, 0), 0.4, 1.3, 0.5, CREAM, {seg = 16, col = false})
	b.cyl(fp + Vector3(0, 3.16, 0), 1.2, 1.2, 0.04, WATER, {seg = 16, col = false})
	b.ball(fp + Vector3(0, 3.55, 0), 0.4, GOLD, {col = false})

	# Chamboule-tout : stand ouvert vers l'allée centrale ; escalier jusqu'au toit (poste en hauteur)
	var cp := Vector3(10, 0, 23 * s)
	_roof_stairs(b, cp, s)
	b.box(cp + Vector3(2.9, 1.6, 0), Vector3(0.3, 3.2, 6), YELLOW)
	for z in [-2.9, 2.9]:
		b.box(cp + Vector3(0, 1.6, z), Vector3(6, 3.2, 0.3), YELLOW, {mat = S, stripes = 3})
	b.box(cp + Vector3(-2.8, 0.55, 0), Vector3(0.5, 1.1, 5.5), RED)
	b.box(cp + Vector3(0, 3.3, 0), Vector3(6.4, 0.2, 6.4), RED, {mat = S, stripes = 4})
	b.box(cp + Vector3(-3.15, 2.95, 0), Vector3(0.12, 0.6, 6.4), RED, {mat = S, stripes = 8, col = false})
	b.box(cp + Vector3(2.2, 1.2, 0), Vector3(1.0, 0.1, 4.6), WOOD, {col = false})
	var can_colors := [RED, BLUE, TEAL, YELLOW]
	for row in 3:
		for i in 3 - row:
			b.cyl(cp + Vector3(2.2, 1.45 + row * 0.42, (i - (2 - row) * 0.5) * 0.45), 0.18, 0.18, 0.4,
				can_colors[(row + i) % 4], {col = false, seg = 8})
	for z in [-1.8, 1.8]:
		b.cyl(cp + Vector3(2.2, 1.45, z), 0.18, 0.18, 0.4, PINK, {col = false, seg = 8})
	for i in 5:
		b.ball(cp + Vector3(-3.2, 3.0, -2.6 + i * 1.3), 0.12, BULB, {mat = G, seg = 6})

	# Caisses et bottes de foin sur les chemins
	b.box(Vector3(-2.6, 0.5, 31 * s), Vector3(2.2, 1.0, 1.1), WOOD)
	b.box(Vector3(3.4, 0.6, 30.5 * s), Vector3(1.2, 1.2, 1.2), WOOD, {rot = Vector3(0, 15, 0)})
	b.box(Vector3(4.9, 0.5, 30.2 * s), Vector3(1.0, 1.0, 1.0), DARK_WOOD, {rot = Vector3(0, -10, 0)})
	for p in [Vector3(-16.5, 0, 30.5 * s), Vector3(18.5, 0, 28 * s)]:
		b.box(p + Vector3(0, 0.5, 0), Vector3(2.0, 1.0, 1.2), YELLOW.lerp(WOOD, 0.35))
		b.box(p + Vector3(0.3, 1.45, 0), Vector3(1.8, 0.9, 1.1), YELLOW.lerp(WOOD, 0.25), {rot = Vector3(0, 12, 0)})
	# Lampadaires du chemin central
	_lamp(b, Vector3(-3.4, 0, 18 * s))
	_lamp(b, Vector3(6.4, 0, 18 * s))
	_garland(b, Vector3(-3.4, 4.4, 18 * s), Vector3(6.4, 4.4, 18 * s), 0.7)


## Train fantôme creux (10 × 10 m, 6 m de haut) : porte à l'est (côté chemin central), sortie à l'ouest
## vers l'allée des stands, côté base. Dedans : un décor central qui casse les lignes de tir, un
## plafond bas, des lumières vertes et le grand pack de santé.
static func _ghost_train_shell(b: Builder, tp: Vector3, s: float) -> void:
	var t := 0.5
	var wall := DEEP_PURPLE
	# Murs côté point et côté base (pleins)
	for side in [-1.0, 1.0]:
		b.box(tp + Vector3(0, 3, side * (5.0 - t * 0.5)), Vector3(10, 6, t), wall)
	# Mur est : porte de 2,6 m au centre (z = tp.z), 3,2 m de haut
	for zz in [[-4.5, -1.3], [1.3, 4.5]]:
		var cz: float = (zz[0] + zz[1]) * 0.5
		b.box(tp + Vector3(5.0 - t * 0.5, 3, cz), Vector3(t, 6, zz[1] - zz[0]), wall)
	b.box(tp + Vector3(5.0 - t * 0.5, 4.6, 0), Vector3(t, 2.8, 2.6), wall)
	# Mur ouest : sortie de 2,6 m côté base (z de 1,5 à 4,1 vers la base)
	var exit_c := 2.8 * s
	b.box(tp + Vector3(-5.0 + t * 0.5, 3, (1.5 * s + -4.5 * s) * 0.5), Vector3(t, 6, 6.0), wall)
	b.box(tp + Vector3(-5.0 + t * 0.5, 3, 4.5 * s), Vector3(t, 6, 0.8), wall)
	b.box(tp + Vector3(-5.0 + t * 0.5, 4.6, exit_c), Vector3(t, 2.8, 2.6), wall)
	# Plafond intérieur bas et toit plat (le haut du bâtiment)
	b.box(tp + Vector3(0, 3.6, 0), Vector3(9.2, 0.4, 9.2), DARK.lightened(0.05))
	b.box(tp + Vector3(0, 5.9, 0), Vector3(10, 0.2, 10), wall, {col = false})
	# Sol sombre et rails qui serpentent
	b.box(tp + Vector3(0, 0.01, 0), Vector3(9.0, 0.02, 9.0), Color(0.2, 0.16, 0.26), {col = false})
	for z in [-0.7, 0.7]:
		b.box(tp + Vector3(3.2, 0.04, z), Vector3(2.6, 0.08, 0.1), STEEL, {col = false})
	# Décor central : cercueil dressé et pierre tombale (casse la ligne de vue porte → sortie)
	var mid := tp + Vector3(-0.6, 0, 0.3 * s)
	b.box(mid + Vector3(0, 1.3, 0), Vector3(2.6, 2.6, 2.2), DARK_WOOD)
	b.box(mid + Vector3(1.32, 1.5, 0), Vector3(0.05, 1.8, 0.9), PURPLE, {col = false})
	b.ball(mid + Vector3(1.36, 2.1, -0.2), 0.12, Color(0.6, 1.0, 0.4), {mat = G, seg = 6, col = false})
	b.ball(mid + Vector3(1.36, 2.1, 0.2), 0.12, Color(0.6, 1.0, 0.4), {mat = G, seg = 6, col = false})
	b.box(tp + Vector3(1.6, 0.6, -3.9 * s), Vector3(1.6, 1.2, 0.4), STEEL.darkened(0.2)) # pierre tombale (couvert bas)
	# Fantômes suspendus et lumières vertes au plafond
	for p in [Vector3(2.5, 2.95, -2.8), Vector3(-2.8, 2.95, 1.4), Vector3(1.8, 2.95, 3.0)]:
		var gp := tp + Vector3(p.x, p.y, p.z * s)
		b.ball(gp, 0.42, CREAM, {col = false, seg = 8})
		b.box(gp + Vector3(0, -0.45, 0), Vector3(0.75, 0.6, 0.7), CREAM, {col = false})
		for e in [-0.14, 0.14]:
			b.ball(gp + Vector3(e, 0.05, 0.38 * s * -1.0), 0.08, DARK, {col = false, seg = 6})
	for p in [Vector2(3.0, 0), Vector2(-3.0, 0), Vector2(0, 3.2), Vector2(0, -3.2)]:
		b.ball(tp + Vector3(p.x, 3.35, p.y), 0.18, Color(0.55, 1.0, 0.45), {mat = G, seg = 6, col = false})
	# Cadres lumineux des deux ouvertures
	b.box(tp + Vector3(5.05, 3.3, 0), Vector3(0.12, 0.15, 2.8), Color(0.6, 1.0, 0.4), {mat = G, col = false})
	b.box(tp + Vector3(-5.05, 3.3, exit_c), Vector3(0.12, 0.15, 2.8), Color(0.6, 1.0, 0.4), {mat = G, col = false})
	b.box(tp + Vector3(-5.1, 4.3, exit_c), Vector3(0.1, 0.7, 2.4), RED, {col = false})


## Escalier de bois le long du mur du chamboule-tout côté base, jusqu'à son toit (3,4 m), avec un
## parapet de caisses face au point. La collision est une rampe lisse sous les marches.
static func _roof_stairs(b: Builder, cp: Vector3, s: float) -> void:
	var z := cp.z + 4.0 * s # le long du mur côté base, à l'extérieur
	var x0 := cp.x - 4.6 # bas de l'escalier
	var run := 7.2
	var steps := 12
	for i in steps:
		var h := ROOF_Y * (i + 1) / steps
		var x := x0 + run * (i + 0.5) / steps
		b.box(Vector3(x, h - 0.12, z), Vector3(run / steps + 0.02, 0.24, 1.7), WOOD if i % 2 == 0 else WOOD.lightened(0.08),
			{col = false})
		b.box(Vector3(x, (h - 0.24) * 0.5, z + 0.8 * s), Vector3(run / steps, maxf(h - 0.24, 0.02), 0.1), DARK_WOOD, {col = false})
	# Rampe de collision (pente d'environ 25°) puis palier contre le bord du toit
	var angle := rad_to_deg(atan2(ROOF_Y, run))
	var slope := sqrt(run * run + ROOF_Y * ROOF_Y)
	b.solid_box(Vector3(x0 + run * 0.5, ROOF_Y * 0.5 - 0.1, z), Vector3(slope, 0.2, 1.7), Vector3(0, 0, angle))
	b.box(Vector3(cp.x + 3.1, ROOF_Y - 0.1, z), Vector3(1.6, 0.2, 1.7), WOOD.darkened(0.1))
	# Rampe à main côté vide
	b.box(Vector3(x0 + run * 0.5, ROOF_Y * 0.5 + 0.85, z + 0.82 * s), Vector3(slope, 0.08, 0.08), RED,
		{rot = Vector3(0, 0, angle), col = false})
	# Parapet de caisses au bord du toit côté point (couvert accroupi), avec un passage au milieu
	for px in [cp.x - 2.2, cp.x + 2.0]:
		b.box(Vector3(px, ROOF_Y + 0.45, cp.z - 2.85 * s), Vector3(1.7, 0.9, 0.7), WOOD)
	b.box(Vector3(cp.x + 2.4, ROOF_Y + 0.35, cp.z + 1.2 * s), Vector3(0.9, 0.7, 0.9), DARK_WOOD, {rot = Vector3(0, 25, 0)})


# --- allée des stands (flanc gauche) ----------------------------------------------------------

static func _alley(b: Builder, s: float) -> void:
	var colors := [RED, BLUE, YELLOW, TEAL, PINK]
	# Rangée extérieure, contre la palissade : stands de 5,6 m, comptoir côté allée
	for i in 5:
		var z := (3.5 + i * 6.0) * s
		var c: Color = colors[i]
		var xf := -29.6 # devant
		for dz in [-2.8, 2.8]:
			b.box(Vector3(-31.6, 1.6, z + dz), Vector3(4.0, 3.2, 0.25), CREAM)
			b.box(Vector3(xf, 2.3, z + dz), Vector3(0.3, 4.6, 0.3), DARK_WOOD)
		b.box(Vector3(xf, 0.55, z), Vector3(0.5, 1.1, 5.3), c)
		b.box(Vector3(-31.4, 3.45, z), Vector3(4.8, 0.2, 5.9), c, {mat = S, stripes = 5, rot = Vector3(0, 0, -8)})
		b.box(Vector3(xf + 0.25, 3.0, z), Vector3(0.1, 0.6, 5.6), c, {mat = S, stripes = 9, col = false})
		for k in 5:
			b.ball(Vector3(xf + 0.3, 2.75, z - 2.2 + k * 1.1), 0.11, BULB, {mat = G, seg = 6})
		# Lots à gagner : peluches sur une étagère
		b.box(Vector3(-32.9, 1.9, z), Vector3(0.8, 0.1, 5.0), WOOD, {col = false})
		for k in 4:
			var pc: Color = colors[(i + k + 1) % 5]
			var pz := z - 1.8 + k * 1.2
			b.ball(Vector3(-32.9, 2.25, pz), 0.28, pc, {col = false, seg = 8})
			b.ball(Vector3(-32.9, 2.7, pz), 0.2, pc, {col = false, seg = 8})
	# Rangée intérieure : dos (plein) face au point, comptoir côté allée ; passages de 3 m entre stands
	for i in 3:
		var z := (5.0 + i * 8.0) * s
		var c: Color = colors[(i + 2) % 5]
		b.box(Vector3(-15.7, 1.7, z), Vector3(0.4, 3.4, 5.0), c.lerp(CREAM, 0.15))
		for dz in [-2.4, 2.4]:
			b.box(Vector3(-17.0, 1.7, z + dz), Vector3(2.6, 3.4, 0.25), CREAM)
			b.box(Vector3(-18.4, 2.3, z + dz), Vector3(0.3, 4.6, 0.3), DARK_WOOD)
		b.box(Vector3(-18.3, 0.55, z), Vector3(0.5, 1.1, 4.5), c)
		b.box(Vector3(-17.2, 3.55, z), Vector3(3.6, 0.2, 5.4), c, {mat = S, stripes = 5, rot = Vector3(0, 0, 8)})
		b.box(Vector3(-18.9, 3.1, z), Vector3(0.1, 0.6, 5.2), c, {mat = S, stripes = 9, col = false})
		# Stand de tir : cibles rondes au fond
		for k in 3:
			var tz := z - 1.4 + k * 1.4
			b.cyl(Vector3(-15.95, 2.0, tz), 0.4, 0.4, 0.06, CREAM, {rot = Vector3(0, 0, 90), col = false, seg = 12})
			b.cyl(Vector3(-15.98, 2.0, tz), 0.22, 0.22, 0.06, RED, {rot = Vector3(0, 0, 90), col = false, seg = 12})
	# Guirlandes de fanions au-dessus de l'allée
	for z in [2.4, 9.0, 15.0, 21.0, 27.5]:
		_bunting(b, Vector3(-29.6, 4.5, z * s), Vector3(-18.4, 4.5, z * s))
	_garland(b, Vector3(-24, 4.6, 0), Vector3(-24, 4.6, 30 * s), 1.0)
	_lamp(b, Vector3(-24, 0, 30.5 * s))


# --- autos tamponneuses (flanc droit, surélevé) -----------------------------------------------

static func _rink(b: Builder) -> void:
	var h := 1.6
	b.box(Vector3(23, h * 0.5, 0), Vector3(14, h, 24), STEEL.darkened(0.25))
	b.box(Vector3(23, h + 0.01, 0), Vector3(13.6, 0.02, 23.6), Color(0.3, 0.34, 0.5), {col = false})
	for x in [16.05, 29.95]:
		b.box(Vector3(x, h * 0.5, 0), Vector3(0.12, h, 24), YELLOW, {mat = S, stripes = 12, col = false})
	# Bordures (couvert bas) ; ouverture face au point (saut possible) et aux rampes
	var rail := YELLOW
	for seg in [[-12.0, -3.0], [3.0, 12.0]]:
		b.box(Vector3(16.25, h + 0.35, (seg[0] + seg[1]) * 0.5), Vector3(0.5, 0.7, seg[1] - seg[0]), rail)
	b.box(Vector3(29.75, h + 0.35, 0), Vector3(0.5, 0.7, 24), rail)
	for s in [1.0, -1.0]:
		for seg in [[16.0, 20.0], [25.0, 30.0]]:
			b.box(Vector3((seg[0] + seg[1]) * 0.5, h + 0.35, 11.75 * s), Vector3(seg[1] - seg[0], 0.7, 0.5), rail)
		# Rampe pleine (z de 12 à 21) côté chaque base
		b.prism(Vector3(22.5, h * 0.5, 16.5 * s), Vector3(9, h, 5), STEEL.darkened(0.1),
			{apex = 0.0, rot = Vector3(0, -90 * s, 0), col = true})
	# Toit sur poteaux, guirlande d'ampoules
	for x in [16.6, 29.4]:
		for z in [-11.4, 0.0, 11.4]:
			b.cyl(Vector3(x, h + 2.25, z), 0.18, 0.18, 4.5, RED, {seg = 8})
	b.box(Vector3(23, 6.3, 0), Vector3(14.6, 0.35, 24.6), BLUE)
	for x in [15.7, 30.3]:
		b.box(Vector3(x, 5.85, 0), Vector3(0.12, 0.8, 24.6), BLUE, {mat = S, stripes = 14, col = false})
	for z in [-12.3, 12.3]:
		b.box(Vector3(23, 5.85, z), Vector3(14.6, 0.8, 0.12), BLUE, {mat = S, stripes = 9, col = false})
	for i in 4:
		for j in 7:
			b.ball(Vector3(18 + i * 3.3, 5.95, -10.5 + j * 3.5), 0.16, BULB, {mat = G, seg = 6})
	# Autos (couvert sur la piste)
	var cars := [[20.0, -6.0, 20.0, RED], [26.0, -1.5, -35.0, BLUE], [20.8, 4.0, 160.0, TEAL], [25.6, 8.0, 95.0, PINK]]
	for car in cars:
		var p := Vector3(car[0], h, car[1])
		var r := Vector3(0, car[2], 0)
		b.box(p + Vector3(0, 0.3, 0), Vector3(1.8, 0.35, 2.4), DARK, {rot = r, col = false})
		b.box(p + Vector3(0, 0.55, 0), Vector3(1.5, 0.5, 2.0), car[3], {rot = r, col = false})
		var back := Basis.from_euler(r * PI / 180.0) * Vector3(0, 0, 0.75)
		b.box(p + back + Vector3(0, 1.0, 0), Vector3(1.4, 0.6, 0.3), car[3], {rot = r, col = false})
		b.cyl(p + back + Vector3(0, 2.9, 0), 0.04, 0.04, 3.2, STEEL, {col = false, seg = 4})
		b.solid_box(p + Vector3(0, 0.55, 0), Vector3(1.8, 1.1, 2.4), r)


# --- petits éléments --------------------------------------------------------------------------

static func _lamp(b: Builder, p: Vector3) -> void:
	b.cyl(p + Vector3(0, 2.2, 0), 0.12, 0.12, 4.4, DARK, {seg = 6})
	b.cyl(p + Vector3(0, 0.2, 0), 0.3, 0.25, 0.4, DARK, {seg = 8, col = false})
	b.ball(p + Vector3(0, 4.65, 0), 0.32, BULB, {mat = G})
	b.cyl(p + Vector3(0, 4.95, 0), 0.4, 0.05, 0.3, DARK, {seg = 8, col = false})


static func _cart(b: Builder, p: Vector3, body: Color, treat: Color) -> void:
	b.box(p + Vector3(0, 0.8, 0), Vector3(2.0, 1.0, 1.2), body)
	b.box(p + Vector3(0, 1.75, 0), Vector3(1.7, 0.9, 1.0), CREAM.lerp(Color.WHITE, 0.5), {col = false})
	for i in 5:
		b.ball(p + Vector3(-0.6 + i * 0.3, 1.55 + (i % 2) * 0.1, 0), 0.25, treat, {col = false, seg = 6})
	b.box(p + Vector3(0, 2.3, 0), Vector3(2.3, 0.15, 1.5), body, {mat = S, stripes = 4, col = false})
	for x in [-0.75, 0.75]:
		b.cyl(p + Vector3(x, 0.35, 0.62), 0.35, 0.35, 0.12, DARK, {rot = Vector3(90, 0, 0), col = false, seg = 10})
	b.solid_box(p + Vector3(0, 1.2, 0), Vector3(2.2, 2.4, 1.3))


## Guirlande d'ampoules entre deux points, avec un léger affaissement.
static func _garland(b: Builder, a: Vector3, c: Vector3, sag: float) -> void:
	var n := maxi(2, int(a.distance_to(c) / 0.9))
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(c, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0)
		b.ball(p, 0.11, BULB, {mat = G, seg = 6})


## Guirlande de fanions colorés.
static func _bunting(b: Builder, a: Vector3, c: Vector3) -> void:
	var colors := [RED, YELLOW, BLUE, TEAL, PINK]
	var n := int(a.distance_to(c) / 0.7)
	var dir := (c - a).normalized()
	var deg := rad_to_deg(atan2(dir.x, dir.z)) + 90.0
	for i in n:
		var t := (i + 0.5) / n
		var p := a.lerp(c, t) + Vector3(0, -0.9 * 4.0 * t * (1.0 - t) - 0.25, 0)
		b.prism(p, Vector3(0.45, 0.5, 0.03), colors[i % 5], {rot = Vector3(180, deg, 0), col = false})


# --- décor de fond (hors de l'enceinte, sans collision) ---------------------------------------

static func _backdrop(b: Builder, parent: Node3D) -> void:
	var no := {col = false}
	# Grande roue, à droite
	var hub := Vector3(58, 25, 0)
	var r := 18.0
	for side in [-1.0, 1.0]:
		for lean in [-1.0, 1.0]:
			var foot := Vector3(hub.x + side * 2.2, 0, lean * 9.5)
			var mid := (foot + hub + Vector3(side * 1.0, 0, 0)) * 0.5
			var length := foot.distance_to(hub)
			b.box(mid, Vector3(0.6, length, 0.6), STEEL, no.merged({rot = Vector3(-lean * rad_to_deg(atan2(9.5, 25.0)), 0, 0)}))
	var wheel := b.pivot("wheel", Transform3D(Basis.IDENTITY, hub))
	var w := {group = "wheel", col = false}
	var segs := 36
	for side in [-1.2, 1.2]:
		for i in segs:
			var a := TAU * (i + 0.5) / segs
			var p := hub + Vector3(side, sin(a) * r, cos(a) * r)
			b.box(p, Vector3(0.35, 0.35, TAU * r / segs + 0.1), RED, w.merged({rot = Vector3(90.0 - rad_to_deg(a), 0, 0)}))
			b.ball(hub + Vector3(side * 1.1, sin(a) * (r + 0.3), cos(a) * (r + 0.3)), 0.2, BULB, w.merged({mat = G, seg = 6}))
	for i in 18:
		var a := TAU * i / 18.0
		var p := hub + Vector3(0, sin(a) * r * 0.5, cos(a) * r * 0.5)
		b.box(p, Vector3(0.18, 0.18, r), CREAM, w.merged({rot = Vector3(-rad_to_deg(a), 0, 0)}))
	b.cyl(hub, 1.4, 1.4, 3.0, GOLD, w.merged({rot = Vector3(0, 0, 90), seg = 12}))
	# Nacelles (MultiMesh qui reste à l'endroit)
	b.template("cabin")
	var cb := {group = "cabin", col = false}
	b.box(Vector3(0, 0, 0), Vector3(1.6, 1.3, 2.0), CREAM, cb)
	b.box(Vector3(0, 0.75, 0), Vector3(1.9, 0.2, 2.3), RED, cb.merged({mat = S, stripes = 4}))
	b.box(Vector3(0, 0.15, 0), Vector3(1.62, 0.5, 1.6), BULB, cb.merged({mat = G}))
	b.box(Vector3(0, 1.2, 0), Vector3(0.12, 0.9, 0.12), STEEL, cb)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 12
	mm.mesh = b.mesh_of("cabin")
	var cabins := MultiMeshInstance3D.new()
	cabins.multimesh = mm
	cabins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cabins.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cabins.custom_aabb = AABB(Vector3(hub.x - 3, 0, -r - 3), Vector3(6, hub.y + r + 3, 2 * r + 6))
	parent.add_child(cabins)
	var spin := Spinner.new()
	spin.target = wheel
	spin.axis = Vector3.RIGHT
	spin.speed = 0.06
	spin.cabins = cabins
	spin.cabin_radius = r
	parent.add_child(spin)

	# Montagnes russes, à gauche
	var prev := Vector3.ZERO
	for i in 49:
		var z := -72.0 + i * 3.0
		var y := 11.0 + 6.0 * sin(z / 11.0) + 2.5 * sin(z / 4.7 + 1.0)
		var x := -54.0 + 3.0 * sin(z / 17.0)
		var p := Vector3(x, y, z)
		if i > 0:
			var mid := (p + prev) * 0.5
			var d := p - prev
			var pitch := -rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))
			var yaw := rad_to_deg(atan2(d.x, d.z))
			for off in [-0.8, 0.8]:
				b.box(mid + Vector3(off, 0, 0), Vector3(0.25, 0.25, d.length() + 0.05), RED,
					no.merged({rot = Vector3(pitch, yaw, 0)}))
			b.box(mid + Vector3(0, -0.15, 0), Vector3(2.0, 0.12, 0.35), DARK, no.merged({rot = Vector3(pitch, yaw, 0)}))
		if i % 2 == 0:
			b.cyl(Vector3(x, y * 0.5 - 0.2, z), 0.22, 0.22, y - 0.4, CREAM, no.merged({seg = 6}))
		prev = p

	# Grand chapiteau derrière la base bleue
	var tent := Vector3(4, 0, 72)
	b.cyl(tent + Vector3(0, 3.5, 0), 16, 16, 7, RED, no.merged({mat = S, stripes = 20, seg = 32}))
	b.cyl(tent + Vector3(0, 13, 0), 17, 0.6, 12, YELLOW, no.merged({mat = S, stripes = 16, seg = 32}))
	b.cyl(tent + Vector3(0, 20.5, 0), 0.15, 0.15, 3, DARK, no)
	b.prism(tent + Vector3(1.2, 21.5, 0), Vector3(2.4, 1.2, 0.1), BLUE, no.merged({apex = 0.0, rot = Vector3(0, 0, -90)}))
	# Tour de chute libre derrière la base rouge
	var tower := Vector3(-4, 0, -70)
	b.cyl(tower + Vector3(0, 1, 0), 4.5, 4.5, 2, DARK, no.merged({seg = 16}))
	b.cyl(tower + Vector3(0, 18, 0), 1.6, 1.6, 34, BLUE, no.merged({mat = S, stripes = 4, seg = 12}))
	b.cyl(tower + Vector3(0, 22, 0), 3.4, 3.4, 1.4, YELLOW, no.merged({seg = 16}))
	b.cyl(tower + Vector3(0, 36, 0), 2.2, 0.2, 3, RED, no.merged({seg = 12}))
	for i in 12:
		var a := TAU * i / 12.0
		b.ball(tower + Vector3(sin(a) * 3.5, 22.8, cos(a) * 3.5), 0.25, BULB, no.merged({mat = G, seg = 6}))
	# Arbres autour de l'enceinte
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 46:
		var p: Vector3
		match i % 4:
			0: p = Vector3(rng.randf_range(-44, -38), 0, rng.randf_range(-60, 60))
			1: p = Vector3(rng.randf_range(38, 46), 0, rng.randf_range(-60, 60))
			2: p = Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(54, 60))
			_: p = Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-60, -54))
		if p.distance_to(Vector3(58, 0, 0)) < 12.0:
			continue
		var size := rng.randf_range(2.2, 3.6)
		b.cyl(p + Vector3(0, 1.4, 0), 0.35, 0.3, 2.8, DARK_WOOD, no.merged({seg = 6}))
		b.ball(p + Vector3(0, 2.6 + size * 0.8, 0), size, LEAF.lightened(rng.randf_range(-0.05, 0.12)), no.merged({seg = 8}))
