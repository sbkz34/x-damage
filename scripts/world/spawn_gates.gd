extends Node3D
## Rideaux lumineux aux sorties de chaque base (couleur de l'équipe vue par le joueur) :
## - le rideau d'une base bloque toujours l'équipe adverse (calques de collision propres à chaque équipe) ;
## - pendant le compte à rebours avant une manche, les portes sont fermées pour tout le monde
##   (rideau plus opaque).
## Les tirs les traversent (les armes ne visent que le décor, les personnages et les murs).

const Teams := preload("res://scripts/core/teams.gd")
const Hero := preload("res://scripts/player/hero.gd")

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.3, 0.6, 1.0, 1.0);
uniform float closed = 0.0;
void fragment() {
	float lines = smoothstep(0.7, 1.0, sin(UV.x * 60.0 - TIME * 3.0) * 0.5 + 0.5);
	float edge = smoothstep(0.08, 0.0, min(UV.x, 1.0 - UV.x)) + smoothstep(0.05, 0.0, UV.y);
	float base = mix(0.12, 0.45, closed) * (0.45 + 0.55 * UV.y);
	ALBEDO = mix(tint.rgb, vec3(1.0), lines * 0.4);
	ALPHA = clamp(base + lines * mix(0.12, 0.25, closed) + edge * 0.5, 0.0, 0.9);
}
"""

var mode: Node
var viewer_team := 0
var front_z := 36.0 ## base bleue en +z, base rouge en -z
var openings: Array = [] ## [x début, x fin, hauteur]

var _doors := [[], []] ## formes de collision des portes, par équipe
var _materials: Array[ShaderMaterial] = []
var _closed := [-1.0, -1.0]


func _ready() -> void:
	var doors := StaticBody3D.new()
	doors.collision_layer = Hero.LAYER_DOORS
	doors.collision_mask = 0
	add_child(doors)
	var sh := Shader.new()
	sh.code = SHADER
	for team in 2:
		var side := 1.0 if team == 0 else -1.0
		var curtain := StaticBody3D.new()
		curtain.collision_layer = Hero.LAYER_SPAWN_BLUE if team == 0 else Hero.LAYER_SPAWN_RED
		curtain.collision_mask = 0
		add_child(curtain)
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("tint", Teams.color_for(team, viewer_team))
		_materials.append(mat)
		for o in openings:
			var width: float = o[1] - o[0]
			var height: float = o[2]
			var center := Vector3((o[0] + o[1]) * 0.5, height * 0.5, front_z * side)
			var mi := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(width, height)
			mi.mesh = quad
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = center
			add_child(mi)
			var box := BoxShape3D.new()
			box.size = Vector3(width, height + 4.0, 0.6)
			for body in [curtain, doors]:
				var cs := CollisionShape3D.new()
				cs.shape = box
				cs.position = center + Vector3(0, 2.0, 0)
				body.add_child(cs)
				if body == doors:
					_doors[team].append(cs)


func _physics_process(_delta: float) -> void:
	for team in 2:
		var closed := 1.0 if mode.doors_closed_for(team) else 0.0
		if closed == _closed[team]:
			continue
		_closed[team] = closed
		for cs in _doors[team]:
			cs.set_deferred("disabled", closed < 0.5)
		_materials[team].set_shader_parameter("closed", closed)
