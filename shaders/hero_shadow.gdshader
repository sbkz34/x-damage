shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Ombre portée du héros : son maillage aplati sur le sol le long des rayons du soleil. Le pochoir
// évite que les morceaux superposés s'additionnent. Invisible là où le décor fait déjà de l'ombre.
stencil_mode read, write, compare_not_equal, 1;
#include "res://shaders/light.gdshaderinc"
uniform float ground_y = 0.0;
uniform float strength = 0.55;
varying vec3 wp;
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(0.0, p.y - ground_y);
	p -= sun_dir * (h / max(sun_dir.y, 0.2));
	p.y = ground_y + 0.02;
	wp = p;
	vec4 clip = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
	clip.z += 0.0004 * clip.w;
	POSITION = clip;
}
void fragment() {
	float s = sun_visible(wp, vec3(0.0, 1.0, 0.0), false);
	if (s < 0.5 || strength < 0.02) discard;
	ALBEDO = sky_amb * 0.12;
	ALPHA = strength;
}
