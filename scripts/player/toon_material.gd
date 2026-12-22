extends ShaderMaterial
## Matériau des héros (shader « hero »), avec les mêmes noms de réglages que StandardMaterial3D pour que
## les tenues et les contours s'en servent sans changement.

const WorldLight := preload("res://scripts/world/world_light.gd")

var albedo_texture: Texture2D:
	set(v):
		albedo_texture = v
		set_shader_parameter("albedo_tex", v)
var albedo_color := Color.WHITE:
	set(v):
		albedo_color = v
		set_shader_parameter("albedo", v)
var rim := 0.25:
	set(v):
		rim = v
		set_shader_parameter("rim_amount", 0.35 + v)
		set_shader_parameter("metal", clampf((v - 0.55) * 2.0, 0.0, 1.0))


static func make(studio: bool, vertex_color := false) -> ShaderMaterial:
	var m: ShaderMaterial = (load("res://scripts/player/toon_material.gd") as GDScript).new()
	m.shader = WorldLight.shader("hero")
	m.set_shader_parameter("vertex_color", 1.0 if vertex_color else 0.0)
	m.rim = 0.25
	WorldLight.apply_hero(m, studio)
	return m
