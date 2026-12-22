extends Node3D
## Modèle 3D animé d'un héros (squelette Quaternius) : rendu toon + contour, animations mélangées
## (jambes = déplacement, buste = visée selon l'angle vertical), accessoires fixés aux os.
## Purement visuel : rien ici n'influence les contrôles ni la physique.

const Teams := preload("res://scripts/core/teams.gd")
const SpineTwist := preload("res://scripts/player/spine_twist.gd")
const ToonMaterial := preload("res://scripts/player/toon_material.gd")
const WorldLight := preload("res://scripts/world/world_light.gd")
const Quality := preload("res://scripts/core/quality.gd")
const ANIMATIONS := "res://assets/animations/ual_standard.glb"
const SKELETON_PATH := "Armature/Skeleton3D"
const JOG_REFERENCE_SPEED := 4.5 ## vitesse (m/s) à laquelle l'animation de course est jouée à 1x
const WALK_REFERENCE_SPEED := 1.6 ## idem pour la marche
const MAX_LEG_YAW := 1.2 ## 70°
const GUARD_POSE_T := 0.0 ## instant de « Punch_Jab » utilisé comme pose de garde
## Contour d'épaisseur constante à l'écran (en pixels pour un écran de 720 px de haut) :
## il reste bien visible de loin, au lieu de s'amincir avec la distance.
const OUTLINE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
uniform vec4 color : source_color = vec4(0.05, 0.04, 0.08, 1.0);
uniform float width_px = 1.6;
void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 n = mat3(MODELVIEW_MATRIX) * NORMAL;
	vec2 dir = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	float len = length(dir);
	if (len > 0.00001) {
		dir /= len;
		dir.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
		clip.xy += dir * (width_px * 2.0 / 720.0) * clip.w;
	}
	POSITION = clip;
}
void fragment() {
	ALBEDO = color.rgb;
}
"""
## Liseré lumineux sur les bords du corps (ennemis seulement) : le contour rouge ne se confond plus
## avec le décor rouge de la fête foraine.
const RIM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.2, 0.25, 1.0);
uniform float strength = 0.0;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = color.rgb * f * strength;
}
"""
const OUTLINE_SELF_PX := 1.6
const OUTLINE_ALLY_PX := 2.2
const OUTLINE_ENEMY_PX := 4.5

static var _outline_shader: Shader
static var _rim_shader: Shader
var _rim: ShaderMaterial
var _enemy_rim := false
var _base_outline := Color.BLACK
var _glow := 0.0
var _glow_color := Color.WHITE

var hero: Node
var skeleton: Skeleton3D
var gun_tip: Node3D ## bout du canon (positionné par la tenue du héros)

var _instance: Node3D
var _tree: AnimationTree
var _twist: SkeletonModifier3D
var _leg_yaw := 0.0
var _air := 0.0
var _upper_bones: Array[NodePath] = []
var _outline: ShaderMaterial
var _dead := false
var _prop_meshes: Array = [] ## accessoires fusionnés éclairés : [maillage, tableaux d'origine] (recolorés par la tenue)
var _skinnable: Array[ShaderMaterial] = [] ## matériaux teintés par la tenue (corps et accessoires non lumineux)
var _shadow: ShaderMaterial ## ombre portée au sol (absente dans les menus)
var _shadow_t := 0.0
var _hit_flash := 0.0
var _outlined: Array[ShaderMaterial] = [] ## matériaux qui portent la passe de contour (retirée à la mort)
var _guard_on := false
var _guard := 0.0
var _cross := false ## coups de poing alternés
var _lunge := 0.0 ## élan du corps vers l'avant sur un coup de poing
var _punch_left := 0.0 ## temps restant du coup en cours (retour en garde ensuite)
var _melee_tree := false
## Extraits des coups : [animation, durée, début] (le début saute l'attente de l'animation d'origine).
const PUNCH_CLIPS := {
	"jab": ["Punch_Jab", 0.7, 0.11],
	"cross": ["Punch_Cross", 0.84, 0.15],
	"hook": ["Punch_Cross", 0.84, 0.13],
}
var _kick := 0.0 ## recul du tir (0 → 1)
var _flinch := 0.0 ## recul d'un coup encaissé
var _hit_cooldown := 0.0
var _lean := Vector2.ZERO ## inclinaison du corps (avant, côté)
var _was_on_floor := true
var _air_time := 0.0
var _squash := 0.0 ## tassement à la réception


