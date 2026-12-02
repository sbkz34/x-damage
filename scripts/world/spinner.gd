extends Node
## Fait tourner un nœud du décor (toit du manège, grande roue). Purement visuel : aucune collision ne bouge.
## Pour la grande roue, garde aussi les nacelles à l'endroit (MultiMesh : un seul appel de dessin).

var target: Node3D
var axis := Vector3.UP ## axe local de rotation
var speed := 0.3 ## rad/s
var cabins: MultiMeshInstance3D ## optionnel : nacelles accrochées à la roue
var cabin_radius := 0.0
var cabin_drop := 1.4 ## distance entre le point d'accroche et le centre de la nacelle

var _angle := 0.0


func _process(delta: float) -> void:
	_angle = wrapf(_angle + speed * delta, 0.0, TAU)
	target.transform.basis = Basis(axis, _angle)
	if cabins:
		var mm := cabins.multimesh
		for i in mm.instance_count:
			var a := _angle + TAU * i / mm.instance_count
			var hook := Basis(axis, a) * Vector3(0, cabin_radius, 0)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, target.position + hook - Vector3(0, cabin_drop, 0)))
