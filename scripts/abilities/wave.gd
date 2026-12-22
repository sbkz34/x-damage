extends "res://scripts/abilities/ability.gd"
## Raz-de-marée (ultime de Bosco) : une vague part devant le héros et avance en ligne droite. Chaque
## ennemi qu'elle balaie est blessé, emporté vers l'avant et ralenti. Elle se brise contre un mur.
## data : speed (vitesse de la vague), radius (distance parcourue), width (largeur), height,
## damage, knockback, slow, duration (durée du ralentissement).
## Le héros garde le contrôle de ses déplacements.

const Fx := preload("res://scripts/world/fx.gd")
const Teams := preload("res://scripts/core/teams.gd")
const Sfx := preload("res://scripts/core/sfx.gd")

const WAVE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 deep : source_color = vec3(0.05, 0.32, 0.75);
uniform vec3 crest : source_color = vec3(0.75, 0.95, 1.0);
uniform float fade = 1.0;
varying float h;
void vertex() {
	h = UV.y;
	// La crête s'enroule vers l'avant (-z)
	float curl = (1.0 - UV.y);
	VERTEX.z -= curl * curl * curl * 2.2;
	VERTEX.y += sin(UV.x * 18.0 + TIME * 6.0) * 0.08 * (1.0 - UV.y);
}
void fragment() {
	float top = 1.0 - h;
	float stripes = 0.5 + 0.5 * sin(UV.x * 40.0 + h * 12.0 - TIME * 10.0);
	vec3 col = mix(deep, crest, smoothstep(0.45, 0.95, top) + stripes * 0.15);
	// Écume blanche sur la crête, festonnée
	float foam = step(0.84 - 0.05 * sin(UV.x * 50.0 + TIME * 8.0), top);
	col = mix(col, vec3(1.0), foam * 0.85);
	ALBEDO = col;
	ALPHA = clamp(0.5 + 0.45 * top + foam * 0.3, 0.0, 1.0) * fade * smoothstep(0.0, 0.08, UV.x) * smoothstep(0.0, 0.08, 1.0 - UV.x);
}
"""

var _wave: Node3D


func _on_activate() -> void:
	_wave = WaveNode.new()
	_wave.hero = hero
	_wave.data = data
	_wave.dir = hero.forward_flat()
	_wave.pos = hero.global_position + _wave.dir * 1.0
	hero.get_parent().add_child(_wave)


func is_active() -> bool:
	return _wave != null and is_instance_valid(_wave) and _wave.left > 0.0


func overrides_movement() -> bool:
	return false


## La vague est un nœud indépendant : elle continue même si le héros meurt ou est étourdi.
class WaveNode extends MeshInstance3D:
	var hero: Node3D
	var data: AbilityData
	var dir := Vector3.ZERO
	var pos := Vector3.ZERO
	var left := 0.0
	var _hit: Array[Node] = []
	var _mat: ShaderMaterial
	var _fade := 0.0

	func _ready() -> void:
		left = data.radius
		var plane := QuadMesh.new()
		plane.size = Vector2(data.width, data.height)
		plane.subdivide_width = 16
		plane.subdivide_depth = 8
		plane.center_offset = Vector3(0, data.height * 0.5, 0)
		var shader := Shader.new()
		shader.code = WAVE_SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = shader
		_mat.set_shader_parameter("fade", 0.0)
		mesh = plane
		material_override = _mat
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), pos)

	func _physics_process(delta: float) -> void:
		if left <= 0.0:
			_fade = maxf(0.0, _fade - delta * 3.0)
			_mat.set_shader_parameter("fade", _fade)
			if _fade <= 0.0:
				queue_free()
			return
		var step: float = data.speed * delta
		# Se brise contre un mur (rayon à mi-hauteur : le sol ne compte pas)
		var from := pos + Vector3.UP * 1.2
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * (step + 0.4))
		q.collision_mask = 1
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			left = 0.0
			Sfx.play_3d(self, "ult_splash", pos, 0.0, 50.0)
			return
		pos += dir * step
		for k in 2:
			Fx.emit(Fx.Kind.DROP, pos + Vector3(-dir.z, 0, dir.x) * randf_range(-0.5, 0.5) * data.width + Vector3.UP * randf_range(0.6, 1.0) * data.height, dir * data.speed * 0.6 + Vector3.UP * randf_range(1, 4), Color(0.85, 0.97, 1.0, 0.9), 0.5, 0.11, 0.03, 12.0)
		left -= step
		_fade = minf(1.0, _fade + delta * 6.0)
		var side := Vector3(-dir.z, 0.0, dir.x)
		for node in get_tree().get_nodes_in_group("damageable"):
			if node in _hit or not node.is_targetable() or not Teams.are_enemies(hero, node):
				continue
			var rel: Vector3 = node.global_position - pos
			var along := rel.dot(dir)
			if along < -1.6 or along > 0.8 or absf(rel.dot(side)) > data.width * 0.5 or rel.y < -1.0 or rel.y > data.height:
				continue
			_hit.append(node)
			Fx.splash(node.aim_point(), 1.4, Color(0.5, 0.85, 1.0))
			hero.deal_damage(node, data.damage, node.aim_point(), false, data.display_name)
			if node.has_method("knockback"):
				node.knockback(dir * data.knockback + Vector3.UP * 5.0)
			if node.has_method("apply_slow"):
				node.apply_slow(data.slow, data.duration)
		global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), pos + Vector3.UP * 0.02)
		_mat.set_shader_parameter("fade", _fade)
		if left <= 0.0:
			Sfx.play_3d(self, "ult_splash", pos, -4.0, 50.0)
