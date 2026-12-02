extends RefCounted
## Assemble un décor à partir de formes simples (boîtes, cylindres/cônes, sphères, prismes).
## Les formes sont fusionnées par matériau et par zone de la carte : quelques dizaines d'appels de dessin
## pour toute la carte, au lieu d'un par objet. Les collisions sont regroupées dans un seul corps statique.
## Options communes (dictionnaire o) :
##   rot (Vector3, degrés), col (bool : collision), mat (Mat), stripes (nombre de rayures),
##   group (nom d'un pivot : la forme suit ce nœud, ex. la roue qui tourne), seg (segments d'un cylindre).

enum Mat { SOLID, STRIPE, GLOW }

const CHUNK := 26.0 ## taille (m) des zones de fusion, pour que la caméra ignore ce qui est hors champ

const STRIPE_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
uniform vec3 cream : source_color = vec3(1.0, 0.95, 0.86);
void fragment() {
	float s = step(0.5, fract(UV.x * UV2.x));
	ALBEDO = mix(COLOR.rgb, cream, s);
	ROUGHNESS = 1.0;
}
"""

static var _unit := {} ## formes unitaires déjà calculées
static var _materials := {}

var root: Node3D
var body: StaticBody3D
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
	_add(_unit_box(), Transform3D(rot * Basis.from_scale(size), pos), color, o)
	if o.get("col", true):
		var shape := BoxShape3D.new()
		shape.size = size
		_collider(shape, Transform3D(rot, pos))


## Cylindre (ou cône tronqué si les rayons diffèrent), centré sur pos.
func cyl(pos: Vector3, r_bottom: float, r_top: float, height: float, color: Color, o := {}) -> void:
	var seg: int = o.get("seg", 12)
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
			_collider(c, Transform3D(rot, pos))
		else:
			_convex(unit, scale, Transform3D(rot, pos))


func ball(pos: Vector3, radius: float, color: Color, o := {}) -> void:
	var seg: int = o.get("seg", 8)
	_add(_unit_ball(seg), Transform3D(_rot(o) * Basis.from_scale(Vector3.ONE * radius), pos), color, o)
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
		_convex(unit, size, Transform3D(rot, pos))


## Collision seule (forme invisible).
func solid_box(pos: Vector3, size: Vector3, rot_deg := Vector3.ZERO) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_collider(shape, Transform3D(Basis.from_euler(rot_deg * PI / 180.0), pos))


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
		Mat.STRIPE:
			var sm := ShaderMaterial.new()
			var sh := Shader.new()
			sh.code = STRIPE_SHADER
			sm.shader = sh
			m = sm
		_:
			var std := StandardMaterial3D.new()
			std.vertex_color_use_as_albedo = true
			std.roughness = 1.0
			std.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			std.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			if mat == Mat.GLOW:
				std.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m = std
	_materials[mat] = m
	return m


# --- interne ---------------------------------------------------------------------------------

func _rot(o: Dictionary) -> Basis:
	var r: Vector3 = o.get("rot", Vector3.ZERO)
	return Basis.from_euler(r * PI / 180.0)


func _add(unit: Array, xf: Transform3D, color: Color, o: Dictionary) -> void:
	var mat: int = o.get("mat", Mat.SOLID)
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
	var lin := color.srgb_to_linear()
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


func _collider(shape: Shape3D, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	body.add_child(cs)


func _convex(unit: Array, scale: Vector3, xf: Transform3D) -> void:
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
	_collider(shape, xf)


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
