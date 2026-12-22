extends Node3D
## Pack de santé posé sur la carte. On le ramasse en passant dessus (si l'on n'a pas tous ses PV) :
## petit pack +75 PV, réapparaît au bout de 10 s ; grand pack +150 PV, réapparaît au bout de 15 s.
## Visuel : socle avec anneau lumineux, croix verte qui tourne et flotte. Pendant l'attente, une croix
## fantôme grandit au-dessus du socle pour montrer quand il revient.

const Palette := preload("res://scripts/core/palette.gd")
const Fx := preload("res://scripts/world/fx.gd")
const Sfx := preload("res://scripts/core/sfx.gd")

signal picked(hero: Node)

const SMALL_HEAL := 75
const BIG_HEAL := 150
const SMALL_RESPAWN := 10.0
const BIG_RESPAWN := 15.0
const PICK_RADIUS := 1.1
const GREEN := Color(0.35, 1.0, 0.55)
const BIG_GOLD := Color(1.0, 0.82, 0.3)

var big := false
var _respawn_left := 0.0
var _check_t := 0.0
var _cross: Node3D
var _cross_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _beam_mat: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	add_to_group("health_packs")
	var s := 1.3 if big else 1.0
	# Socle : disque sombre et anneau lumineux (doré pour le grand pack)
	var base := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.62 * s
	disc.bottom_radius = 0.72 * s
	disc.height = 0.12
	disc.radial_segments = 20
	disc.rings = 1
	base.mesh = disc
	base.material_override = Palette.toon(Color(0.2, 0.22, 0.28))
	base.position.y = 0.06
	add_child(base)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.5 * s
	torus.outer_radius = 0.6 * s
	torus.rings = 24
	torus.ring_segments = 6
	ring.mesh = torus
	_ring_mat = Palette.toon(BIG_GOLD if big else GREEN, true)
	ring.material_override = _ring_mat
	ring.position.y = 0.13
	ring.scale = Vector3(1, 0.5, 1)
	add_child(ring)
	# Colonne de lumière translucide : on repère le pack de loin
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.32 * s
	cyl.bottom_radius = 0.5 * s
	cyl.height = 2.4
	cyl.radial_segments = 12
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	beam.mesh = cyl
	_beam_mat = Palette.toon(BIG_GOLD if big else GREEN, true)
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color.a = 0.16
	beam.material_override = _beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position.y = 1.3
	add_child(beam)
	# Croix (deux barres), deux croix pour le grand pack
	_cross = Node3D.new()
	_cross.position.y = 0.85 * s
	add_child(_cross)
	_cross_mat = Palette.toon(GREEN, true)
	_cross_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var bars := [Vector3(0.62, 0.2, 0.2), Vector3(0.2, 0.62, 0.2)]
	for size in bars:
		var bar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size * s
		bar.mesh = box
		bar.material_override = _cross_mat
		_cross.add_child(bar)
	var light_core := MeshInstance3D.new()
	var core := BoxMesh.new()
	core.size = Vector3(0.24, 0.24, 0.24) * s
	light_core.mesh = core
	light_core.material_override = Palette.toon(Color(1, 1, 1), true)
	_cross.add_child(light_core)


func available() -> bool:
	return _respawn_left <= 0.0


func heal_amount() -> int:
	return BIG_HEAL if big else SMALL_HEAL


func _process(delta: float) -> void:
	_t += delta
	_cross.rotation.y = _t * 1.6
	if available():
		_cross.position.y = (0.85 + 0.08 * sin(_t * 2.4)) * (1.3 if big else 1.0)
		_cross.scale = Vector3.ONE
		_cross_mat.albedo_color.a = 1.0
	else:
		# Croix fantôme qui grandit jusqu'au retour du pack
		var total := BIG_RESPAWN if big else SMALL_RESPAWN
		var k := 1.0 - _respawn_left / total
		_cross.scale = Vector3.ONE * lerpf(0.25, 0.9, k)
		_cross_mat.albedo_color.a = 0.22


func _physics_process(delta: float) -> void:
	if not available():
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			_respawn_left = 0.0
			_ring_mat.albedo_color = BIG_GOLD if big else GREEN
			_beam_mat.albedo_color.a = 0.16
			Sfx.play_3d(self, "bubble_pop", global_position, -8.0, 25.0)
		return
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = 0.05
	for h in get_tree().get_nodes_in_group("heroes"):
		if not h.alive or h.hp >= h.data.max_hp:
			continue
		var d: Vector3 = h.global_position - global_position
		if d.y > -0.6 and d.y < 1.6 and Vector2(d.x, d.z).length() < PICK_RADIUS:
			_take(h)
			return


func _take(h: Node) -> void:
	h.heal(heal_amount())
	picked.emit(h)
	Fx.heal(global_position + Vector3.UP * 0.9, 16)
	Fx.emit(Fx.Kind.RING, global_position + Vector3.UP * 0.9, Vector3.ZERO, GREEN, 0.35, 0.2, 1.5)
	_respawn_left = BIG_RESPAWN if big else SMALL_RESPAWN
	_ring_mat.albedo_color = Color(0.35, 0.38, 0.45)
	_beam_mat.albedo_color.a = 0.0
	Sfx.play_3d(self, "heal_hit", global_position, 2.0, 30.0)
