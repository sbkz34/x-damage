extends RefCounted
## Zone « tête » : une sphère. Un tir compte comme tir à la tête si sa trajectoire (droite passant par le
## point d'impact, dans la direction du tir) traverse cette sphère. Le point d'impact est sur la capsule
## de collision (plus large que le modèle), d'où le test sur la trajectoire plutôt que sur le point seul.


static func line_hits(at: Vector3, dir: Vector3, center: Vector3, radius: float) -> bool:
	if dir.length_squared() < 0.0001:
		return at.distance_to(center) < radius
	dir = dir.normalized()
	var t := (center - at).dot(dir)
	if t < -0.9 or t > 0.9:
		return false # la tête n'est pas à l'endroit de l'impact (tir qui touche plus loin sur le corps)
	return center.distance_to(at + dir * t) < radius
