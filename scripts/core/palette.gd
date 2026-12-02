extends RefCounted
## Couleurs et matériaux partagés (rendu « toon » : éclairage en paliers, aucun reflet réaliste).

const HERO := Color(1.0, 0.8, 0.0)
const HERO_DARK := Color(0.12, 0.1, 0.18)
const ENEMY := Color(0.93, 0.27, 0.35)
const COVER := Color(0.96, 0.55, 0.2)
const PLATFORM := Color(0.36, 0.55, 0.95)
const WALL := Color(0.62, 0.64, 0.7)
const POINT := Color(0.3, 0.85, 0.6)
const FLASH := Color(1.0, 0.95, 0.7)


static func toon(color: Color, emissive := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if emissive:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
