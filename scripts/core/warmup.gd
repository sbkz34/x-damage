extends Node3D
## Préchauffage au chargement : affiche une fois, cachés derrière un écran « Chargement », tous les
## matériaux d'effets (clous, flash, explosion, colis, chiffres de dégâts) et les caractères du HUD
## à toutes les tailles utilisées. Sans ça, leur première apparition en partie (shader à compiler,
## glyphes à générer) peut provoquer une saccade.

const Palette := preload("res://scripts/core/palette.gd")
const Sfx := preload("res://scripts/core/sfx.gd")

const FRAMES := 4
const CHARSET := "ABCDEFGHIJKLMNOPQRSTUVWXYZÉÈÀÂÊÎÔÛÇabcdefghijklmnopqrstuvwxyzéèàâêîôûç0123456789%/<>:·.,'-()"
const FONT_SIZES := [13, 14, 15, 16, 17, 18, 20, 22, 24, 26, 30, 32, 34, 44, 48, 64, 96]

var camera: Camera3D
var _frames := FRAMES
var _cover: CanvasLayer


class Cover extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.05, 0.12))
		var font := ThemeDB.fallback_font
		var y := 0.0
		for fs in FONT_SIZES:
			draw_string(font, Vector2(0, y), CHARSET, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.01))
			y += 2.0
		var text := "Chargement..."
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		draw_string(font, size * 0.5 - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 0.8, 0))


func _ready() -> void:
	Sfx.preload_all()
	_cover = CanvasLayer.new()
	_cover.layer = 200
	var c := Cover.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.add_child(c)
	add_child(_cover)

	var mats: Array[Material] = []
	mats.append(Palette.toon(Palette.FLASH, true)) # clous, flash du canon, impacts
	var blast := Palette.toon(Color(1.0, 0.6, 0.15), true) # explosion (transparente)
	blast.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blast.albedo_color.a = 0.5
	mats.append(blast)
	var emissive := Palette.toon(Color(0.78, 0.52, 0.28)) # colis, mannequins qui clignotent
	emissive.emission_enabled = true
	emissive.emission = Color(1, 0.2, 0.2)
	mats.append(emissive)
	mats.append(Palette.toon(Color.WHITE))
	var i := 0
	for m in mats:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * 0.3
		mi.mesh = box
		mi.material_override = m
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(mi)
		mi.position = Vector3((i - 1.5) * 0.4, 0, 0)
		i += 1
	var label := Label3D.new()
	label.text = "0123456789 Éliminé /"
	label.no_depth_test = true
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size = 12
	add_child(label)
	label.position = Vector3(0, 0.4, 0)


func _process(_delta: float) -> void:
	if camera:
		global_transform = camera.global_transform * Transform3D(Basis(), Vector3(0, 0, -2.5))
	_frames -= 1
	if _frames <= 0:
		queue_free()
