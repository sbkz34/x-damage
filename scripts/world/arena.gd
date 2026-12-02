extends RefCounted
## Arène grise de test : sol quadrillé (1 m / 4 m), murs, couverts, plateforme avec rampe, piliers
## et une zone centrale qui préfigure le Point de contrôle.

const Palette := preload("res://scripts/core/palette.gd")

const SIZE := 64.0
const WALL_HEIGHT := 4.0

const GRID_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
uniform vec3 base_color : source_color = vec3(0.45, 0.47, 0.52);
uniform vec3 line_color : source_color = vec3(0.3, 0.31, 0.36);
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 g1 = abs(fract(world_pos.xz) - 0.5);
	vec2 g4 = abs(fract(world_pos.xz * 0.25) - 0.5);
	float thin = step(0.47, max(g1.x, g1.y)) * 0.5;
	float thick = step(0.488, max(g4.x, g4.y));
	ALBEDO = mix(base_color, line_color, max(thin, thick));
	ROUGHNESS = 1.0;
}
"""


static func build(parent: Node3D) -> void:
	var half := SIZE * 0.5
	var floor_mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = GRID_SHADER
	floor_mat.shader = shader
	_box(parent, Vector3(0, -0.5, 0), Vector3(SIZE, 1, SIZE), floor_mat)

	var wall := Palette.toon(Palette.WALL)
	_box(parent, Vector3(0, WALL_HEIGHT * 0.5, -half), Vector3(SIZE, WALL_HEIGHT, 1), wall)
	_box(parent, Vector3(0, WALL_HEIGHT * 0.5, half), Vector3(SIZE, WALL_HEIGHT, 1), wall)
	_box(parent, Vector3(-half, WALL_HEIGHT * 0.5, 0), Vector3(1, WALL_HEIGHT, SIZE), wall)
	_box(parent, Vector3(half, WALL_HEIGHT * 0.5, 0), Vector3(1, WALL_HEIGHT, SIZE), wall)

	# Couverts bas (1 m) et hauts (2,2 m)
	var cover := Palette.toon(Palette.COVER)
	for p in [Vector3(-6, 0, 8), Vector3(6, 0, 8), Vector3(-10, 0, -4), Vector3(10, 0, -4), Vector3(0, 0, -12)]:
		_box(parent, p + Vector3(0, 0.5, 0), Vector3(3, 1, 1), cover)
	for p in [Vector3(-14, 0, 12), Vector3(14, 0, 12), Vector3(-4, 0, -20), Vector3(4, 0, -20)]:
		_box(parent, p + Vector3(0, 1.1, 0), Vector3(1.5, 2.2, 1.5), cover)

	# Plateforme haute (2,5 m) avec rampe, pour tester les hauteurs
	var platform := Palette.toon(Palette.PLATFORM)
	_box(parent, Vector3(-18, 1.25, -14), Vector3(10, 2.5, 8), platform)
	var ramp := _box(parent, Vector3(-18, 1.1, -6.0), Vector3(4, 0.4, 8.6), platform)
	ramp.rotation.x = deg_to_rad(17.4) # extrémité -Z en haut, contre la plateforme
	_box(parent, Vector3(18, 1.5, -14), Vector3(6, 3, 6), platform)

	# Piliers
	for p in [Vector3(-22, 0, 20), Vector3(22, 0, 20), Vector3(22, 0, 2), Vector3(-22, 0, 2)]:
		_box(parent, p + Vector3(0, 2, 0), Vector3(1.2, 4, 1.2), wall)

	# Zone centrale (futur Point de contrôle)
	var zone := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 4.0
	disc.bottom_radius = 4.0
	disc.height = 0.04
	disc.radial_segments = 48
	zone.mesh = disc
	zone.position = Vector3(0, 0.02, 0)
	zone.material_override = Palette.toon(Palette.POINT)
	parent.add_child(zone)


static func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	body.add_child(mesh)
	parent.add_child(body)
	return body
