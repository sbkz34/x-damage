shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Héros : rendu de dessin animé en deux tons, teintés par la lumière du décor (GI + ombres précalculées).
#include "res://shaders/light.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float vertex_color = 0.0;
uniform float rim_amount = 0.25;
uniform float metal = 0.0;
uniform float flash = 0.0; // éclair blanc quand le héros est touché
uniform vec3 flash_color : source_color = vec3(1.0);
varying vec3 wp;
varying vec3 wn;
varying vec3 amb;
varying float shade_v;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	amb = indirect(wp, wn * 0.8);
	shade_v = sun_visible(wp + sun_dir * 0.25, wn, true);
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 col = texture(albedo_tex, UV).rgb * albedo.rgb * mix(vec3(1.0), COLOR.rgb, vertex_color);
	float ndl = dot(n, sun_dir);
	float lit = smoothstep(0.02, 0.10, ndl) * 0.8 + smoothstep(0.45, 0.55, ndl) * 0.2;
	lit *= smoothstep(0.35, 0.65, shade_v);
	vec3 fill = max(amb, sky_amb * 0.5) * 1.12 + vec3(0.05); // jamais trop sombre : on doit lire les silhouettes
	vec3 c = col * (fill + sun_color * 0.92 * lit + flash_light(wp, n));
	float fr = 1.0 - clamp(dot(n, v), 0.0, 1.0);
	float rim = smoothstep(0.58, 0.72, fr) * (0.35 + 0.65 * clamp(n.y * 0.6 + 0.5, 0.0, 1.0));
	c += (sky_amb * 0.55 + sun_color * 0.35 * shade_v * clamp(ndl + 0.6, 0.0, 1.0)) * rim * rim_amount * (0.35 + col);
	float sp = pow(max(0.0, dot(n, normalize(v + sun_dir))), 48.0);
	c += sun_color * (smoothstep(0.35, 0.5, sp) * (0.10 + metal * 0.5)) * max(shade_v, 0.3) * (0.3 + col);
	c = finish(c, distance(CAMERA_POSITION_WORLD, wp) * 0.6);
	ALBEDO = mix(c, flash_color, flash);
}
