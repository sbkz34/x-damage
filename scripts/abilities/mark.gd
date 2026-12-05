extends "res://scripts/abilities/ability.gd"
## Fléchette pisteuse (Mira) : un tir instantané vers le réticule. L'ennemi touché est blessé et
## repéré pendant data.duration secondes (visible à travers les murs, dégâts subis +15 %).
## data : radius (portée), damage, duration.

const Teams := preload("res://scripts/core/teams.gd")
const Sfx := preload("res://scripts/core/sfx.gd")


func _on_activate() -> void:
	var origin: Vector3 = hero.rig.aim_origin() if hero.rig else hero.aim_point()
	var dir: Vector3 = hero.rig.aim_direction() if hero.rig else hero.forward_flat()
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * data.radius)
	q.collision_mask = 1 | 2 | 4
	var exclude: Array[RID] = [hero.get_rid()]
	for h in hero.get_tree().get_nodes_in_group("heroes"):
		if h.team == hero.team:
			exclude.append(h.get_rid())
	q.exclude = exclude
	var hit: Dictionary = hero.get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit.position if not hit.is_empty() else q.to
	hero.weapon._tracer(hero.muzzle_position(), end)
	if hit.is_empty():
		return
	var victim: Object = hit.collider
	if victim.has_method("take_hit") and Teams.are_enemies(hero, victim):
		if victim.has_method("mark"):
			victim.mark(data.duration)
		hero.deal_damage(victim, data.damage, end, false, data.display_name)
		Sfx.play_3d(hero, "dart_hit", end, -2.0)
