extends RefCounted
## Accessoires de Zip (coursière en rollers) : pistolet à clous, casque, rollers.
## Les positions sont exprimées dans le repère du héros (avant = -Z, droite = +X, haut = +Y).

const Palette := preload("res://scripts/core/palette.gd")

const YELLOW := Color(1.0, 0.8, 0.0)
const PINK := Color(1.0, 0.24, 0.43)
const DARK := Color(0.11, 0.1, 0.17)
const STEEL := Color(0.62, 0.66, 0.72)


static func build(model: Node3D) -> void:
	_build_gun(model)
	_build_helmet(model)
	for side in ["l", "r"]:
		_build_roller(model, side)


static func _build_gun(model: Node3D) -> void:
	var gun := Node3D.new()
	gun.add_child(_box(Vector3(0.07, 0.11, 0.26), Vector3(0, 0.02, -0.06), DARK))
	gun.add_child(_box(Vector3(0.05, 0.12, 0.06), Vector3(0, -0.06, 0.02), YELLOW)) # chargeur
	gun.add_child(_box(Vector3(0.09, 0.03, 0.18), Vector3(0, 0.085, -0.04), PINK)) # bande
	var barrel := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.02
	cyl.bottom_radius = 0.02
	cyl.height = 0.12
	cyl.radial_segments = 8
	barrel.mesh = cyl
	barrel.material_override = Palette.toon(STEEL)
	barrel.rotation.x = PI / 2
	barrel.position = Vector3(0, 0.035, -0.24)
	gun.add_child(barrel)
	var tip := Node3D.new()
	tip.position = Vector3(0, 0.035, -0.31)
	gun.add_child(tip)
	var hand: Vector3 = model.bone_position("hand_r", "Pistol_Aim_Neutral")
	model.attach_to_bone("hand_r", gun, Transform3D(Basis(), hand + Vector3(-0.01, 0.05, -0.05)),
		"Pistol_Aim_Neutral")
	model.gun_tip = tip


static func _build_helmet(model: Node3D) -> void:
	var helmet := Node3D.new()
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.125
	sphere.height = 0.125 # demi-sphère : hauteur = rayon
	sphere.is_hemisphere = true
	sphere.radial_segments = 16
	sphere.rings = 5
	dome.mesh = sphere
	dome.material_override = Palette.toon(YELLOW)
	dome.scale = Vector3(1.0, 1.0, 1.12)
	helmet.add_child(dome)
	helmet.add_child(_box(Vector3(0.19, 0.018, 0.06), Vector3(0, 0.004, -0.135), PINK)) # visière
	# Base du casque au-dessus des sourcils (yeux à ~1,65 m dans la pose de repos).
	var head: Vector3 = model.bone_position("Head")
	model.attach_to_bone("Head", helmet, Transform3D(Basis(), Vector3(head.x, 1.69, head.z - 0.01)))


static func _build_roller(model: Node3D, side: String) -> void:
	var foot: Vector3 = model.bone_position("foot_" + side)
	var ball: Vector3 = model.bone_position("ball_" + side)
	var forward := Vector3(ball.x - foot.x, 0.0, ball.z - foot.z).normalized()
	var center := (foot + ball) * 0.5
	center.y = 0.0
	var roller := Node3D.new()
	roller.add_child(_box(Vector3(0.07, 0.03, 0.27), Vector3(0, 0.0, 0), DARK))
	# Coque de la chaussure : englobe le pied jusqu'à la cheville.
	roller.add_child(_box(Vector3(0.115, 0.12, 0.25), Vector3(0, 0.07, -0.01), Color(0.95, 0.95, 0.97)))
	roller.add_child(_box(Vector3(0.12, 0.03, 0.12), Vector3(0, 0.1, 0.05), PINK)) # sangle
	for i in 4:
		var wheel := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.032
		cyl.bottom_radius = 0.032
		cyl.height = 0.03
		cyl.radial_segments = 10
		wheel.mesh = cyl
		wheel.material_override = Palette.toon(PINK)
		wheel.rotation.z = PI / 2
		wheel.position = Vector3(0, -0.035, -0.1 + i * 0.067)
		roller.add_child(wheel)
	var basis := Basis.looking_at(forward, Vector3.UP)
	model.attach_to_bone("foot_" + side, roller, Transform3D(basis, center + Vector3(0, 0.0, 0)))


static func _box(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = Palette.toon(color)
	return mi
