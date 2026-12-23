extends RefCounted
## Assemble un décor à partir de formes simples (boîtes, cylindres/cônes, sphères, prismes).
## Les formes sont fusionnées par matériau et par zone de la carte : quelques dizaines d'appels de dessin
## pour toute la carte, au lieu d'un par objet. Les collisions sont regroupées dans un seul corps statique.
## Options communes (dictionnaire o) :
##   rot (Vector3, degrés), col (bool : collision), mat (Mat), stripes (nombre de rayures),
##   group (nom d'un pivot : la forme suit ce nœud, ex. la roue qui tourne), seg (segments d'un cylindre).

enum Mat { SOLID, STRIPE, GLOW, HALO }

const LAYER_ROOF := 1 << 12
const CHUNK := 26.0 ## taille (m) des zones de fusion, pour que la caméra ignore ce qui est hors champ

const WorldLight := preload("res://scripts/world/world_light.gd")

static var _unit := {} ## formes unitaires déjà calculées
static var _materials := {}

var root: Node3D
var body: StaticBody3D
var roofs: StaticBody3D ## toits sans collision de jeu, vus seulement par la mesure de l'écho (AudioMix)
var _surfaces := {} ## clé -> Surface

class Surface:
	var mat := 0
	var group := ""
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

var _pivots := {} ## nom -> Transform3D
var _pivot_nodes := {} ## nom -> Node3D (absent pour un modèle, ex. cabine de la grande roue)


func _init(parent: Node3D) -> void:
	root = parent
	body = StaticBody3D.new()
	body.name = "Collisions"
	parent.add_child(body)
	roofs = StaticBody3D.new()
	roofs.name = "Toits"
	roofs.collision_layer = LAYER_ROOF
	roofs.collision_mask = 0
	parent.add_child(roofs)


## Nœud qui porte un groupe de formes (pour les faire tourner). Les positions restent données dans la carte.
func pivot(pivot_name: String, at: Transform3D) -> Node3D:
	var p := Node3D.new()
	p.name = pivot_name
	p.transform = at
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(p)
	_pivots[pivot_name] = at
	_pivot_nodes[pivot_name] = p
	return p


## Groupe sans nœud : ses formes deviennent un maillage récupéré par mesh_of() (ex. pour un MultiMesh).
func template(template_name: String) -> void:
	_pivots[template_name] = Transform3D.IDENTITY


func box(pos: Vector3, size: Vector3, color: Color, o := {}) -> void:
	var rot := _rot(o)
	var thin := minf(size.x, minf(size.y, size.z))
	if o.get("mat", Mat.SOLID) == Mat.SOLID and thin > 0.09 and maxf(absf(pos.x), absf(pos.z) * 0.72) < 42.0:
		_add(_bevel_box(size), Transform3D(rot, pos), color, o) # arêtes adoucies, qui accrochent la lumière
	else:
		_add(_unit_box(), Transform3D(rot * Basis.from_scale(size), pos), color, o)
	if o.get("mat", Mat.SOLID) == Mat.GLOW and size.length() < 1.2:
		_halo(pos, 0.9, color, o)
	if o.get("col", true):
		var shape := BoxShape3D.new()
		shape.size = size
		_collider(shape, Transform3D(rot, pos), _surface_of(color, o))
	else:
		_roof(pos, size, rot, o)


## Cylindre (ou cône tronqué si les rayons diffèrent), centré sur pos.
func cyl(pos: Vector3, r_bottom: float, r_top: float, height: float, color: Color, o := {}) -> void:
	var seg: int = maxi(8, roundi(o.get("seg", 12) * 1.34))
	var ratio := r_top / maxf(r_bottom, 0.001)
	var rot := _rot(o)
	var scale := Vector3(r_bottom, height, r_bottom)
	var unit := _unit_cyl(seg, ratio)
	_add(unit, Transform3D(rot * Basis.from_scale(scale), pos), color, o)
	if o.get("col", true):
		if is_equal_approx(r_top, r_bottom):
			var c := CylinderShape3D.new()
			c.radius = r_bottom
			c.height = height
			_collider(c, Transform3D(rot, pos), _surface_of(color, o))
		else:
			_convex(unit, scale, Transform3D(rot, pos), _surface_of(color, o))


