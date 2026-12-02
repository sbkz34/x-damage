extends RefCounted
## Accessoires de Doc Fizz (chimiste fou de soda) : cheveux et barbe blancs, lunettes de labo,
## réservoir de soda dans le dos, pistolet à soda.

const Palette := preload("res://scripts/core/palette.gd")

const GREEN := Color(0.35, 0.95, 0.55)
const PURPLE := Color(0.45, 0.28, 0.7)
const DARK := Color(0.15, 0.13, 0.2)
const STEEL := Color(0.62, 0.66, 0.72)


static func build(model: Node3D) -> void:
	model.add_rigged_mesh(load("res://assets/characters/doc_fizz/hair_beard.gltf"))
	model.add_rigged_mesh(load("res://assets/characters/doc_fizz/hair_simpleparted.gltf"))
	# Lunettes de labo relevées sur le front
	var head: Vector3 = model.bone_position("Head")
	var goggles := Node3D.new()
	for x in [-0.045, 0.045]:
		var lens := _cyl(0.04, 0.035, Vector3(x, 0, 0), GREEN, true)
		lens.rotation.x = PI / 2
		goggles.add_child(lens)
	goggles.add_child(_box(Vector3(0.2, 0.025, 0.02), Vector3(0, 0, 0.01), DARK)) # sangle
	model.attach_to_bone("Head", goggles, Transform3D(Basis(), head + Vector3(0, 0.16, -0.1)))
	# Réservoir de soda dans le dos
	var spine: Vector3 = model.bone_position("spine_03")
	var tank := Node3D.new()
	tank.add_child(_cyl(0.11, 0.42, Vector3.ZERO, GREEN, true))
	tank.add_child(_cyl(0.12, 0.05, Vector3(0, 0.22, 0), STEEL))
	tank.add_child(_cyl(0.12, 0.05, Vector3(0, -0.22, 0), STEEL))
	model.attach_to_bone("spine_03", tank, Transform3D(Basis(), spine + Vector3(0, 0.0, 0.2)))
	# Pistolet à soda
	var gun := Node3D.new()
	gun.add_child(_box(Vector3(0.08, 0.12, 0.26), Vector3(0, 0.02, -0.06), PURPLE))
	gun.add_child(_cyl(0.04, 0.16, Vector3(0, 0.14, -0.04), GREEN, true)) # bouteille
	var nozzle := _cyl(0.018, 0.1, Vector3(0, 0.04, -0.23), STEEL)
	nozzle.rotation.x = PI / 2
	gun.add_child(nozzle)
	var tip := Node3D.new()
	tip.position = Vector3(0, 0.04, -0.29)
	gun.add_child(tip)
	var hand: Vector3 = model.bone_position("hand_r", "Pistol_Aim_Neutral")
	model.attach_to_bone("hand_r", gun, Transform3D(Basis(), hand + Vector3(-0.01, 0.05, -0.05)), "Pistol_Aim_Neutral")
	model.gun_tip = tip


static func _box(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = Palette.toon(color)
	return mi


static func _cyl(radius: float, height: float, pos: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 10
	mi.mesh = c
	mi.position = pos
	mi.material_override = Palette.toon(color, glow)
	return mi
