extends MeshInstance3D
## Anneau lumineux au sol qui délimite le point : gris tant qu'il est verrouillé, blanc s'il est neutre,
## bleu s'il est à ton équipe, rouge s'il est à l'ennemi ; il clignote quand le point est contesté.

const Teams := preload("res://scripts/core/teams.gd")

var mode: Node
var viewer_team := 0
var radius := 4.0

var _mat: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.16
	torus.outer_radius = radius + 0.06
	torus.rings = 72
	torus.ring_segments = 6
	mesh = torus
	scale = Vector3(1, 0.35, 1)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_t += delta
	var c := Color(0.95, 0.95, 0.95)
	if mode.phase <= mode.Phase.LOCKED:
		c = Color(0.45, 0.45, 0.5)
	elif mode.owner_team >= 0:
		c = Teams.color_for(mode.owner_team, viewer_team)
	if mode.contested:
		c = c.lerp(Color(1.0, 0.85, 0.2), 0.5 + 0.5 * sin(_t * 12.0))
	_mat.albedo_color = c