func ball(pos: Vector3, radius: float, color: Color, o := {}) -> void:
	var seg: int = maxi(10, o.get("seg", 8))
	_add(_unit_ball(seg), Transform3D(_rot(o) * Basis.from_scale(Vector3.ONE * radius), pos), color, o)
	if o.get("mat", Mat.SOLID) == Mat.GLOW and radius < 0.5:
		_halo(pos, radius * 4.5, color, o)
	elif radius > 1.2 and color.g > color.r and color.g > color.b:
		# Feuillage : plusieurs boules, pour une silhouette d'arbre plus riche
		for k in 6:
			var a := k * 2.4 + pos.x
			var off := Vector3(cos(a) * 0.72, -0.35 + 0.22 * (k % 4), sin(a) * 0.72) * radius
			_add(_unit_ball(8), Transform3D(Basis.from_scale(Vector3.ONE * radius * (0.5 + 0.07 * (k % 3))), pos + off),
				color.lightened(0.05 * (k % 3)), o)
	if o.get("col", false):
		var s := SphereShape3D.new()
		s.radius = radius
		_collider(s, Transform3D(Basis.IDENTITY, pos))


## Prisme triangulaire : sommet au-dessus de l'abscisse apex (0 = bord gauche, 1 = bord droit).
func prism(pos: Vector3, size: Vector3, color: Color, o := {}) -> void:
	var unit := _unit_prism(o.get("apex", 0.5))
	var rot := _rot(o)
	_add(unit, Transform3D(rot * Basis.from_scale(size), pos), color, o)
	if o.get("col", false):
		_convex(unit, size, Transform3D(rot, pos), _surface_of(color, o))
	else:
		_roof(pos, size, rot, o)


## Grande forme en hauteur sans collision : un toit, que seule la mesure de l'écho perçoit.
func _roof(pos: Vector3, size: Vector3, rot: Basis, o: Dictionary) -> void:
	if size.x < 3.0 or size.z < 3.0 or pos.y < 2.4 or o.has("group"):
		return
	var roof := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = size
	roof.shape = slab
	roof.transform = Transform3D(rot, pos)
	roofs.add_child(roof)


## Collision seule (forme invisible).
func solid_box(pos: Vector3, size: Vector3, rot_deg := Vector3.ZERO) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	# Le sol de la carte est la seule grande dalle : pavés ou béton
	_collider(shape, Transform3D(Basis.from_euler(rot_deg * PI / 180.0), pos), "pierre" if minf(size.x, size.z) > 20.0 else "bois")


func solid_cyl(pos: Vector3, radius: float, height: float) -> void:
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	_collider(c, Transform3D(Basis.IDENTITY, pos))


## Crée les maillages fusionnés. À appeler une fois toutes les formes ajoutées.
func finish() -> void:
	for key in _surfaces:
		var s: Surface = _surfaces[key]
		if s.group != "" and not _pivot_nodes.has(s.group):
			continue # modèle : récupéré par mesh_of()
		var mi := MeshInstance3D.new()
		mi.mesh = _array_mesh([s])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if s.mat == Mat.SOLID \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(_pivot_nodes[s.group] if s.group != "" else root).add_child(mi)


func mesh_of(template_name: String) -> ArrayMesh:
	var list := []
	for key in _surfaces:
		if _surfaces[key].group == template_name:
			list.append(_surfaces[key])
	return _array_mesh(list)


static func material(mat: Mat) -> Material:
	if _materials.has(mat):
		return _materials[mat]
	var m: Material
	match mat:
		Mat.GLOW, Mat.HALO:
			var sm := ShaderMaterial.new()
			sm.shader = WorldLight.shader("glow" if mat == Mat.GLOW else "halo")
			m = sm
		_:
			m = WorldLight.world_material("world")
	_materials[mat] = m
	return m


## Matière devinée d'après la couleur (voir world.gdshader) ; o.tex force une matière.
static func _texture_of(c: Color) -> float:
	var h := c.h * 360.0
	if c.s < 0.2 and c.v > 0.5 and c.v < 0.72:
		return 0.5 # acier
	if h > 14.0 and h < 36.0 and c.s > 0.5 and c.s < 0.7 and c.v < 0.7:
		return 0.25 # bois
	if h > 75.0 and h < 135.0 and c.v < 0.75:
		return 0.75 # feuillage
	if c.s < 0.1 and c.v < 0.9 or (h < 14.0 and c.s > 0.55 and c.v < 0.78 and c.v > 0.5):
		return 1.0 # béton, brique
	return 0.0