func setup(scene: PackedScene, outfit: Script) -> void:
	Settings.changed.connect(func() -> void:
		if _enemy_rim and _outline:
			_apply_outline())
	_instance = scene.instantiate()
	_instance.rotation.y = PI # les modèles regardent vers +Z ; le jeu vers -Z
	add_child(_instance)
	skeleton = _instance.get_node(SKELETON_PATH)
	_apply_toon_materials()
	_collect_upper_body()
	if outfit:
		outfit.build(self) # accessoires, positionnés dans une pose de référence
		_merge_props()
	_build_animation_tree()
	_twist = SpineTwist.new()
	skeleton.add_child(_twist)


## Dans les menus (vitrine), le héros a un éclairage de studio et pas d'ombre portée.
func _studio() -> bool:
	return hero != null and hero.get("studio") == true


## Sol sous les pieds (rayon, 15 fois par seconde) : l'ombre s'y pose et s'efface en l'air.
func _update_shadow(delta: float) -> void:
	if _shadow == null:
		return
	_shadow_t -= delta
	if _shadow_t > 0.0 and hero.on_ground():
		return
	_shadow_t = 0.066
	var from: Vector3 = hero.get_global_transform_interpolated().origin + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 9.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var strength := 0.0
	if not hit.is_empty():
		_shadow.set_shader_parameter("ground_y", hit.position.y)
		strength = 0.6 * clampf(1.0 - (from.y - 0.5 - hit.position.y) / 7.0, 0.0, 1.0)
	_shadow.set_shader_parameter("strength", strength if Quality.level() > 0 or hero == get_tree().get_first_node_in_group("local_hero") else 0.0)


## Fixe un accessoire à un os. La position et l'orientation voulues sont données dans le repère du
## héros (avant = -Z) pour une pose de référence : la pose de repos du squelette (par défaut,
## pieds à plat et tête droite) ou une animation (ex. « Pistol_Aim_Neutral » pour l'arme).
func attach_to_bone(bone: String, node: Node3D, model_transform: Transform3D,
		reference_animation := "") -> void:
	var bone_global := _reference_bone_global(bone, reference_animation)
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone
	skeleton.add_child(attachment)
	attachment.add_child(node)
	node.transform = bone_global.affine_inverse() * global_transform * model_transform


## Performances : les accessoires (casque, arme, rollers, épaulettes…) sont faits de dizaines de petites
## formes, soit autant d'appels de dessin par héros. On les fusionne, os par os, en un seul maillage
## coloré par sommet (un pour les pièces éclairées, un pour les pièces lumineuses), avec le contour.
func _merge_props() -> void:
	for attachment in skeleton.find_children("*", "BoneAttachment3D", false, false):
		var groups := {} # lumineux ? -> [tableaux de sommets…]
		var merged_nodes: Array[MeshInstance3D] = []
		for mi in attachment.find_children("*", "MeshInstance3D", true, false):
			var mat := mi.material_override as StandardMaterial3D
			if mat == null or mi.mesh == null or mi.mesh.get_surface_count() != 1 or mat.albedo_texture:
				continue
			var glow := mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
			# Repère de la pièce par rapport à l'attache (en remontant les parents)
			var xf: Transform3D = mi.transform
			var p: Node = mi.get_parent()
			while p != attachment:
				xf = (p as Node3D).transform * xf
				p = p.get_parent()
			if not groups.has(glow):
				groups[glow] = {v = PackedVector3Array(), n = PackedVector3Array(), c = PackedColorArray(), i = PackedInt32Array()}
			var g: Dictionary = groups[glow]
			var arrays: Array = mi.mesh.surface_get_arrays(0)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var nb := xf.basis.inverse().transposed()
			var color := mat.albedo_color.srgb_to_linear()
			var base: int = g.v.size()
			var v: PackedVector3Array = g.v
			var n: PackedVector3Array = g.n
			var c: PackedColorArray = g.c
			var idx: PackedInt32Array = g.i
			for k in verts.size():
				v.append(xf * verts[k])
				n.append((nb * normals[k]).normalized())
				c.append(color)
			if indices.is_empty():
				for k in verts.size():
					idx.append(base + k)
			else:
				for k in indices:
					idx.append(base + k)
			g.v = v
			g.n = n
			g.c = c
			g.i = idx
			merged_nodes.append(mi)
		# Retrait après coup : une pièce peut porter d'autres pièces (on la vide sans la supprimer).
		for mi in merged_nodes:
			if mi.get_child_count() > 0:
				mi.mesh = null
				mi.material_override = null
			else:
				mi.get_parent().remove_child(mi)
				mi.queue_free()
		for glow in groups:
			var g: Dictionary = groups[glow]
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = g.v
			arrays[Mesh.ARRAY_NORMAL] = g.n
			arrays[Mesh.ARRAY_COLOR] = g.c
			arrays[Mesh.ARRAY_INDEX] = g.i
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var mat: ShaderMaterial
			if glow:
				mat = ShaderMaterial.new()
				mat.shader = WorldLight.shader("glow")
			else:
				mat = ToonMaterial.make(_studio(), true)
				mat.next_pass = _outline # les accessoires ont aussi le contour d'équipe
				_outlined.append(mat)
				_skinnable.append(mat)
				_prop_meshes.append([mesh, arrays])
			var merged := MeshInstance3D.new()
			merged.mesh = mesh
			merged.material_override = mat
			attachment.add_child(merged)


