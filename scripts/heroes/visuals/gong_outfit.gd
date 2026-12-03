extends RefCounted
## Accessoires de Gong (championne de boxe de la fête foraine) : chignons roses, gros gants à ressort,
## boucle de ceinture de championne, protège-dents… et une étoile sur le débardeur.

const Palette := preload("res://scripts/core/palette.gd")

const RED := Color(0.86, 0.12, 0.18)
const WHITE := Color(0.97, 0.97, 0.98)
const GOLD := Color(1.0, 0.78, 0.15)
const STEEL := Color(0.62, 0.66, 0.72)


static func build(model: Node3D) -> void:
	model.add_rigged_mesh(load("res://assets/characters/gong/hair_buns.gltf"))
	# Gants à ressort : grosse boule rouge, revers blanc, petit ressort au poignet
	for side in ["l", "r"]:
		var glove := Node3D.new()
		glove.add_child(_ball(0.12, Vector3(0, 0, -0.02), RED))
		glove.add_child(_ball(0.07, Vector3(0, 0.07, -0.08), RED)) # pouce
		var cuff := _cyl(0.085, 0.07, Vector3(0, 0, 0.1), WHITE)
		cuff.rotation.x = PI / 2
		glove.add_child(cuff)
		for k in 3:
			var ring := _cyl(0.055, 0.015, Vector3(0, 0, 0.15 + k * 0.025), STEEL)
			ring.rotation.x = PI / 2
			glove.add_child(ring)
		var bone: String = "hand_" + side
		var hand: Vector3 = model.bone_position(bone, "Pistol_Aim_Neutral")
		model.attach_to_bone(bone, glove, Transform3D(Basis(), hand + Vector3(0, 0, -0.04)), "Pistol_Aim_Neutral")
		if side == "r":
			var tip := Node3D.new()
			tip.position = Vector3(0, 0, -0.14)
			glove.add_child(tip)
			model.gun_tip = tip
	# Boucle de la ceinture de championne
	var pelvis: Vector3 = model.bone_position("pelvis")
	var belt := Node3D.new()
	belt.add_child(_box(Vector3(0.2, 0.13, 0.03), Vector3.ZERO, GOLD))
	belt.add_child(_ball(0.035, Vector3(0, 0, -0.02), RED))
	model.attach_to_bone("pelvis", belt, Transform3D(Basis(), pelvis + Vector3(0, 0.1, -0.14)))
	# Étoile rouge sur le débardeur
	var chest: Vector3 = model.bone_position("spine_03")
	var star := Node3D.new()
	star.add_child(_box(Vector3(0.09, 0.09, 0.01), Vector3.ZERO, RED))
	var rotated := _box(Vector3(0.09, 0.09, 0.01), Vector3.ZERO, RED)
	rotated.rotation.z = PI / 4
	star.add_child(rotated)
	model.attach_to_bone("spine_03", star, Transform3D(Basis(), chest + Vector3(0, 0.02, -0.13)))


static func _box(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = Palette.toon(color)
	return mi


static func _ball(radius: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 12
	s.rings = 6
	mi.mesh = s
	mi.position = pos
	mi.material_override = Palette.toon(color)
	return mi


static func _cyl(radius: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 10
	mi.mesh = c
	mi.position = pos
	mi.material_override = Palette.toon(color)
	return mi
