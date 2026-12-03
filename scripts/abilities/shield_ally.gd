extends "res://scripts/abilities/ability.gd"
## Bulle protectrice : bouclier sur l'allié visé (dans un cône étroit, à portée), sinon sur soi-même.

const Teams := preload("res://scripts/core/teams.gd")
const Sfx := preload("res://scripts/core/sfx.gd")

var forced_target: Node = null ## les bots choisissent leur cible eux-mêmes


func _on_activate() -> void:
	var target: Node = forced_target if is_instance_valid(forced_target) else _aimed_ally()
	forced_target = null
	if target == null:
		target = hero
	target.add_shield(data.bonus_shield, data.bonus_shield_hold)
	_bubble_fx(target)
	if target != hero:
		# Protéger un allié compte comme un soin (statistiques, charge d'ultime, assistance)
		hero.ult_charge = minf(hero.data.ult_cost, hero.ult_charge + data.bonus_shield * 0.5)
		hero.heal_confirmed.emit(target, data.bonus_shield)
		target._recent_healers[hero] = Time.get_ticks_msec()


## Allié vivant le plus proche du centre de visée (cône de 12°), à portée et visible.
func _aimed_ally() -> Node:
	var origin: Vector3 = hero.rig.aim_origin()
	var dir: Vector3 = hero.rig.aim_direction()
	var best: Node = null
	var best_angle := 12.0
	for h in hero.get_tree().get_nodes_in_group("heroes"):
		if h == hero or not h.alive or Teams.are_enemies(hero, h):
			continue
		var to: Vector3 = h.aim_point() - origin
		if to.length() > data.radius:
			continue
		var angle := rad_to_deg(dir.angle_to(to))
		if angle < best_angle:
			var q := PhysicsRayQueryParameters3D.create(origin, h.aim_point())
			q.collision_mask = 1
			if hero.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				best_angle = angle
				best = h
	return best


## Bulle visible quelques instants autour du héros protégé.
func _bubble_fx(target: Node) -> void:
	var mi := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = target.data.body_height * 0.62
	sphere.height = sphere.radius * 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	mi.mesh = sphere
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(data.object_color, 0.22)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3.UP * target.data.body_height * 0.5
	target.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, data.bonus_shield_hold).set_delay(0.3)
	tw.tween_callback(mi.queue_free)
	if data.impact_sound != "":
		Sfx.play_hero(target, data.impact_sound, -2.0)
