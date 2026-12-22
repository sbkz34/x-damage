// Éclairage commun au décor et aux héros : lumière indirecte précalculée (volume 3D), ombres du soleil
// précalculées (profondeur vue du soleil) et lueur des explosions. Aucune lumière ni ombre temps réel.
uniform sampler3D gi_a : filter_linear, repeat_disable;
uniform sampler3D gi_b : filter_linear, repeat_disable;
uniform sampler2D sun_map : filter_nearest, repeat_disable;
uniform vec3 gi_origin = vec3(-36.0, -0.5, -52.0);
uniform vec3 gi_size = vec3(72.0, 12.0, 104.0);
uniform vec3 sun_dir = vec3(0.4, 0.75, 0.5);
uniform vec3 sun_right = vec3(0.78, 0.0, -0.62);
uniform float sun_range = 64.0;
uniform vec3 sun_color = vec3(1.6, 1.5, 1.35);
uniform vec3 sky_amb = vec3(0.4, 0.48, 0.7); // lumière d'ambiance hors du volume (et dans les menus)
uniform vec3 haze = vec3(0.7, 0.8, 0.95);
uniform float haze_far = 260.0;
uniform float exposure = 0.8;
uniform float baked = 0.0;
global uniform vec4 fx_light_a; // position, rayon
global uniform vec4 fx_color_a;
global uniform vec4 fx_light_b;
global uniform vec4 fx_color_b;

vec3 indirect(vec3 p, vec3 n) {
	vec3 base = sky_amb * (0.72 + 0.38 * n.y);
	if (baked < 0.5) return base;
	vec3 q = (p + n * 0.35 - gi_origin) / gi_size;
	vec3 l0 = textureLod(gi_a, q, 0.0).rgb;
	vec3 d = textureLod(gi_b, q, 0.0).rgb * 2.0 - 1.0;
	l0 = max(l0 * l0 * 2.0, sky_amb * 0.2); // jamais de noir complet : on doit voir les ennemis
	vec3 e = max(vec3(0.0), abs(q - 0.5) - 0.48) * 40.0;
	return mix(l0 * max(0.25, 1.0 + 1.6 * dot(n, d)), base, clamp(max(e.x, max(e.y, e.z)), 0.0, 1.0));
}

float sun_visible(vec3 p, vec3 n, bool smooth_edges) {
	if (baked < 0.5) return 1.0;
	p += n * 0.07;
	vec3 up = cross(sun_dir, sun_right);
	float size = float(textureSize(sun_map, 0).x);
	vec2 uv = (vec2(dot(p, sun_right), dot(p, up)) / sun_range * 0.5 + 0.5) * size - 0.5;
	float z = dot(p, sun_dir) + 0.07;
	ivec2 i = ivec2(floor(uv));
	if (!smooth_edges) return step(texelFetch(sun_map, i, 0).r, z);
	vec2 f = uv - vec2(i);
	vec4 s = step(vec4(texelFetch(sun_map, i, 0).r, texelFetch(sun_map, i + ivec2(1, 0), 0).r,
		texelFetch(sun_map, i + ivec2(0, 1), 0).r, texelFetch(sun_map, i + ivec2(1, 1), 0).r), vec4(z));
	return mix(mix(s.x, s.y, f.x), mix(s.z, s.w, f.x), f.y);
}

vec3 flash_light(vec3 p, vec3 n) {
	vec3 a = fx_light_a.xyz - p;
	vec3 b = fx_light_b.xyz - p;
	float da = max(0.0, 1.0 - dot(a, a) / max(fx_light_a.w * fx_light_a.w, 0.001));
	float db = max(0.0, 1.0 - dot(b, b) / max(fx_light_b.w * fx_light_b.w, 0.001));
	return fx_color_a.rgb * da * da * (0.4 + 0.6 * max(0.0, dot(normalize(a), n)))
		+ fx_color_b.rgb * db * db * (0.4 + 0.6 * max(0.0, dot(normalize(b), n)));
}

// Courbe douce : les couleurs vives ne « brûlent » pas ; puis voile de distance.
vec3 finish(vec3 c, float dist) {
	c *= exposure;
	c = c * (1.0 + c * 0.16) / (1.0 + c * 0.42);
	float h = 1.0 - exp(-dist / haze_far);
	return mix(c, haze, h * h * 1.2 * step(0.0, haze_far));
}