## Matière sous les pieds, déduite de la matière dessinée.
func _surface_of(c: Color, o: Dictionary) -> String:
	var tex: float = o.get("tex", _texture_of(c))
	if is_equal_approx(tex, 0.5):
		return "metal"
	if is_equal_approx(tex, 0.75):
		return "herbe"
	return "pierre" if is_equal_approx(tex, 1.0) else "bois"


# --- interne ---------------------------------------------------------------------------------

func _rot(o: Dictionary) -> Basis:
	var r: Vector3 = o.get("rot", Vector3.ZERO)
	return Basis.from_euler(r * PI / 180.0)


func _add(unit: Array, xf: Transform3D, color: Color, o: Dictionary) -> void:
	var mat: int = o.get("mat", Mat.SOLID)
	if mat == Mat.STRIPE:
		mat = Mat.SOLID # même matériau : les rayures sont portées par UV2
	var group: String = o.get("group", "")
	var key: String
	if group != "":
		xf = _pivots[group].affine_inverse() * xf
		key = "%s:%d" % [group, mat]
	else:
		key = "%d:%d:%d" % [mat, floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK)]
	if not _surfaces.has(key):
		var ns := Surface.new()
		ns.mat = mat
		ns.group = group
		_surfaces[key] = ns
	var s: Surface = _surfaces[key]
	var verts: PackedVector3Array = unit[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = unit[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = unit[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = unit[Mesh.ARRAY_INDEX]
	var nb := xf.basis.inverse().transposed()
	# Palette adoucie : ni noirs bouchés ni couleurs pures, la lumière fait le reste
	var gray := color.get_luminance()
	var soft := color.lerp(Color(gray, gray, gray), 0.10)
	soft = Color(maxf(soft.r, 0.10), maxf(soft.g, 0.095), maxf(soft.b, 0.13)) if mat == Mat.SOLID else color
	var lin := soft.srgb_to_linear()
	lin.a = o.get("tex", _texture_of(color))
	var stripes := Vector2(o.get("stripes", 0.0), 0.0)
	var base := s.v.size()
	# Ajout direct dans les tableaux membres (une copie locale ferait recopier tout le tableau à chaque forme).
	for k in verts.size():
		s.v.append(xf * verts[k])
		s.n.append((nb * normals[k]).normalized())
		s.uv.append(uvs[k])
		s.uv2.append(stripes)
		s.c.append(lin)
	for k in indices:
		s.i.append(base + k)


func _array_mesh(list: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for s in list:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s.v
		arrays[Mesh.ARRAY_NORMAL] = s.n
		arrays[Mesh.ARRAY_TEX_UV] = s.uv
		arrays[Mesh.ARRAY_TEX_UV2] = s.uv2
		arrays[Mesh.ARRAY_COLOR] = s.c
		arrays[Mesh.ARRAY_INDEX] = s.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material(s.mat))
	return mesh


## surface : « pierre », « bois », « metal » ou « herbe », pour le bruit des pas.
func _collider(shape: Shape3D, xf: Transform3D, surface := "bois") -> void:
	var cs := CollisionShape3D.new()
	cs.set_meta("surface", surface)
	cs.shape = shape
	cs.transform = xf
	body.add_child(cs)


func _convex(unit: Array, scale: Vector3, xf: Transform3D, surface := "bois") -> void:
	var pts := PackedVector3Array()
	var seen := {}
	for p in unit[Mesh.ARRAY_VERTEX]:
		var q: Vector3 = p * scale
		var k := q.snapped(Vector3.ONE * 0.001)
		if not seen.has(k):
			seen[k] = true
			pts.append(q)
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	_collider(shape, xf, surface)


## Halo autour d'une ampoule : panneau toujours face à la caméra (voir halo.gdshader).
func _halo(pos: Vector3, radius: float, color: Color, o: Dictionary) -> void:
	var group: String = o.get("group", "")
	var key := "%s:%d" % [group, Mat.HALO] if group != "" else "%d:%d:%d" % [Mat.HALO, floori(pos.x / CHUNK), floori(pos.z / CHUNK)]
	if group != "":
		pos = _pivots[group].affine_inverse() * pos
	if not _surfaces.has(key):
		var ns := Surface.new()
		ns.mat = Mat.HALO
		ns.group = group
		_surfaces[key] = ns
	var s: Surface = _surfaces[key]
	var base := s.v.size()
	var lin := color.srgb_to_linear()
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		s.v.append(pos)
		s.n.append(Vector3.UP)
		s.uv.append(corner)
		s.uv2.append(Vector2(radius, fposmod(pos.x * 0.37 + pos.z * 0.73, 3.0)))
		s.c.append(lin)
	for k in [0, 1, 2, 0, 2, 3]:
		s.i.append(base + k)


## Boîte aux arêtes chanfreinées : les 24 sommets d'une boîte ordinaire, rentrés d'un cran, reliés par
## des bandes dont la normale tourne d'une face à l'autre (aucun sommet en plus).
static func _bevel_box(size: Vector3) -> Array:
	var key := "bevel:%.3f:%.3f:%.3f" % [size.x, size.y, size.z]
	if _unit.has(key):
		return _unit[key]
	var h := size * 0.5
	var c := clampf(minf(size.x, minf(size.y, size.z)) * 0.16, 0.015, 0.07)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var id := {} # [axe, signes x y z] -> sommet
	for axis in 3:
		var u := (axis + 1) % 3
		var w := (axis + 2) % 3
		for s in [-1, 1]:
			for su in [-1, 1]:
				for sw in [-1, 1]:
					var p := Vector3.ZERO
					p[axis] = s * h[axis]
					p[u] = su * (h[u] - c)
					p[w] = sw * (h[w] - c)
					var nn := Vector3.ZERO
					nn[axis] = s
					var sg := Vector3i.ZERO
					sg[axis] = s
					sg[u] = su
					sg[w] = sw
					id[[axis, sg]] = v.size()
					v.append(p)
					n.append(nn)
					uv.append(Vector2(su, sw) * 0.5 + Vector2(0.5, 0.5))
	var tri := func(a: int, b: int, d: int) -> void:
		var out: Vector3 = v[a] + v[b] + v[d]
		if (v[b] - v[a]).cross(v[d] - v[a]).dot(out) > 0.0:
			idx.append_array([a, d, b]) # Godot : face avant dans le sens horaire
		else:
			idx.append_array([a, b, d])
	for axis in 3:
		var u := (axis + 1) % 3
		var w := (axis + 2) % 3
		var at := func(ax: int, s: int, su: int, sw: int) -> int:
			var sg := Vector3i.ZERO
			sg[axis] = s
			sg[u] = su
			sg[w] = sw
			return id[[ax, sg]]
		for s in [-1, 1]:
			var q := [at.call(axis, s, -1, -1), at.call(axis, s, 1, -1), at.call(axis, s, 1, 1), at.call(axis, s, -1, 1)]
			tri.call(q[0], q[1], q[2])
			tri.call(q[0], q[2], q[3])
			for su in [-1, 1]: # arête entre la face (axis, s) et la face (u, su), le long de w
				var e := [at.call(axis, s, su, -1), at.call(axis, s, su, 1), at.call(u, s, su, 1), at.call(u, s, su, -1)]
				tri.call(e[0], e[1], e[2])
				tri.call(e[0], e[2], e[3])
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				var sg := Vector3i(sx, sy, sz)
				tri.call(id[[0, sg]], id[[1, sg]], id[[2, sg]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	_unit[key] = arrays
	return arrays


static func _unit_box() -> Array:
	if not _unit.has("box"):
		var m := BoxMesh.new()
		_unit["box"] = m.get_mesh_arrays()
	return _unit["box"]


static func _unit_cyl(seg: int, ratio: float) -> Array:
	var key := "cyl:%d:%.3f" % [seg, ratio]
	if not _unit.has(key):
		var m := CylinderMesh.new()
		m.bottom_radius = 1.0
		m.top_radius = ratio
		m.height = 1.0
		m.radial_segments = seg
		m.rings = 0
		_unit[key] = m.get_mesh_arrays()
	return _unit[key]


static func _unit_ball(seg: int) -> Array:
	var key := "ball:%d" % seg
	if not _unit.has(key):
		var m := SphereMesh.new()
		m.radius = 1.0
		m.height = 2.0
		m.radial_segments = seg
		m.rings = maxi(3, seg / 2)
		_unit[key] = m.get_mesh_arrays()
	return _unit[key]


static func _unit_prism(apex: float) -> Array:
	var key := "prism:%.2f" % apex
	if not _unit.has(key):
		var m := PrismMesh.new()
		m.left_to_right = apex
		m.size = Vector3.ONE
		_unit[key] = m.get_mesh_arrays()
	return _unit[key]


## Sol de la carte : un seul plan, avec le shader « ground ».
static func ground(parent: Node3D, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = size
	mi.mesh = plane
	mi.material_override = WorldLight.ground_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
