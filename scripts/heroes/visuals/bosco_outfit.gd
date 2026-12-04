extends RefCounted
## Accessoires de Bosco (maître d'équipage) : barbe rousse, bonnet de marin, ancre dans le dos,
## tromblon à rivets (canon de cuivre évasé, crosse en bois). Repère du héros : avant = -Z.

const Palette := preload("res://scripts/core/palette.gd")

const RED := Color(0.85, 0.2, 0.2)
const DARK := Color(0.2, 0.21, 0.25)
const STEEL := Color(0.55, 0.6, 0.68)
const BRASS := Color(0.86, 0.62, 0.24)
const WOOD := Color(0.5, 0.3, 0.17)


static func build(model: Node3D) -> void:
	model.add_rigged_mesh(load("res://assets/characters/bosco/hair_beard.gltf"))
	# Bonnet de marin : calotte rouge et revers retourné
	var head: Vector3 = model.bone_position("Head")
	var cap := Node3D.new()
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.13
	sphere.height = 0.13
	sphere.is_hemisphere = true
	sphere.radial_segments = 14
	sphere.rings = 5
	dome.mesh = sphere
	dome.material_override = Palette.toon(RED)
	dome.scale = Vector3(1.0, 1.15, 1.08)
	cap.add_child(dome)
	cap.add_child(_cyl(0.138, 0.06, Vector3(0, 0.0, 0), RED.darkened(0.25)))
	model.attach_to_bone("Head", cap, Transform3D(Basis(), head + Vector3(0, 0.15, 0.01)))
	# Ancre dans le dos : verge, jas, bras en V, organeau
	var spine: Vector3 = model.bone_position("spine_03")
	var anchor := Node3D.new()
	anchor.add_child(_box(Vector3(0.07, 0.62, 0.06), Vector3(0, 0.0, 0), STEEL))
	anchor.add_child(_box(Vector3(0.34, 0.06, 0.06), Vector3(0, 0.24, 0), STEEL))
	# Bras recourbés (en V) et pattes au bout
	for side in [-1.0, 1.0]:
		var arm := _box(Vector3(0.08, 0.3, 0.07), Vector3(side * 0.11, -0.27, 0), STEEL)
		arm.rotation.z = -side * 0.95
		anchor.add_child(arm)
		var fluke := _box(Vector3(0.14, 0.14, 0.06), Vector3(side * 0.23, -0.15, 0), STEEL.darkened(0.1))
		fluke.rotation.z = -side * 0.6
		anchor.add_child(fluke)
	var ring := MeshInstance3D.new()
	var t2 := TorusMesh.new()
	t2.inner_radius = 0.04
	t2.outer_radius = 0.065
	t2.rings = 10
	t2.ring_segments = 5
	ring.mesh = t2
	ring.material_override = Palette.toon(STEEL)
	ring.rotation = Vector3(PI / 2, 0, 0)
	ring.position = Vector3(0, 0.35, 0)
	anchor.add_child(ring)
	model.attach_to_bone("spine_03", anchor, Transform3D(Basis(Vector3.FORWARD, 0.25).scaled(Vector3.ONE * 1.05), spine + Vector3(0, -0.04, 0.2)))
	# Tromblon à rivets
	var gun := Node3D.new()
	gun.add_child(_box(Vector3(0.1, 0.12, 0.3), Vector3(0, 0.0, 0.12), WOOD)) # crosse
	var barrel := _cyl(0.045, 0.42, Vector3(0, 0.04, -0.2), BRASS)
	barrel.rotation.x = PI / 2
	gun.add_child(barrel)
	var bell := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.05
	cone.bottom_radius = 0.1
	cone.height = 0.14
	cone.radial_segments = 10
	bell.mesh = cone
	bell.material_override = Palette.toon(BRASS)
	bell.rotation.x = -PI / 2
	bell.position = Vector3(0, 0.04, -0.46)
	gun.add_child(bell)
	for z in [-0.08, -0.28]:
		var band := _cyl(0.052, 0.025, Vector3(0, 0.04, z), DARK)
		band.rotation.x = PI / 2
		gun.add_child(band)
	var tip := Node3D.new()
	tip.position = Vector3(0, 0.04, -0.54)
	gun.add_child(tip)
	var hand: Vector3 = model.bone_position("hand_r", "Pistol_Aim_Neutral")
	model.attach_to_bone("hand_r", gun, Transform3D(Basis(), hand + Vector3(0, 0.05, -0.08)), "Pistol_Aim_Neutral")
	model.gun_tip = tip


static func _box(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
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
