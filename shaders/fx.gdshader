shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Toutes les particules du jeu en un seul appel de dessin. Chaque particule est une instance dont le
// mouvement est calculé ici, à partir de sa naissance : rien à mettre à jour côté processeur.
// Transform : colonne 0 = vitesse, 1 = (taille début, taille fin, gravité), 2 = (freinage, rotation, étirement).
// Custom : (naissance, durée, type, hasard). Types : voir Fx.Kind.
uniform float now = 0.0;
varying flat float kind;
varying flat float seed;
varying float age;
varying vec4 tint;
void vertex() {
	vec3 vel = MODEL_MATRIX[0].xyz;
	vec3 a = MODEL_MATRIX[1].xyz;
	vec3 b = MODEL_MATRIX[2].xyz;
	vec3 p = MODEL_MATRIX[3].xyz;
	float t = now - INSTANCE_CUSTOM.x;
	age = t / max(INSTANCE_CUSTOM.y, 0.001);
	kind = INSTANCE_CUSTOM.z;
	seed = INSTANCE_CUSTOM.w;
	tint = COLOR;
	if (age < 0.0 || age >= 1.0) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		vec2 q = UV * 2.0 - 1.0;
		float grow = kind > 6.5 || kind > 3.5 && kind < 4.5 ? 1.0 - pow(1.0 - age, 3.0) : age;
		float size = mix(a.x, a.y, grow);
		if (kind > 6.5) { // posé sur une surface : la « vitesse » est la normale
			vec3 n = normalize(vel);
			vec3 u = normalize(cross(abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), n));
			vec3 w = cross(n, u);
			float r = seed * 6.28;
			vec2 k = vec2(q.x * cos(r) - q.y * sin(r), q.x * sin(r) + q.y * cos(r));
			vec4 clip = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p + n * 0.03 + (u * k.x + w * k.y) * size, 1.0));
			clip.z += 0.0005 * clip.w;
			POSITION = clip;
		} else {
			float drag = b.x;
			float s = drag > 0.01 ? (1.0 - exp(-drag * t)) / drag : t;
			vec3 at = p + vel * s + vec3(0.0, -0.5 * a.z * t * t, 0.0);
			vec3 v_now = vel * exp(-drag * t) + vec3(0.0, -a.z * t, 0.0);
			vec3 c = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
			if (b.z > 0.0) { // étincelle étirée le long de sa vitesse
				vec3 vv = mat3(VIEW_MATRIX) * v_now;
				vec2 d = length(vv.xy) > 0.001 ? normalize(vv.xy) : vec2(0.0, 1.0);
				float l = size + length(vv.xy) * b.z;
				c.xy += d * q.y * l + vec2(d.y, -d.x) * q.x * size;
			} else {
				float r = seed * 6.28 + b.y * t;
				vec2 k = vec2(q.x * cos(r) - q.y * sin(r), q.x * sin(r) + q.y * cos(r));
				if (kind > 4.5 && kind < 5.5) k.x *= cos(t * (6.0 + seed * 9.0)); // confetti qui tournoie
				c.xy += k * size;
			}
			POSITION = PROJECTION_MATRIX * vec4(c, 1.0);
		}
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	float a = 0.0; // opacité
	float glow = 0.0; // part ajoutée (lumière)
	vec3 c = tint.rgb;
	float out_f = 1.0 - age;
	if (kind < 0.5) { // lueur douce
		glow = pow(max(0.0, 1.0 - d), 2.0) * out_f;
	} else if (kind < 1.5) { // étincelle
		float w = max(0.0, 1.0 - abs(q.x)) * max(0.0, 1.0 - q.y * q.y);
		glow = w * w * (1.0 - age * age) * 1.6;
		c = mix(c, vec3(1.0), w * w * 0.7);
	} else if (kind < 2.5) { // bouffée dessinée : bord net, ombre en bas, se troue en vieillissant
		float n = sin(q.x * 5.0 + seed * 40.0) * sin(q.y * 6.0 + seed * 70.0) * 0.12 + sin((q.x + q.y) * 9.0 + seed * 20.0) * 0.05;
		float r = d + n;
		a = 1.0 - smoothstep(0.78, 0.86, r);
		float hole = length(q - vec2(-0.25, -0.3)) + n;
		a *= smoothstep(age * 1.5 - 0.55, age * 1.5 - 0.45, hole);
		c *= mix(0.72, 1.12, smoothstep(0.35, -0.35, q.y + n * 2.0));
		a *= tint.a;
	} else if (kind < 3.5) { // éclat en étoile
		float ang = atan(q.y, q.x);
		float star = 0.35 + 0.65 * pow(abs(cos(ang * 2.5 + seed * 3.0)), 5.0);
		float k = max(0.0, 1.0 - d / star);
		glow = smoothstep(0.0, 0.25, k) * out_f * 1.6;
		c = mix(c, vec3(1.0), smoothstep(0.2, 0.7, k));
	} else if (kind < 4.5) { // anneau face caméra
		float w = 0.13 * out_f + 0.015;
		glow = (1.0 - smoothstep(w * 0.6, w, abs(d - 0.86 + w * 0.5))) * out_f * 1.3;
	} else if (kind < 5.5) { // confetti
		a = step(max(abs(q.x), abs(q.y)), 0.8) * smoothstep(1.0, 0.8, age);
	} else if (kind < 6.5) { // goutte, bulle
		a = (1.0 - smoothstep(0.85, 0.95, d)) * tint.a;
		c = mix(c, vec3(1.0), (1.0 - smoothstep(0.12, 0.3, length(q - vec2(-0.3, -0.35)))) * 0.9);
		c *= 0.85 + 0.35 * smoothstep(0.4, 0.9, d);
	} else if (kind < 7.5) { // onde de choc au sol
		float w = 0.3 * out_f + 0.02;
		glow = (1.0 - smoothstep(w * 0.3, w, abs(d - 0.95 + w))) * step(d, 1.0) * out_f * 1.2;
	} else { // trace noircie sur une surface
		float n = sin(atan(q.y, q.x) * 9.0 + seed * 30.0) * 0.08;
		a = (1.0 - smoothstep(0.25, 0.95, d + n)) * tint.a * smoothstep(1.0, 0.7, age);
		glow = 0.0;
	}
	ALBEDO = c * (a + glow);
	ALPHA = a;
	PREMUL_ALPHA_FACTOR = 1.0;
}
