extends RefCounted
## Qualité graphique : 0 Performance, 1 Équilibrée, 2 Ultra.
## Les ombres et la lumière précalculées sont présentes partout ; la qualité règle ce qui coûte :
## anticrénelage, halo lumineux (glow), ombres des héros, nombre de particules.

static func level() -> int:
	return clampi(Settings.graphics, 0, 2)


static func setup_environment(env: Environment) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = level() == 2
	env.glow_intensity = 0.55
	env.glow_strength = 0.95
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.92
	env.glow_hdr_scale = 1.6
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN


static func msaa() -> int:
	return [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level()]