## Ajoute un maillage riggé sur le même squelette (cheveux, barbe), avec le rendu toon et le contour.
func add_rigged_mesh(scene: PackedScene) -> void:
	var holder := scene.instantiate()
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mi as MeshInstance3D
		mesh_instance.get_parent().remove_child(mesh_instance)
		mesh_instance.owner = null
		skeleton.add_child(mesh_instance)
		mesh_instance.skeleton = NodePath("..")
		_toon(mesh_instance, true)
	holder.free()


## Position d'un os dans le repère du héros, pour la pose de référence (voir attach_to_bone).
func bone_position(bone: String, reference_animation := "") -> Vector3:
	return global_transform.affine_inverse() * _reference_bone_global(bone, reference_animation).origin


func _reference_bone_global(bone: String, reference_animation: String) -> Transform3D:
	var index := skeleton.find_bone(bone)
	if reference_animation == "":
		return skeleton.global_transform * skeleton.get_bone_global_rest(index)
	# Pose d'une animation : on évalue l'animation sur une copie du squelette, sans toucher au vrai.
	var anim: Animation = (load(ANIMATIONS) as AnimationLibrary).get_animation(reference_animation)
	var local_poses := {}
	for t in anim.get_track_count():
		var path := anim.track_get_path(t)
		var b := skeleton.find_bone(path.get_concatenated_subnames())
		if b < 0:
			continue
		var pose: Transform3D = local_poses.get(b, skeleton.get_bone_rest(b))
		match anim.track_get_type(t):
			Animation.TYPE_POSITION_3D:
				pose.origin = anim.position_track_interpolate(t, 0.0)
			Animation.TYPE_ROTATION_3D:
				pose.basis = Basis(anim.rotation_track_interpolate(t, 0.0)).scaled(pose.basis.get_scale())
		local_poses[b] = pose
	var result: Transform3D = local_poses.get(index, skeleton.get_bone_rest(index))
	var parent := skeleton.get_bone_parent(index)
	while parent >= 0:
		result = local_poses.get(parent, skeleton.get_bone_rest(parent)) * result
		parent = skeleton.get_bone_parent(parent)
	return skeleton.global_transform * result


## Couleur du contour : noir et fin pour le joueur, bleu pour ses alliés,
## rouge vif et épais pour ses ennemis (pour bien les détacher du décor).
func set_outline_color(color: Color) -> void:
	_enemy_rim = color == Teams.RED
	_base_outline = color
	_apply_outline()


## Applique la couleur du contour ; pour un ennemi, celle choisie dans les options (rouge par défaut).
func _apply_outline() -> void:
	var color := Teams.enemy_outline() if _enemy_rim else _base_outline
	_outline.set_shader_parameter("color", color)
	var width := OUTLINE_SELF_PX
	if _enemy_rim:
		width = OUTLINE_ENEMY_PX
	elif _base_outline == Teams.BLUE:
		width = OUTLINE_ALLY_PX
	_outline.set_shader_parameter("width_px", width)
	_apply_rim()


## Lueur d'ultime : liseré lumineux épais à la couleur de l'ultime (strength 0 = retour à la normale).
func set_ult_glow(color: Color, strength: float) -> void:
	_glow_color = color
	_glow = strength
	_apply_rim()


