extends RefCounted
## Aide à la visée manette, façon console (Marvel Rivals, Overwatch) :
## - ralentissement : la visée ralentit quand le réticule passe sur ou près d'une cible ;
## - assistance rotationnelle : la caméra suit en partie le mouvement relatif de la cible,
##   seulement si le joueur bouge ou vise (jamais toute seule).
## Tout est calculé dans la même image que la lecture du stick : aucun retard ajouté.
## Les cibles sont les nœuds du groupe « aim_targets » qui exposent is_targetable() et aim_point().

const Teams := preload("res://scripts/core/teams.gd")

const RANGE := 40.0
const ASSIST_RADIUS := 1.1 ## rayon (m) autour du centre de la cible dans lequel l'aide agit
const MAX_CONE := 0.21 ## 12° au maximum, même de très près
const MIN_CONE := 0.035 ## 2° au minimum, même de très loin
## Par niveau (désactivée, faible, moyenne, forte)
const SLOWDOWN := [0.0, 0.25, 0.4, 0.55]
const ROTATION := [0.0, 0.25, 0.45, 0.65]

var target: Node3D = null
var _prev_yaw := 0.0
var _prev_pitch := 0.0


## Modifie l'entrée du stick de visée (ralentissement) et renvoie la correction rotationnelle
## (Vector2(yaw, pitch) en radians) à ajouter à la caméra pour cette image.
func process(cam: Camera3D, owner_hero: Node, look: Vector2, move: Vector2, level: int) -> Dictionary:
	var result := {look = look, yaw = 0.0, pitch = 0.0}
	level = clampi(level, 0, SLOWDOWN.size() - 1)
	if level == 0:
		target = null
		return result

	var best := _find_target(cam, owner_hero)
	if best.is_empty():
		target = null
		return result

	var node: Node3D = best.node
	var to_target: Vector3 = best.dir
	var yaw_t := atan2(-to_target.x, -to_target.z)
	var pitch_t := atan2(to_target.y, Vector2(to_target.x, to_target.z).length())

	# Ralentissement, plus fort au centre de la cible.
	var proximity := 1.0 - clampf(best.angle / best.cone, 0.0, 1.0)
	result.look = look * (1.0 - SLOWDOWN[level] * proximity)

	# Assistance rotationnelle : suit le déplacement angulaire de la même cible d'une image
	# à l'autre, uniquement quand le joueur agit (stick de visée ou de déplacement).
	var acting := look.length() > 0.05 or move.length() > 0.2
	if node == target and acting:
		result.yaw = wrapf(yaw_t - _prev_yaw, -PI, PI) * ROTATION[level]
		result.pitch = (pitch_t - _prev_pitch) * ROTATION[level]
	target = node
	_prev_yaw = yaw_t
	_prev_pitch = pitch_t
	return result


func _find_target(cam: Camera3D, owner_hero: Node) -> Dictionary:
	var origin := cam.global_position
	var forward := -cam.global_basis.z
	var space := cam.get_world_3d().direct_space_state
	var best := {}
	var best_score := INF
	for node in cam.get_tree().get_nodes_in_group("aim_targets"):
		if not node.is_targetable() or node == owner_hero:
			continue
		if not Teams.are_enemies(owner_hero, node) and not _healable(owner_hero, node):
			continue
		var point: Vector3 = node.aim_point()
		var to_target := point - origin
		var dist := to_target.length()
		if dist > RANGE or dist < 0.5:
			continue
		var dir := to_target / dist
		var angle := forward.angle_to(dir)
		var cone := clampf(atan(ASSIST_RADIUS / dist), MIN_CONE, MAX_CONE)
		if angle > cone:
			continue
		var score := angle / cone
		if score >= best_score:
			continue
		# Pas d'aide à travers les murs.
		var query := PhysicsRayQueryParameters3D.create(origin, point)
		if owner_hero:
			query.exclude = [owner_hero.get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty() and hit.collider != node:
			continue
		best_score = score
		best = {node = node, dir = dir, angle = angle, cone = cone}
	return best


## Un soigneur (arme qui soigne) est aussi aidé pour viser ses alliés blessés.
static func _healable(owner_hero: Node, node: Node) -> bool:
	if owner_hero == null or owner_hero.get("weapon") == null or owner_hero.weapon.data.heal <= 0:
		return false
	return node.get("hp") != null and node.hp < node.data.max_hp
