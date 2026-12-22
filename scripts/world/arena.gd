extends RefCounted
## Arène grise de test : sol quadrillé (1 m / 4 m), murs, couverts, plateforme avec rampe, piliers
## et une zone centrale qui préfigure le Point de contrôle.

const Palette := preload("res://scripts/core/palette.gd")

const SIZE := 64.0
const WALL_HEIGHT := 4.0

const Builder := preload("res://scripts/world/map_builder.gd")
const WorldLight := preload("res://scripts/world/world_light.gd")
const NEON := Color(0.25, 0.85, 1.0)


static func build(parent: Node3D) -> void:
	WorldLight.use("arena")
	var b := Builder.new(parent)
	Builder.ground(parent, Vector2(SIZE + 2, SIZE + 2))
	var half := SIZE * 0.5
	var glow := {mat = Builder.Mat.GLOW, col = false}
	b.solid_box(Vector3(0, -0.5, 0), Vector3(SIZE, 1, SIZE))
	# Murs en panneaux, avec un néon qui court à mi-hauteur
	var wall := Color(0.34, 0.37, 0.52)
	for s in [-1.0, 1.0]:
		b.solid_box(Vector3(0, WALL_HEIGHT * 0.5, s * half), Vector3(SIZE, WALL_HEIGHT, 1))
		b.solid_box(Vector3(s * half, WALL_HEIGHT * 0.5, 0), Vector3(1, WALL_HEIGHT, SIZE))
		for k in 16:
			var x := -half + 2.0 + k * 4.0
			var c := wall if k % 2 == 0 else wall.darkened(0.18)
			b.box(Vector3(x, WALL_HEIGHT * 0.5, s * half), Vector3(3.9, WALL_HEIGHT, 1), c, {col = false})
			b.box(Vector3(s * half, WALL_HEIGHT * 0.5, x), Vector3(1, WALL_HEIGHT, 3.9), c, {col = false})
		b.box(Vector3(0, 2.6, s * (half - 0.53)), Vector3(SIZE - 1.2, 0.1, 0.08), NEON, glow)
		b.box(Vector3(s * (half - 0.53), 2.6, 0), Vector3(0.08, 0.1, SIZE - 1.2), Color(1.0, 0.3, 0.75), glow)

	# Couverts bas (1 m) et hauts (2,2 m)
	for p in [Vector3(-6, 0, 8), Vector3(6, 0, 8), Vector3(-10, 0, -4), Vector3(10, 0, -4), Vector3(0, 0, -12)]:
		b.box(p + Vector3(0, 0.5, 0), Vector3(3, 1, 1), Palette.COVER)
		b.box(p + Vector3(0, 0.95, 0), Vector3(3.08, 0.14, 1.08), Color(0.2, 0.2, 0.3), {col = false})
	for p in [Vector3(-14, 0, 12), Vector3(14, 0, 12), Vector3(-4, 0, -20), Vector3(4, 0, -20)]:
		b.box(p + Vector3(0, 1.1, 0), Vector3(1.5, 2.2, 1.5), Palette.COVER)
		b.box(p + Vector3(0, 2.0, 0), Vector3(1.56, 0.12, 1.56), Color(1.0, 0.75, 0.3), glow)

	# Plateforme haute (2,5 m) avec rampe, pour tester les hauteurs
	b.box(Vector3(-18, 1.25, -14), Vector3(10, 2.5, 8), Palette.PLATFORM)
	b.box(Vector3(-18, 1.1, -6.0), Vector3(4, 0.4, 8.6), Palette.PLATFORM.lightened(0.15), {rot = Vector3(17.4, 0, 0)})
	b.box(Vector3(-18, 2.3, -9.96), Vector3(9.8, 0.1, 0.06), NEON, glow)
	b.box(Vector3(18, 1.5, -14), Vector3(6, 3, 6), Palette.PLATFORM)
	b.box(Vector3(18, 2.8, -10.96), Vector3(5.8, 0.1, 0.06), NEON, glow)

	# Piliers
	for p in [Vector3(-22, 0, 20), Vector3(22, 0, 20), Vector3(22, 0, 2), Vector3(-22, 0, 2)]:
		b.box(p + Vector3(0, 2, 0), Vector3(1.2, 4, 1.2), wall.lightened(0.1))
		b.box(p + Vector3(0, 3.2, 0), Vector3(1.26, 0.12, 1.26), NEON, glow)

	# Zone centrale
	b.cyl(Vector3(0, 0.02, 0), 4.0, 4.0, 0.04, Color(0.2, 0.6, 0.5), {seg = 36, col = false})
	b.finish()