func _apply_rim() -> void:
	if _glow > 0.0:
		_rim.set_shader_parameter("color", _glow_color)
		_rim.set_shader_parameter("strength", _glow)
		_rim.next_pass = _shadow
		_outline.next_pass = _rim
		return
	_rim.set_shader_parameter("color", Teams.enemy_outline())
	_rim.set_shader_parameter("strength", 1.1)
	# Le liseré n'existe que sur les ennemis : pas de passe de rendu en plus pour les autres.
	_rim.next_pass = _shadow
	_outline.next_pass = _rim if _enemy_rim else _shadow


## Tenue : recolore le corps (texture) et les accessoires (couleurs par sommet) : saturation,
## luminosité et contraste, puis teinte. Les parties lumineuses gardent leur couleur. Les textures
## recolorées sont mises en cache (une par texture et par tenue).
static var _skin_tex_cache := {}

func apply_skin(skin: Dictionary) -> void:
	var classic: bool = is_equal_approx(skin.get("sat", 1.0), 1.0) and is_equal_approx(skin.get("bright", 1.0), 1.0)
	var tint: Color = skin.get("tint", Color.WHITE)
	var rim: float = skin.get("rim", 0.0)
	for mat in _skinnable:
		if not mat.has_meta("base_color"):
			mat.set_meta("base_tex", mat.albedo_texture)
			mat.set_meta("base_color", mat.albedo_color)
		var tex: Texture2D = mat.get_meta("base_tex") if mat.has_meta("base_tex") else null
		if classic:
			mat.albedo_texture = tex
			mat.albedo_color = mat.get_meta("base_color")
		else:
			if tex:
				mat.albedo_texture = _skin_texture(tex, skin)
			mat.albedo_color = tint
		mat.rim = 0.25 + rim
	for entry in _prop_meshes:
		var mesh: ArrayMesh = entry[0]
		var arrays: Array = entry[1].duplicate()
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR].duplicate()
		if not classic:
			for i in colors.size():
				colors[i] = _skin_color(colors[i], skin)
		arrays[Mesh.ARRAY_COLOR] = colors
		var mat := mesh.surface_get_material(0) if mesh.get_surface_count() > 0 else null
		mesh.clear_surfaces()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if mat:
			mesh.surface_set_material(0, mat)


static func _skin_texture(tex: Texture2D, skin: Dictionary) -> Texture2D:
	var key := "%s|%s" % [tex.resource_path if tex.resource_path != "" else str(tex.get_rid()), skin.name]
	if _skin_tex_cache.has(key):
		return _skin_tex_cache[key]
	var img := tex.get_image().duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.adjust_bcs(skin.bright, skin.contrast, skin.sat)
	if img.has_mipmaps():
		img.generate_mipmaps()
	var out := ImageTexture.create_from_image(img)
	_skin_tex_cache[key] = out
	return out


static func _skin_color(c: Color, skin: Dictionary) -> Color:
	var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	var gray := Color(lum, lum, lum, c.a)
	var out := gray.lerp(c, skin.sat)
	out.r = clampf((out.r - 0.5) * skin.contrast + 0.5, 0.0, 1.0) * skin.bright
	out.g = clampf((out.g - 0.5) * skin.contrast + 0.5, 0.0, 1.0) * skin.bright
	out.b = clampf((out.b - 0.5) * skin.contrast + 0.5, 0.0, 1.0) * skin.bright
	return out


## Mort : animation de chute, et plus de contour (ni liseré ennemi, ni lueur d'ultime) sur le corps au sol.
func set_dead(dead: bool) -> void:
	_dead = dead
	for mat in _outlined:
		mat.next_pass = null if dead else _outline
	if dead:
		_tree.set("parameters/death_seek/seek_request", 0.0)
	_tree.set("parameters/dead/blend_amount", 1.0 if dead else 0.0)


