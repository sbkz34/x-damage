shader_type sky;
uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
void sky() {
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / 6.2831853 + 0.5, acos(clamp(EYEDIR.y, -1.0, 1.0)) / 3.14159265);
	COLOR = textureLod(panorama, uv, 0.0).rgb;
}
