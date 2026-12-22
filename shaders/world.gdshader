shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Décor : couleur par sommet + détail peint (bois, peinture, métal) + éclairage précalculé.
// COLOR.a = matière : 0 peinture, 0.25 bois, 0.5 métal, 0.75 feuillage, 1 mat.
#include "res://shaders/light.gdshaderinc"
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec3 cream : source_color = vec3(1.0, 0.95, 0.86);
uniform bool soft_shadows = true;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 an = abs(n);
	vec2 uv = an.y > 0.62 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	vec3 col = COLOR.rgb;
	if (UV2.x > 0.0) col = mix(col, cream, step(0.5, fract(UV.x * UV2.x)));
	float m = COLOR.a;
	vec3 t = texture(detail, uv * 0.23).rgb;
	float gloss = 0.22;
	if (m < 0.125) { // peinture : coups de pinceau, légère usure
		col *= 0.86 + 0.28 * t.r;
	} else if (m < 0.375) { // bois : planches et veines
		float w = texture(detail, uv.yx * vec2(0.23, 0.5)).g;
		col *= 0.55 + 0.75 * w;
		gloss = 0.05;
	} else if (m < 0.625) { // métal
		col *= 0.8 + 0.4 * t.b;
		gloss = 0.6;
	} else if (m < 0.875) {
		col *= 0.65 + 0.7 * t.r;
		gloss = 0.0;
	} else {
		col *= 0.85 + 0.3 * t.b;
		gloss = 0.03;
	}
	float ndl = dot(n, sun_dir);
	float sh = ndl > 0.0 ? sun_visible(wp, n, soft_shadows) : 0.0;
	float lit = smoothstep(0.0, 0.55, ndl) * sh;
	vec3 view = normalize(CAMERA_POSITION_WORLD - wp);
	float spec = pow(max(0.0, dot(n, normalize(view + sun_dir))), 40.0) * gloss * sh;
	vec3 amb = indirect(wp, n);
	float fres = pow(1.0 - max(0.0, dot(n, view)), 4.0) * 0.22 * gloss * 2.0;
	vec3 c = col * (amb + sun_color * lit + flash_light(wp, n)) + sun_color * spec + sky_amb * fres;
	ALBEDO = finish(c, distance(CAMERA_POSITION_WORLD, wp));
}
