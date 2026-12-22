extends RefCounted
## Lumière des cartes : charge les données précalculées par tools/bake (lumière indirecte, ombres du
## soleil, contact au sol, ciel) et les donne aux matériaux du décor et des héros.
## Rien n'est calculé en jeu : le rendu coûte quelques lectures de texture par pixel.

const Quality := preload("res://scripts/core/quality.gd")

## sun : direction vers le soleil ; les autres valeurs sont en couleurs linéaires.
const MAPS := {
	"fete": {
		sun = Vector3(0.80, 0.50, 0.33), sun_color = Vector3(2.35, 1.42, 0.80), sky_amb = Vector3(0.50, 0.40, 0.62),
		haze = Vector3(0.80, 0.34, 0.22), haze_far = 210.0, exposure = 0.88, style = 0, half = Vector2(34, 50),
	},
	"port": {
		sun = Vector3(-0.62, 0.66, 0.42), sun_color = Vector3(1.75, 1.62, 1.36), sky_amb = Vector3(0.46, 0.60, 0.85),
		haze = Vector3(0.52, 0.76, 0.95), haze_far = 230.0, exposure = 0.80, style = 1, half = Vector2(30, 48),
	},
	"arena": {
		sun = Vector3(0.45, 0.72, 0.53), sun_color = Vector3(1.5, 1.45, 1.6), sky_amb = Vector3(0.40, 0.44, 0.85),
		haze = Vector3(0.12, 0.13, 0.4), haze_far = 200.0, exposure = 0.95, style = 2, half = Vector2(32, 32),
	},
}
const GI_ORIGIN := Vector3(-36.0, -0.5, -52.0)
const GI_SIZE := Vector3(72.0, 12.0, 104.0)
const SUN_RANGE := 64.0

static var current := ""
static var _params := {}
static var _world: Array = [] ## matériaux du décor (partagés entre les cartes)
static var _shaders := {}


static func shader(file: String) -> Shader:
	if not _shaders.has(file):
		_shaders[file] = load("res://shaders/%s.gdshader" % file)
	return _shaders[file]


static func _sun(map_id: String) -> Vector3:
	return (MAPS[map_id].sun as Vector3).normalized()


## Choisit la carte : à appeler avant de construire le décor.
static func use(map_id: String) -> void:
	current = map_id
	var m: Dictionary = MAPS[map_id]
	var dir := _sun(map_id)
	_params = {
		"sun_dir": dir, "sun_right": Vector3.UP.cross(dir).normalized(), "sun_range": SUN_RANGE,
		"sun_color": m.sun_color, "sky_amb": m.sky_amb, "haze": m.haze, "haze_far": m.haze_far, "exposure": m.exposure,
		"gi_origin": GI_ORIGIN, "gi_size": GI_SIZE, "baked": 0.0,
	}
	var path := "res://assets/bake/%s_%s.res"
	if ResourceLoader.exists(path % [map_id, "gi_a"]):
		_params["gi_a"] = _volume(path % [map_id, "gi_a"])
		_params["gi_b"] = _volume(path % [map_id, "gi_b"])
		_params["sun_map"] = load(path % [map_id, "sun"])
		_params["ao_map"] = load(path % [map_id, "ao"])
		_params["baked"] = 1.0
	for mat in _world:
		_set_all(mat)


static func _volume(path: String) -> ImageTexture3D:
	var strip: Image = load(path)
	var w := strip.get_width()
	var depth := 208
	var h := strip.get_height() / depth
	var data := strip.get_data()
	var n := w * h * 4
	var slices: Array[Image] = []
	for z in depth:
		slices.append(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data.slice(z * n, (z + 1) * n)))
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGBA8, w, h, depth, false, slices)
	return t


static func _set_all(mat: ShaderMaterial) -> void:
	for k in _params:
		mat.set_shader_parameter(k, _params[k])


## Matériau du décor (shader « world », « ground »…), tenu à jour quand la carte ou la qualité change.
static func world_material(file: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader(file)
	mat.set_shader_parameter("detail", load("res://assets/bake/detail.png"))
	mat.set_shader_parameter("soft_shadows", Quality.level() > 0)
	_world.append(mat)
	_set_all(mat)
	return mat


static func ground_material() -> ShaderMaterial:
	var mat := world_material("ground")
	mat.set_shader_parameter("style", MAPS[current].style)
	mat.set_shader_parameter("half_size", MAPS[current].half)
	return mat


static func refresh_quality() -> void:
	for mat in _world:
		mat.set_shader_parameter("soft_shadows", Quality.level() > 0)


## Éclairage d'un matériau de héros : celui de la carte, ou un éclairage de studio (menus).
static func apply_hero(mat: ShaderMaterial, studio: bool) -> void:
	if studio or current == "":
		var dir := Vector3(0.45, 0.65, 0.75).normalized()
		mat.set_shader_parameter("sun_dir", dir)
		mat.set_shader_parameter("sun_right", Vector3.UP.cross(dir).normalized())
		mat.set_shader_parameter("sun_color", Vector3(1.55, 1.42, 1.25))
		mat.set_shader_parameter("sky_amb", Vector3(0.52, 0.50, 0.78))
		mat.set_shader_parameter("haze_far", 1.0e7)
		mat.set_shader_parameter("exposure", 0.86)
		mat.set_shader_parameter("baked", 0.0)
	else:
		_set_all(mat)


## Ciel peint et réglages d'ambiance des quelques objets qui utilisent encore les lumières de Godot.
static func setup_environment(env: Environment, sun: DirectionalLight3D) -> void:
	var m: Dictionary = MAPS[current]
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = shader("sky")
	sky_mat.set_shader_parameter("panorama", load("res://assets/bake/%s_sky.webp" % current))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY # calculé une seule fois
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var a: Vector3 = m.sky_amb
	env.ambient_light_color = Color(a.x, a.y, a.z).linear_to_srgb()
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	Quality.setup_environment(env)
	var c: Vector3 = m.sun_color
	var peak := maxf(c.x, maxf(c.y, c.z))
	sun.light_color = Color(c.x / peak, c.y / peak, c.z / peak).linear_to_srgb()
	sun.light_energy = 1.0
	sun.basis = Basis.looking_at(-_sun(current), Vector3.UP)
	sun.shadow_enabled = false


# --- éclairs (explosions, tirs puissants) -------------------------------------------------------
## Deux lueurs à la fois, ajoutées par les shaders au décor et aux héros : pas de vraie lumière.
static var _flash := [{t = 0.0, life = 1.0, color = Color.BLACK}, {t = 0.0, life = 1.0, color = Color.BLACK}]
static var _flash_i := 0


static func flash(at: Vector3, color: Color, radius: float, energy := 2.0, life := 0.25) -> void:
	_flash_i = 1 - _flash_i
	_flash[_flash_i] = {t = life, life = life, color = color.srgb_to_linear() * energy}
	RenderingServer.global_shader_parameter_set("fx_light_" + "ab"[_flash_i], Vector4(at.x, at.y, at.z, radius))


static func tick(delta: float) -> void:
	for i in 2:
		var f: Dictionary = _flash[i]
		if f.t <= -1.0:
			continue
		f.t -= delta
		var k := clampf(f.t / f.life, 0.0, 1.0)
		var c: Color = f.color * (k * k)
		RenderingServer.global_shader_parameter_set("fx_color_" + "ab"[i], Vector4(c.r, c.g, c.b, 0.0))
		if f.t <= 0.0:
			f.t = -1.0
