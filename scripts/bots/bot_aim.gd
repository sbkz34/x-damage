extends RefCounted
## Visée d'un bot : même interface que la caméra du joueur (yaw, pitch, aim_origin, aim_direction).

const EYE_HEIGHT := 1.55

var hero: Node3D
var yaw := 0.0
var pitch := 0.0


func _init(owner_hero: Node3D) -> void:
	hero = owner_hero


func aim_origin() -> Vector3:
	return hero.global_position + Vector3.UP * hero.data.camera_height


func aim_direction() -> Vector3:
	return Basis.from_euler(Vector3(pitch, yaw, 0.0)) * Vector3.FORWARD
