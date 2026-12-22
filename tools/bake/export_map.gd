extends SceneTree
# Exporte les triangles d'une carte pour lightbake : godot --headless --path . --script tools/bake/export_map.gd -- fete /tmp/fete.tri
const MAPS := {fete = "res://scripts/world/maps/fete_foraine.gd", port = "res://scripts/world/maps/port_mouettes.gd", arena = "res://scripts/world/arena.gd"}
func _process(_d):
	var args := OS.get_cmdline_user_args()
	var B = load("res://scripts/world/map_builder.gd")
	var node := Node3D.new(); root.add_child(node)
	load(MAPS[args[0]]).build(node)
	var out := PackedFloat32Array(); var n := 0
	var quad := func(x: float, z: float, y: float, c: Color) -> void:
		for t in [[Vector3(-x, y, -z), Vector3(-x, y, z), Vector3(x, y, z)], [Vector3(-x, y, -z), Vector3(x, y, z), Vector3(x, y, -z)]]:
			for p in t: out.append_array([p.x, p.y, p.z])
			out.append_array([c.r, c.g, c.b, 0.0])
	match args[0]:
		"fete": quad.call(140.0, 150.0, 0.0, Color(0.34, 0.25, 0.19)); n += 2
		"port":
			quad.call(33.0, 52.0, 0.0, Color(0.42, 0.41, 0.38)); quad.call(200.0, 200.0, -1.0, Color(0.03, 0.16, 0.28)); n += 4
		_: quad.call(33.0, 33.0, 0.0, Color(0.15, 0.17, 0.27)); n += 2
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		if not mi.mesh is ArrayMesh or String(mi.get_parent().name).begins_with("wheel"): continue
		for s in mi.mesh.get_surface_count():
			var mat = mi.mesh.surface_get_material(s)
			if mat == B.material(B.Mat.HALO): continue
			var glow: float = 1.0 if mat == B.material(B.Mat.GLOW) else 0.0
			var a: Array = mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[0]; var nn: PackedVector3Array = a[1]; var c: PackedColorArray = a[3]; var u2: PackedVector2Array = a[5]; var idx: PackedInt32Array = a[12]
			var xf: Transform3D = mi.global_transform
			for k in range(0, idx.size(), 3):
				var p: Vector3 = xf * v[idx[k]]; var q: Vector3 = xf * v[idx[k + 1]]; var r: Vector3 = xf * v[idx[k + 2]]
				var nor: Vector3 = xf.basis * (nn[idx[k]] + nn[idx[k + 1]] + nn[idx[k + 2]])
				if (q - p).cross(r - p).dot(nor) < 0.0: var t := q; q = r; r = t
				var col: Color = c[idx[k]]
				if u2[idx[k]].x > 0.0: col = col.lerp(Color(1, 0.88, 0.71), 0.5)
				out.append_array([p.x, p.y, p.z, q.x, q.y, q.z, r.x, r.y, r.z, col.r * (0.9 if glow == 0.0 else 1.0), col.g * (0.9 if glow == 0.0 else 1.0), col.b * (0.9 if glow == 0.0 else 1.0), glow]); n += 1
	var f := FileAccess.open(args[1], FileAccess.WRITE)
	f.store_32(n); f.store_buffer(out.to_byte_array()); f.close()
	print("dbg triangles : ", n); quit()
	return false
