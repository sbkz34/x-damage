extends "res://scripts/abilities/ability.gd"
## Grappin (Bosco) : lance une ancre au bout d'une chaîne vers le réticule. Le premier ennemi touché
## est blessé, étourdi un instant et tiré jusque devant le héros. L'ancre s'arrête sur le décor.
## data : speed (vitesse de l'ancre), radius (portée), damage, stun.
## Le héros garde le contrôle de ses déplacements pendant le lancer.

const Teams := preload("res://scripts/core/teams.gd")
const Sfx := preload("res://scripts/core/sfx.gd")
const Palette := preload("res://scripts/core/palette.gd")
const HIT_RADIUS := 0.9 ## largeur (rayon) de la zone balayée par l'ancre

enum State { IDLE, OUT, BACK }

var _state := State.IDLE
var _pos := Vector3.ZERO
var _dir := Vector3.ZERO
var _travelled := 0.0
var _caught: Node3D = null
var _head: Node3D
var _chain: MeshInstance3D


func _on_activate() -> void:
	_pos = hero.muzzle_position()
	var aim_from: Vector3 = hero.rig.aim_origin() if hero.rig else _pos
	var aim_dir: Vector3 = hero.rig.aim_direction() if hero.rig else hero.forward_flat()
	# Vise ce qu'il y a sous le réticule (comme les projectiles)
	var q := PhysicsRayQueryParameters3D.create(aim_from, aim_from + aim_dir * (data.radius + 4.0))
	q.collision_mask = 1 | 2 | 4
	q.exclude = [hero.get_rid()]
	var hit: Dictionary = hero.get_world_3d().direct_space_state.intersect_ray(q)
	var target: Vector3 = hit.position if not hit.is_empty() else aim_from + aim_dir * (data.radius + 4.0)
	_dir = (target - _pos).normalized()
	if _dir.dot(aim_dir) < 0.5:
		_dir = aim_dir
	_travelled = 0.0
	_caught = null
	_state = State.OUT
	_make_visual()


func is_active() -> bool:
	return _state != State.IDLE


func overrides_movement() -> bool:
	return false


func cancel() -> void:
	_state = State.IDLE
	_free_visual()


## Mise à jour à chaque pas de physique (via tick : le grappin ne pilote pas le déplacement du héros).
func tick(delta: float) -> void:
	super.tick(delta)
	if _state == State.IDLE:
		return
	if not hero.alive:
		cancel()
		return
	var hand: Vector3 = hero.muzzle_position()
	if _state == State.OUT:
		var step: float = data.speed * delta
		var next := _pos + _dir * step
		# Décor : l'ancre s'y plante et revient
		var q := PhysicsRayQueryParameters3D.create(_pos, next)
		q.collision_mask = 1 | 4
		q.exclude = [hero.get_rid()]
		var wall: Dictionary = hero.get_world_3d().direct_space_state.intersect_ray(q)
		var victim := _sweep(_pos, next)
		if victim:
			_catch(victim)
		elif not wall.is_empty():
			_pos = wall.position
			_state = State.BACK
			Sfx.play_3d(hero, "brick_impact", _pos, -6.0)
		else:
			_pos = next
			_travelled += step
			if _travelled >= data.radius:
				_state = State.BACK
	else:
		if _caught and is_instance_valid(_caught) and _caught.alive and _caught.is_pulled():
			_pos = _caught.aim_point()
		else:
			_caught = null
			_pos = _pos.move_toward(hand, data.speed * 1.3 * delta)
		if _pos.distance_to(hand) < 1.2 or (_caught == null and _pos.distance_to(hand) < 0.5):
			cancel()
			return
		if _caught and not _caught.is_pulled():
			cancel()
			return
	_update_visual(hand)


## Premier ennemi touchable dont le centre est à moins de HIT_RADIUS du segment parcouru.
func _sweep(a: Vector3, b: Vector3) -> Node3D:
	var best: Node3D = null
	var best_t := INF
	var ab := b - a
	var len2 := maxf(ab.length_squared(), 0.0001)
	for node in hero.get_tree().get_nodes_in_group("damageable"):
		if not node.is_targetable() or not Teams.are_enemies(hero, node):
			continue
		var p: Vector3 = node.aim_point()
		var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
		if (a + ab * t).distance_to(p) <= HIT_RADIUS and t < best_t:
			best_t = t
			best = node
	return best


func _catch(victim: Node3D) -> void:
	_pos = victim.aim_point()
	hero.deal_damage(victim, data.damage, _pos, false, data.display_name)
	Sfx.play_3d(hero, "punch_hit", _pos, -2.0)
	_state = State.BACK
	if victim.has_method("pull_to") and not victim.data.steady:
		# Tiré jusque devant le héros, puis étourdi un instant
		var front: Vector3 = hero.global_position + hero.forward_flat() * 2.2
		front.y = victim.global_position.y
		victim.pull_to(front, 0.9)
		# L'étourdissement commence à l'arrivée (il s'écoule aussi pendant le trajet)
		victim.apply_stun(data.stun + victim.global_position.distance_to(front) / victim.PULL_SPEED)
		_caught = victim
	elif victim.has_method("apply_stun"):
		victim.apply_stun(data.stun)


# ---------------------------------------------------------------- visuel : ancre et chaîne
func _make_visual() -> void:
	_free_visual()
	_head = Node3D.new()
	var mat := Palette.toon(Color(0.32, 0.34, 0.4))
	var shank := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.12, 0.12, 0.7)
	shank.mesh = box
	shank.material_override = mat
	_head.add_child(shank)
	var arms := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.26
	torus.outer_radius = 0.36
	torus.rings = 12
	torus.ring_segments = 6
	arms.mesh = torus
	arms.material_override = mat
	arms.rotation = Vector3(0, 0, PI / 2)
	arms.position = Vector3(0, 0, -0.25)
	_head.add_child(arms)
	_chain = MeshInstance3D.new()
	var link := BoxMesh.new()
	link.size = Vector3(0.05, 0.05, 1.0)
	_chain.mesh = link
	_chain.material_override = Palette.toon(Color(0.55, 0.58, 0.64))
	_chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var parent: Node = hero.get_parent()
	parent.add_child(_head)
	parent.add_child(_chain)


func _update_visual(hand: Vector3) -> void:
	if _head == null:
		return
	var span := _pos - hand
	var flat := span.normalized() if span.length() > 0.01 else _dir
	var up := Vector3.UP if absf(flat.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	_head.global_transform = Transform3D(Basis.looking_at(flat, up), _pos)
	var mid := (hand + _pos) * 0.5
	_chain.global_transform = Transform3D(Basis.looking_at(flat, up) * Basis.from_scale(Vector3(1, 1, maxf(span.length(), 0.01))), mid)


func _free_visual() -> void:
	if _head and is_instance_valid(_head):
		_head.queue_free()
	if _chain and is_instance_valid(_chain):
		_chain.queue_free()
	_head = null
	_chain = null
