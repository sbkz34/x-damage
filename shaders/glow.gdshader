shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Ampoules, néons, enseignes : couleur vive, cœur plus clair.
varying vec3 wn;
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = COLOR.rgb * (0.9 + 0.55 * f) + vec3(0.12 * f * f);
}
