shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Sol des cartes : style 0 = pavés de la fête foraine, 1 = quais en béton, 2 = salle d'entraînement.
#include "res://shaders/light.gdshaderinc"
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D ao_map : filter_linear, repeat_disable, hint_default_white;
uniform int style = 0;
uniform vec2 half_size = vec2(34.0, 50.0);
uniform bool soft_shadows = true;
varying vec3 wp;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
// Dalles : x = joint (0..1), y = nuance de la dalle, z = biseau (lumière sur le bord)
vec3 tiles(vec2 p, float w) {
	vec2 c = floor(p);
	vec2 f = fract(p);
	vec2 e = min(f, 1.0 - f);
	float d = min(e.x, e.y);
	float aa = max(fwidth(p.x), fwidth(p.y));
	float j = 1.0 - smoothstep(w, w + aa + 0.012, d);
	float bev = smoothstep(w + 0.05 + aa, w, d) * (f.x < 0.5 && e.x < e.y || f.y < 0.5 && e.y < e.x ? 1.0 : -1.0);
	return vec3(j, hash(c), bev * (1.0 - j) * clamp(1.0 - aa * 8.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = wp.xz;
	vec3 t = texture(detail, p * 0.11).rgb;
	vec3 t2 = texture(detail, p.yx * 0.43).rgb;
	vec3 col;
	float gloss = 0.0;
	if (style == 0) {
		// Pavés posés en quinconce, usés, avec une allée centrale plus claire
		vec2 q = p * 0.8;
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec3 k = tiles(q, 0.03);
		vec3 stone = mix(vec3(0.44, 0.32, 0.25), vec3(0.58, 0.44, 0.33), k.y);
		stone = mix(stone, vec3(0.62, 0.42, 0.30), step(0.82, k.y) * 0.6);
		col = mix(stone, vec3(0.2, 0.15, 0.15), k.x * 0.8) * (1.0 + 0.22 * k.z);
		float d = length(p);
		if (d < 11.0) {
			float ring = floor(d);
			float a = atan(p.y, p.x) / 6.2831853 * (12.0 + ring * 6.0) + ring * 0.5;
			vec3 r = tiles(vec2(a, d), 0.035);
			vec3 b = mix(vec3(0.50, 0.17, 0.13), vec3(0.34, 0.11, 0.11), r.y);
			b = mix(b, vec3(0.75, 0.6, 0.42), step(0.5, fract(ring * 0.25)) * 0.35);
			col = mix(b, vec3(0.2, 0.13, 0.12), r.x * 0.8) * (1.0 + 0.2 * r.z);
			col = mix(col, vec3(0.8, 0.68, 0.48), smoothstep(10.55, 10.6, d));
		}
		col *= 0.62 + 0.42 * t.r + 0.34 * t2.b;
		if (abs(p.x) > half_size.x || abs(p.y) > half_size.y)
			col = mix(vec3(0.10, 0.2, 0.06), vec3(0.2, 0.32, 0.09), t.r) * (0.8 + 0.4 * t2.r);
		// Flaques de la veille : elles reflètent le ciel
		float puddle = smoothstep(0.66, 0.72, texture(detail, p * 0.031 + 0.37).b);
		puddle *= step(abs(p.x), half_size.x) * step(abs(p.y), half_size.y) * smoothstep(10.8, 12.0, d);
		col *= 1.0 - 0.45 * puddle;
		gloss = puddle;
	} else if (style == 1) {
		vec3 k = tiles(p / 3.0, 0.012);
		col = mix(vec3(0.46, 0.45, 0.43), vec3(0.56, 0.55, 0.51), k.y);
		col = mix(col, vec3(0.2), k.x * 0.7) * (1.0 + 0.12 * k.z);
		float worn = smoothstep(0.25, 0.6, t2.b + t.r * 0.3);
		col = mix(col, vec3(0.9, 0.55, 0.04), (1.0 - step(0.18, abs(abs(p.x) - half_size.x + 1.2))) * worn);
		float band = step(abs(abs(p.y) - 36.4), 0.8) * step(abs(p.x), 11.5);
		col = mix(col, mix(vec3(0.9, 0.55, 0.04), vec3(0.03), step(0.5, fract((p.x + p.y) * 0.5))), band * worn);
		col *= 0.55 + 0.5 * t.r + 0.4 * t2.b;
		float wet = smoothstep(0.64, 0.74, texture(detail, p * 0.027 + 0.11).b);
		col *= 1.0 - 0.4 * wet;
		gloss = wet * 0.8;
	} else {
		vec3 k = tiles(p * 0.5, 0.012);
		vec3 k8 = tiles(p * 0.125, 0.004);
		col = mix(vec3(0.13, 0.15, 0.24), vec3(0.17, 0.19, 0.3), k.y);
		col = mix(col, vec3(0.05, 0.06, 0.1), k.x);
		col = mix(col, vec3(0.95, 0.62, 0.05), k8.x * 0.8) * (1.0 + 0.2 * k.z);
		col *= 0.8 + 0.4 * t.r;
		gloss = 0.35;
	}
	vec3 n = vec3(0.0, 1.0, 0.0);
	float ao = 1.0;
	if (baked > 0.5) ao = texture(ao_map, (p - gi_origin.xz) / gi_size.xz).r;
	ao = clamp(ao * 1.08, 0.0, 1.0);
	float sh = sun_visible(wp, n, soft_shadows);
	vec3 amb = indirect(wp, n) * (0.25 + 0.75 * ao * ao);
	vec3 c = col * (amb + sun_color * smoothstep(0.0, 0.55, sun_dir.y) * sh * (0.6 + 0.4 * ao) + flash_light(wp, n));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float f = pow(1.0 - clamp(v.y, 0.0, 1.0), 3.0);
	c += gloss * ao * ((haze * 0.75 + amb * 0.4) * (0.10 + 0.7 * f));
	c += gloss * sh * sun_color * pow(max(0.0, dot(reflect(-v, n), sun_dir)), 60.0) * 0.8;
	ALBEDO = finish(c, distance(CAMERA_POSITION_WORLD, wp));
}