func play_reload() -> void:
	_tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Coup de poing : gauche (direct), droite, puis crochet appuyé (le corps plonge vers l'avant).
## Chaque coup est un extrait de l'animation (sans le temps mort du début) qui s'enchaîne au précédent
## par un fondu court ; sa vitesse suit la cadence de l'arme, pour qu'aucun coup ne soit coupé net.
func play_punch() -> void:
	var step: int = hero.weapon.combo_step if hero and hero.weapon else 0
	var interval: float = hero.weapon.last_interval if hero and hero.weapon else 0.4
	if hero == null or hero.data.weapon.combo_finisher <= 0.0:
		_cross = not _cross
		step = 1 if _cross else 0
	if not _melee_tree:
		_fire_shot("power") # héros sans arbre de corps à corps (ne devrait pas arriver)
		return
	var clip: String = PUNCH_CLIPS.keys()[step]
	var length: float = PUNCH_CLIPS[clip][1]
	# Le coup entier dure à peu près l'intervalle : le bras revient en garde juste avant le coup suivant.
	var speed := clampf(length / maxf(interval * 1.05, 0.05), 1.0, 3.2)
	_tree.set("parameters/%s_speed/scale" % clip, speed)
	_tree.set("parameters/melee/transition_request", clip)
	_punch_left = length / speed
	_lunge = 1.0 if step == 2 else 0.45


## Tir : recul du buste (animation de tir plus coup de recul proportionnel à la puissance de l'arme).
func play_shot() -> void:
	var w: WeaponData = hero.data.weapon
	if w.kind == WeaponData.Kind.MELEE:
		play_punch()
		return
	_fire_shot("shoot")
	_kick = clampf(w.damage * maxi(w.pellets, 1) / 70.0, 0.25, 1.0)


## Coup encaissé : sursaut du buste (au plus deux fois par seconde) et léger recul.
func play_hit(amount: int) -> void:
	if not _dead and hero.get("rig") != null and not hero.is_in_group("local_hero"):
		_hit_flash = maxf(_hit_flash, clampf(amount / 45.0, 0.45, 1.0)) # éclair blanc bref
	if amount < 12 or _dead or _hit_cooldown > 0.0:
		return
	_hit_cooldown = 0.5
	_fire_shot("hit")
	_flinch = clampf(amount / 60.0, 0.3, 1.0)


## Roulade (dashs).
func play_roll() -> void:
	_fire_shot("roll")


## Mains levées : lancement d'un ultime.
func play_power() -> void:
	_fire_shot("power")


## Danse de victoire (fin de partie).
func play_dance(on := true) -> void:
	_tree.set("parameters/dance/blend_amount", 1.0 if on else 0.0)


func _fire_shot(node: String) -> void:
	_tree.set("parameters/%s/request" % node, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


const XRAY_SHADER := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_back, blend_mix;
uniform vec4 tint : source_color = vec4(1.0, 0.22, 0.3, 1.0);
void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float pulse = 0.75 + 0.25 * sin(TIME * 6.0);
	ALBEDO = tint.rgb;
	ALPHA = (0.28 + 0.6 * rim * rim) * pulse;
}
"""
static var _xray: ShaderMaterial


## Repéré (fléchette ou ultime de Mira) : silhouette rouge visible à travers les murs.
func set_revealed(on: bool) -> void:
	if on and _xray == null:
		var sh := Shader.new()
		sh.code = XRAY_SHADER
		_xray = ShaderMaterial.new()
		_xray.shader = sh
		_xray.render_priority = 10
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _xray if on else null


## Garde de boxe (poings levés), fondue en douceur.
func set_guard(on: bool) -> void:
	_guard_on = on


func play_throw() -> void:
	_tree.set("parameters/throw/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _process(delta: float) -> void:
	if hero == null or _tree == null:
		return
	_update_shadow(delta)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 7.0)
		for m in _skinnable:
			m.set_shader_parameter("flash", _hit_flash * 0.7)
	if _dead:
		_twist.yaw = 0.0
		_instance.rotation.x = 0.0
		_instance.rotation.z = 0.0
		_instance.scale = Vector3.ONE
		return
	var local_v: Vector3 = hero.global_basis.inverse() * hero.velocity
	var speed := Vector2(local_v.x, local_v.z).length()
	var on_floor: bool = hero.on_ground()

	# Jambes : elles s'orientent vers la direction du déplacement ; en marche arrière, l'animation
	# de course est jouée à l'envers. Le buste compense pour rester face à la visée.
	var target_leg_yaw := 0.0
	var direction := 1.0
	if speed > 0.5 and on_floor:
		var move_angle := atan2(local_v.x, -local_v.z) # 0 = avant, positif = droite
		if absf(move_angle) > deg_to_rad(110.0):
			direction = -1.0
			move_angle = wrapf(move_angle - PI, -PI, PI)
		target_leg_yaw = clampf(move_angle, -MAX_LEG_YAW, MAX_LEG_YAW)
	_leg_yaw = lerp_angle(_leg_yaw, target_leg_yaw, minf(1.0, 14.0 * delta))
	_instance.rotation.y = PI - _leg_yaw
	_twist.yaw = _leg_yaw

	var move_speed: float = hero.data.move_speed
	# Marche jusqu'à 2,8 m/s (visée, garde, ralentissements), puis course, puis sprint
	_tree.set("parameters/walking/blend_amount", clampf(speed / 1.2, 0.0, 1.0))
	_tree.set("parameters/run/blend_amount", clampf((speed - 2.2) / maxf(move_speed - 2.2, 0.5), 0.0, 1.0))
	_tree.set("parameters/sprint/blend_amount", clampf((speed - move_speed) / 8.0, 0.0, 1.0))
	_tree.set("parameters/walk_speed/scale", direction * clampf(speed / WALK_REFERENCE_SPEED, 0.6, 1.6))
	_tree.set("parameters/run_speed/scale", direction * clampf(speed / JOG_REFERENCE_SPEED, 0.7, 2.0))
	_air = move_toward(_air, 0.0 if on_floor else 1.0, 8.0 * delta)
	_tree.set("parameters/air/blend_amount", _air)
	# Réception : jambes qui amortissent et léger tassement, si la chute a duré
	if on_floor and not _was_on_floor and _air_time > 0.35:
		_fire_shot("land")
		_squash = clampf(_air_time * 0.12, 0.04, 0.1)
	_air_time = 0.0 if on_floor else _air_time + delta
	_was_on_floor = on_floor
	_procedural(local_v, speed, move_speed, delta)
	if _punch_left > 0.0:
		_punch_left -= delta
		if _punch_left <= 0.0:
			_tree.set("parameters/melee/transition_request", "stance")
	var guard_target := 1.0 if _guard_on else 0.0
	if _guard != guard_target or _guard_on:
		_guard = move_toward(_guard, guard_target, 10.0 * delta)
		_tree.set("parameters/guard/blend_amount", _guard)
		_tree.set("parameters/guard_seek/seek_request", GUARD_POSE_T)
	var pitch: float = hero.rig.pitch if hero.rig else 0.0
	_tree.set("parameters/aim/blend_amount", clampf(pitch / 0.8, -1.0, 1.0))


## Mouvements procéduraux, par-dessus les animations : inclinaison dans les virages et au sprint,
## recul du tir et des coups encaissés, tassement à la réception.
func _procedural(local_v: Vector3, speed: float, move_speed: float, delta: float) -> void:
	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	var lean_target := Vector2.ZERO
	if hero.on_ground():
		lean_target.x = clampf((speed - move_speed * 0.9) / move_speed, 0.0, 1.0) * 0.22 # penché en avant au sprint, en charge
		lean_target.y = clampf(local_v.x / maxf(move_speed, 1.0), -1.0, 1.0) * 0.08 # vers le côté du pas chassé
	_lean = _lean.lerp(lean_target, minf(1.0, 8.0 * delta))
	_kick = move_toward(_kick, 0.0, delta * 6.0)
	_lunge = move_toward(_lunge, 0.0, delta * 4.0)
	_flinch = move_toward(_flinch, 0.0, delta * 5.0)
	_squash = move_toward(_squash, 0.0, delta * 0.6)
	_instance.rotation.x = _lean.x - _kick * 0.07 - _flinch * 0.09 + _lunge * 0.16
	_instance.rotation.z = _lean.y
	var sq := _squash
	_instance.scale = Vector3(1.0 + sq * 0.5, 1.0 - sq, 1.0 + sq * 0.5)


func _apply_toon_materials() -> void:
	if _outline_shader == null:
		_outline_shader = Shader.new()
		_outline_shader.code = OUTLINE_SHADER
	var outline := ShaderMaterial.new()
	outline.shader = _outline_shader
	_outline = outline
	if _rim_shader == null:
		_rim_shader = Shader.new()
		_rim_shader.code = RIM_SHADER
	_rim = ShaderMaterial.new()
	_rim.shader = _rim_shader
	if not _studio():
		_shadow = ShaderMaterial.new()
		_shadow.shader = WorldLight.shader("hero_shadow")
		_shadow.render_priority = -1
		WorldLight.apply_hero(_shadow, false)
		_shadow.set_shader_parameter("strength", 0.0)
		_outline.next_pass = _shadow
	for mi in _instance.find_children("*", "MeshInstance3D", true, false):
		_toon(mi, not String(mi.name).begins_with("Eye") and not String(mi.name).begins_with("Face"))


func _toon(mesh_instance: MeshInstance3D, with_outline: bool) -> void:
	for s in mesh_instance.mesh.get_surface_count():
		var src := mesh_instance.get_active_material(s)
		var mat := ToonMaterial.make(_studio())
		if src is StandardMaterial3D:
			mat.albedo_texture = src.albedo_texture
			mat.albedo_color = src.albedo_color
		_skinnable.append(mat)
		if with_outline:
			mat.next_pass = _outline
			_outlined.append(mat)
		mesh_instance.set_surface_override_material(s, mat)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _collect_upper_body() -> void:
	var root_bone := skeleton.find_bone("spine_01")
	for i in skeleton.get_bone_count():
		var b := i
		while b >= 0 and b != root_bone:
			b = skeleton.get_bone_parent(b)
		if b == root_bone:
			_upper_bones.append(NodePath(SKELETON_PATH + ":" + skeleton.get_bone_name(i)))


func _build_animation_tree() -> void:
	var lib: AnimationLibrary = load(ANIMATIONS)
	var melee: bool = hero != null and hero.data.weapon and hero.data.weapon.kind == WeaponData.Kind.MELEE
	var bt := AnimationNodeBlendTree.new()
	var anim := func(node_name: String, animation: String) -> void:
		var n := AnimationNodeAnimation.new()
		n.animation = animation
		bt.add_node(node_name, n)
	var add := func(node_name: String, node: AnimationNode) -> void:
		bt.add_node(node_name, node)
	# Déplacement : immobile → marche → course → sprint, en l'air, réception, roulade
	anim.call("idle", "Pistol_Idle")
	anim.call("walk", "Walk")
	anim.call("jog", "Jog_Fwd")
	anim.call("sprint_anim", "Sprint")
	anim.call("jump", "Jump")
	anim.call("land_anim", "Jump_Land")
	anim.call("roll_anim", "Roll")
	# Buste : visée (ou garde de boxe pour le corps à corps) et actions
	anim.call("aim_down", "Pistol_Aim_Down")
	anim.call("aim_neutral", "Pistol_Aim_Neutral")
	anim.call("aim_up", "Pistol_Aim_Up")
	anim.call("stance_anim", "Punch_Jab")
	anim.call("shoot_anim", "Pistol_Shoot")
	anim.call("reload_anim", "Pistol_Reload")
	anim.call("throw_anim", "Spell_Simple_Shoot")
	anim.call("power_anim", "Spell_Simple_Enter")
	anim.call("hit_anim", "Hit_Chest")
	anim.call("guard_anim", "Punch_Jab")
	anim.call("death_anim", "Death01")
	anim.call("dance_anim", "Dance")
	for n in ["walk_speed", "run_speed", "land_speed", "roll_speed", "shoot_speed", "stance_hold",
			"guard_hold"]:
		add.call(n, AnimationNodeTimeScale.new())
	for n in ["stance_seek", "guard_seek", "death_seek"]:
		add.call(n, AnimationNodeTimeSeek.new())
	for n in ["walking", "run", "sprint", "air", "upper", "guard", "dead", "dance"]:
		add.call(n, AnimationNodeBlend2.new())
	add.call("aim", AnimationNodeBlend3.new())
	var shots := {
		"land": [0.05, 0.2, false], "roll": [0.05, 0.15, false],
		"shoot": [0.02, 0.12, true], "reload": [0.1, 0.2, true], "throw": [0.05, 0.15, true],
		"power": [0.06, 0.2, true],
		"hit": [0.03, 0.12, true],
	}
	for n in shots:
		var o := AnimationNodeOneShot.new()
		o.fadein_time = shots[n][0]
		o.fadeout_time = shots[n][1]
		if shots[n][2]:
			o.filter_enabled = true
			for path in _upper_bones:
				o.set_filter_path(path, true)
		add.call(n, o)
	# La réception ne touche que les jambes (on continue de viser pendant l'atterrissage)
	var land: AnimationNodeOneShot = bt.get_node("land")
	land.filter_enabled = true
	for i in skeleton.get_bone_count():
		var path := NodePath(SKELETON_PATH + ":" + skeleton.get_bone_name(i))
		if not path in _upper_bones:
			land.set_filter_path(path, true)
	for n in ["upper", "guard"]:
		var b2: AnimationNodeBlend2 = bt.get_node(n)
		b2.filter_enabled = true
		for path in _upper_bones:
			b2.set_filter_path(path, true)

	bt.connect_node("walk_speed", 0, "walk")
	bt.connect_node("run_speed", 0, "jog")
	bt.connect_node("walking", 0, "idle")
	bt.connect_node("walking", 1, "walk_speed")
	bt.connect_node("run", 0, "walking")
	bt.connect_node("run", 1, "run_speed")
	bt.connect_node("sprint", 0, "run")
	bt.connect_node("sprint", 1, "sprint_anim")
	bt.connect_node("air", 0, "sprint")
	bt.connect_node("air", 1, "jump")
	bt.connect_node("land_speed", 0, "land_anim")
	bt.connect_node("land", 0, "air")
	bt.connect_node("land", 1, "land_speed")
	bt.connect_node("roll_speed", 0, "roll_anim")
	bt.connect_node("roll", 0, "land")
	bt.connect_node("roll", 1, "roll_speed")
	bt.connect_node("aim", 0, "aim_down")
	bt.connect_node("aim", 1, "aim_neutral")
	bt.connect_node("aim", 2, "aim_up")
	bt.connect_node("stance_hold", 0, "stance_anim")
	bt.connect_node("stance_seek", 0, "stance_hold")
	bt.connect_node("upper", 0, "roll")
	if melee:
		# Corps à corps : garde de boxe et coups, enchaînés par un fondu court (jamais coupés net)
		var tr := AnimationNodeTransition.new()
		tr.xfade_time = 0.07
		tr.allow_transition_to_self = true
		bt.add_node("melee", tr)
		tr.add_input("stance")
		bt.connect_node("melee", 0, "stance_seek")
		for clip in PUNCH_CLIPS:
			var a := AnimationNodeAnimation.new()
			a.animation = PUNCH_CLIPS[clip][0]
			a.use_custom_timeline = true
			a.timeline_length = PUNCH_CLIPS[clip][1]
			a.start_offset = PUNCH_CLIPS[clip][2]
			a.stretch_time_scale = false
			a.loop_mode = Animation.LOOP_NONE
			bt.add_node(clip + "_anim", a)
			bt.add_node(clip + "_speed", AnimationNodeTimeScale.new())
			bt.connect_node(clip + "_speed", 0, clip + "_anim")
			var i := tr.get_input_count()
			tr.add_input(clip)
			tr.set_input_reset(i, true)
			bt.connect_node("melee", i, clip + "_speed")
		bt.connect_node("upper", 1, "melee")
		_melee_tree = true
	else:
		bt.connect_node("upper", 1, "aim")
	bt.connect_node("shoot_speed", 0, "shoot_anim")
	bt.connect_node("shoot", 0, "upper")
	bt.connect_node("shoot", 1, "shoot_speed")
	bt.connect_node("reload", 0, "shoot")
	bt.connect_node("reload", 1, "reload_anim")
	bt.connect_node("throw", 0, "reload")
	bt.connect_node("throw", 1, "throw_anim")
	bt.connect_node("power", 0, "throw")
	bt.connect_node("power", 1, "power_anim")
	bt.connect_node("hit", 0, "power")
	bt.connect_node("hit", 1, "hit_anim")
	bt.connect_node("guard_hold", 0, "guard_anim")
	bt.connect_node("guard_seek", 0, "guard_hold")
	bt.connect_node("guard", 0, "hit")
	bt.connect_node("guard", 1, "guard_seek")
	bt.connect_node("dance", 0, "guard")
	bt.connect_node("dance", 1, "dance_anim")
	bt.connect_node("death_seek", 0, "death_anim")
	bt.connect_node("dead", 0, "dance")
	bt.connect_node("dead", 1, "death_seek")
	bt.connect_node("output", 0, "dead")

	_tree = AnimationTree.new()
	_tree.root_node = NodePath("..")
	_tree.add_animation_library("", lib)
	_tree.tree_root = bt
	_instance.add_child(_tree)
	_tree.set("parameters/upper/blend_amount", 1.0)
	_tree.set("parameters/guard_hold/scale", 0.0) # pose figée : poings levés devant le visage
	_tree.set("parameters/stance_hold/scale", 0.0) # garde de boxe permanente pour le corps à corps
	_tree.set("parameters/stance_seek/seek_request", GUARD_POSE_T)
	if _melee_tree:
		_tree.set("parameters/melee/transition_request", "stance") # sinon aucun état au départ (pose de repos)
	_tree.set("parameters/land_speed/scale", 1.7)
	_tree.set("parameters/roll_speed/scale", 2.6)
	_tree.set("parameters/shoot_speed/scale", 1.4)
	_tree.active = true
