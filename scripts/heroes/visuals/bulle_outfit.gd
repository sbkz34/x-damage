extends RefCounted
## Accessoires de Bulle (artiste des bulles de la fête foraine) : chapeau melon, nœud papillon,
## réservoir de savon dans le dos, souffleur à bulles (anneau au bout d'une canne).

const Palette := preload("res://scripts/core/palette.gd")

const SKY := Color(0.55, 0.85, 1.0)
const DARK := Color(0.12, 0.11, 0.18)
const RED := Color(0.9, 0.2, 0.3)
const STEEL := Color(0.62, 0.66, 0.72)
const GOLD := Color(1.0, 0.78, 0.15)


static func build(model: Node3D) -> void:
	model.add_rigged_mesh(load("res://assets/characters/bulle/hair_simpleparted.gltf"))
	# Chapeau melon
	var head: Vector3 = model.bone_position("Head")
	var hat := Node3D.new()
	hat.add_child(_cyl(0.17, 0.02, Vector3.ZERO, DARK))
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.115
	sphere.height = 0.115
	sphere.is_hemisphere = true
	sphere.radial_segments = 14
	sphere.rings = 5
	dome.mesh = sphere
	dome.material_override = Palette.toon(DARK)
	dome.scale = Vector3(1.0, 1.25, 1.05)
	hat.add_child(dome)
	hat.add_child(_cyl(0.118, 0.03, Vector3(0, 0.02, 0), RED)) # ruban
	model.attach_to_bone("Head", hat, Transform3D(Basis(), head + Vector3(0, 0.2, 0.0)))
	# Nœud papillon
	var neck: Vector3 = model.bone_position("neck_01")
	var bow := Node3D.new()
	for x in [-0.045, 0.045]:
		var wing := _box(Vector3(0.06, 0.05, 0.02), Vector3(x, 0, 0), RED)
		wing.rotation.z = 0.35 if x > 0 else -0.35
		bow.add_child(wing)
	bow.add_child(_box(Vector3(0.03, 0.03, 0.025), Vector3.ZERO, RED))
	model.attach_to_bone("neck_01", bow, Transform3D(Basis(), neck + Vector3(0, -0.04, -0.1)))
	# Réservoir de savon (bocal lumineux) dans le dos
	var spine: Vector3 = model.bone_position("spine_03")
	var tank := Node3D.new()
	tank.add_child(_cyl(0.12, 0.36, Vector3.ZERO, SKY, true))
	tank.add_child(_cyl(0.13, 0.04, Vector3(0, 0.19, 0), GOLD))
	tank.add_child(_cyl(0.13, 0.04, Vector3(0, -0.19, 0), GOLD))
	model.attach_to_bone("spine_03", tank, Transform3D(Basis(), spine + Vector3(0, 0.0, 0.21)))
	# Souffleur à bulles : canne et anneau
	var wand := Node3D.new()
	var stick := _cyl(0.016, 0.34, Vector3(0, 0.02, -0.12), GOLD)
	stick.rotation.x = PI / 2
	wand.add_child(stick)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.085
	torus.outer_radius = 0.11
	torus.rings = 16
	torus.ring_segments = 6
	ring.mesh = torus
	ring.material_override = Palette.toon(SKY, true)
	ring.rotation.x = PI / 2
	ring.position = Vector3(0, 0.02, -0.39)
	wand.add_child(ring)
	var tip := Node3D.new()
	tip.position = Vector3(0, 0.02, -0.45)
	wand.add_child(tip)
	var hand: Vector3 = model.bone_position("hand_r", "Pistol_Aim_Neutral")
	model.attach_to_bone("hand_r", wand, Transform3D(Basis(), hand + Vector3(-0.01, 0.04, -0.04)), "Pistol_Aim_Neutral")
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
