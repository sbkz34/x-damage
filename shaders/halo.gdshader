shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Halos autour des ampoules : panneaux face à la caméra, tous dans un seul maillage par zone.
// UV = coin (-1..1), UV2.x = rayon, UV2.y = phase du scintillement.
void vertex() {
	vec3 c = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float tw = 0.9 + 0.1 * sin(TIME * (2.0 + UV2.y) + UV2.y * 40.0);
	c.xy += UV * UV2.x * tw;
	c.z += UV2.x * 0.25;
	POSITION = PROJECTION_MATRIX * vec4(c, 1.0);
}
void fragment() {
	float d = max(0.0, 1.0 - length(UV));
	ALBEDO = COLOR.rgb * (d * d * 0.42 + d * d * d * d * 0.5);
}
