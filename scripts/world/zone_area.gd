extends Node3D
## Zone au sol : soigne les alliés (soin par seconde) et/ou ralentit les ennemis, pendant une durée.

const Palette := preload("res://scripts/core/palette.gd")
const Teams := preload("res://scripts/core/teams.gd")

var owner_hero: Node
var radius := 3.5
var duration := 4.0
var heal_per_second := 0.0
var slow := 0.0
var shield_per_second := 0.0 ## bouclier gagné par seconde par les alliés dans la zone
var shield_cap := 0 ## plafond de ce bouclier
var dome := false ## affichée comme une bulle (Dôme de savon)
var color := Color(0.6, 0.3, 0.9)
var follow: Node3D = null ## la zone suit ce héros tant qu'il est en vie (Fontaine géante)

var _left := 0.0
var _mat: StandardMaterial3D
var _column: MeshInstance3D


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_left = duration
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.06
	cyl.radial_segments = 32
	disc.mesh = cyl
	_mat = Palette.toon(color, true)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color.a = 0.4
	disc.material_override = _mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position.y = 0.05
	add_child(disc)
	if dome:
		# Bulle de savon : demi-sphère translucide, reflets irisés
		var bubble := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = radius
		sphere.height = radius * 2.0
		sphere.is_hemisphere = true
		sphere.radial_segments = 32
		sphere.rings = 12
		bubble.mesh = sphere
		# Bord irisé bien visible, centre presque transparent (on voit à travers)
		var bm := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color;
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	vec3 iris = 0.5 + 0.5 * cos(6.2831 * (rim * 1.5 + TIME * 0.15 + vec3(0.0, 0.33, 0.67)));
	ALBEDO = mix(tint.rgb, iris, 0.35 * rim);
	ALPHA = clamp(0.06 + 0.75 * rim, 0.0, 0.85);
}
"""
		bm.shader = sh
		bm.set_shader_parameter("tint", color)
		bubble.material_override = bm
		bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bubble)
	# Colonne légère au centre pour repérer la zone de loin
	_column = MeshInstance3D.new()
	var col := CylinderMesh.new()
	col.top_radius = radius * 0.15
	col.bottom_radius = radius * 0.3
	col.height = 2.5 if heal_per_second > 0.0 else 1.2
	col.radial_segments = 12
	_column.mesh = col
	_column.material_override = _mat
	_column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_column.position.y = col.height * 0.5
	add_child(_column)


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	if is_instance_valid(follow) and follow.alive:
		global_position = follow.global_position
	var center := global_position
	for h in get_tree().get_nodes_in_group("heroes"):
		if not h.alive:
			continue
		var p: Vector3 = h.global_position - center
		if Vector2(p.x, p.z).length() > radius or absf(p.y) > 2.5:
			continue
		var enemy := Teams.are_enemies(owner_hero, h)
		if enemy and slow > 0.0:
			h.apply_slow(slow, 0.25)
		elif not enemy and heal_per_second > 0.0:
			h.heal(heal_per_second * delta, owner_hero)
		if not enemy and shield_per_second > 0.0 and h.shield < shield_cap:
			h.shield = minf(float(shield_cap), h.shield + shield_per_second * delta)
			h.hold_shield(1.0)


func _process(_delta: float) -> void:
	var fade := clampf(_left / 0.5, 0.0, 1.0)
	_mat.albedo_color.a = (0.3 + 0.12 * sin(Time.get_ticks_msec() / 150.0)) * fade
	_column.rotation.y += 0.02
