extends RefCounted
## Accessoires de Mira (championne du stand de tir) : cheveux longs blonds, canotier de paille à ruban
## rouge, cocarde de championne, carabine de foire à lunette (bouchon au bout du canon).
## Repère du héros : avant = -Z.

const Palette := preload("res://scripts/core/palette.gd")

const STRAW := Color(0.95, 0.82, 0.45)
const RED := Color(0.86, 0.18, 0.24)
const WOOD := Color(0.58, 0.34, 0.18)
const STEEL := Color(0.3, 0.32, 0.38)
const BRASS := Color(0.92, 0.7, 0.26)
const CORK := Color(0.85, 0.68, 0.45)
const BLUE := Color(0.2, 0.42, 0.9)
const GOLD := Color(1.0, 0.8, 0.2)


static func build(model: Node3D) -> void:
	model.add_rigged_mesh(load("res://assets/characters/mira/hair_long.gltf"))
	# Canotier : large bord plat, calotte basse, ruban rouge
	var head: Vector3 = model.bone_position("Head")
	var hat := Node3D.new()
	hat.add_child(_cyl(0.21, 0.018, Vector3.ZERO, STRAW))
	hat.add_child(_cyl(0.12, 0.085, Vector3(0, 0.045, 0), STRAW))
	hat.add_child(_cyl(0.123, 0.03, Vector3(0, 0.03, 0), RED))
	model.attach_to_bone("Head", hat, Transform3D(Basis.from_euler(Vector3(-0.12, 0, 0.08)), head + Vector3(0, 0.19, 0.01)))
	# Cocarde de championne sur le gilet
	var spine: Vector3 = model.bone_position("spine_03")
	var badge := Node3D.new()
	var disc := _cyl(0.045, 0.015, Vector3.ZERO, GOLD)
	disc.rotation.x = PI / 2
	badge.add_child(disc)
	for x in [-0.02, 0.02]:
		var ribbon := _box(Vector3(0.025, 0.07, 0.008), Vector3(x, -0.06, 0.004), BLUE)
		ribbon.rotation.z = -x * 8.0
		badge.add_child(ribbon)
	model.attach_to_bone("spine_03", badge, Transform3D(Basis(), spine + Vector3(0.08, 0.04, -0.13)))
	# Carabine de foire à lunette
	var gun := Node3D.new()
	gun.add_child(_box(Vector3(0.07, 0.11, 0.3), Vector3(0, -0.02, 0.14), WOOD)) # crosse
	gun.add_child(_box(Vector3(0.06, 0.06, 0.28), Vector3(0, 0.02, -0.14), WOOD.darkened(0.15))) # fût
	var barrel := _cyl(0.02, 0.62, Vector3(0, 0.04, -0.42), STEEL)
	barrel.rotation.x = PI / 2
	gun.add_child(barrel)
	var scope := _cyl(0.03, 0.22, Vector3(0, 0.1, -0.08), BRASS)
	scope.rotation.x = PI / 2
	gun.add_child(scope)
	for z in [0.03, -0.19]:
		var lens := _cyl(0.036, 0.03, Vector3(0, 0.1, z), STEEL)
		lens.rotation.x = PI / 2
		gun.add_child(lens)
	var cork := _cyl(0.028, 0.05, Vector3(0, 0.04, -0.75), CORK)
	cork.rotation.x = PI / 2
	gun.add_child(cork)
	var tip := Node3D.new()
	tip.position = Vector3(0, 0.04, -0.78)
	gun.add_child(tip)
	var hand: Vector3 = model.bone_position("hand_r", "Pistol_Aim_Neutral")
	model.attach_to_bone("hand_r", gun, Transform3D(Basis(), hand + Vector3(0, 0.04, -0.06)), "Pistol_Aim_Neutral")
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
	c.radial_segments = 12
	mi.mesh = c
	mi.position = pos
	mi.material_override = Palette.toon(color)
	return mi
