extends RefCounted
## Accessoires de Brikk (robot de démolition) : tête de robot, épaulières, canon à briques,
## cheminée dans le dos. Positions dans le repère du héros (avant = -Z, droite = +X, haut = +Y).

const Palette := preload("res://scripts/core/palette.gd")

const ORANGE := Color(0.95, 0.55, 0.15)
const STEEL := Color(0.5, 0.54, 0.6)
const DARK := Color(0.18, 0.19, 0.23)
const BRICK := Color(0.82, 0.38, 0.22)
const GLOW := Color(1.0, 0.85, 0.3)


static func build(model: Node3D) -> void:
	# Tête de robot
	var head: Vector3 = model.bone_position("Head")
	var helm := Node3D.new()
	helm.add_child(_box(Vector3(0.34, 0.3, 0.32), Vector3.ZERO, STEEL))
	helm.add_child(_box(Vector3(0.26, 0.05, 0.03), Vector3(0, 0.02, -0.165), GLOW, true)) # visière lumineuse
	helm.add_child(_box(Vector3(0.36, 0.06, 0.34), Vector3(0, -0.13, 0), DARK)) # mâchoire
	helm.add_child(_cyl(0.015, 0.16, Vector3(0.1, 0.22, 0.05), DARK)) # antenne
	model.attach_to_bone("Head", helm, Transform3D(Basis(), head + Vector3(0, 0.12, 0.0)))
	# Épaulières
	for side in ["l", "r"]:
		var arm: Vector3 = model.bone_position("upperarm_" + side)
		var pad := _box(Vector3(0.22, 0.1, 0.26), Vector3.ZERO, ORANGE)
		pad.add_child(_box(Vector3(0.23, 0.03, 0.27), Vector3(0, 0.045, 0), DARK))
		# Fixées à la clavicule (bouge peu) et posées au-dessus de l'épaule
		model.attach_to_bone("clavicle_" + side, pad, Transform3D(Basis(), arm + Vector3(0, 0.09, 0)))
	# Canon à briques
	var gun := Node3D.new()
	gun.add_child(_box(Vector3(0.18, 0.18, 0.5), Vector3(0, 0.04, -0.1), DARK))
	gun.add_child(_box(Vector3(0.22, 0.12, 0.16), Vector3(0, 0.16, 0.0), BRICK)) # réserve de briques
	gun.add_child(_box(Vector3(0.24, 0.24, 0.08), Vector3(0, 0.04, -0.36), ORANGE)) # bouche
	var tip := Node3D.new()
	tip.position = Vector3(0, 0.04, -0.42)
	gun.add_child(tip)
	var hand: Vector3 = model.bone_position("hand_r", "Pistol_Aim_Neutral")
	model.attach_to_bone("hand_r", gun, Transform3D(Basis(), hand + Vector3(0, 0.05, -0.08)), "Pistol_Aim_Neutral")
	model.gun_tip = tip
	# Cheminée dans le dos
	var spine: Vector3 = model.bone_position("spine_03")
	var pack := Node3D.new()
	pack.add_child(_box(Vector3(0.36, 0.34, 0.16), Vector3.ZERO, STEEL))
	pack.add_child(_cyl(0.05, 0.3, Vector3(0.1, 0.28, 0.02), DARK))
	model.attach_to_bone("spine_03", pack, Transform3D(Basis(), spine + Vector3(0, 0.02, 0.2)))


static func _box(size: Vector3, pos: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = Palette.toon(color, glow)
	return mi


static func _cyl(radius: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 8
	mi.mesh = c
	mi.position = pos
	mi.material_override = Palette.toon(color)
	return mi
