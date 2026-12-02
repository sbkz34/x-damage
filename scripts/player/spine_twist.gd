extends SkeletonModifier3D
## Tourne le buste autour de l'axe vertical, réparti sur deux os de la colonne.
## Sert à garder le haut du corps face à la visée quand les jambes suivent la direction du déplacement.

var yaw := 0.0 ## radians, sens trigonométrique vu du dessus
var _bones: PackedInt32Array = []


func _ready() -> void:
	var skeleton := get_skeleton()
	for bone_name in ["spine_01", "spine_02"]:
		var i := skeleton.find_bone(bone_name)
		if i >= 0:
			_bones.append(i)


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _bones.is_empty() or absf(yaw) < 0.001:
		return
	var step := Basis(Vector3.UP, yaw / _bones.size())
	for bone in _bones:
		var parent := skeleton.get_bone_parent(bone)
		var parent_global := skeleton.get_bone_global_pose(parent) if parent >= 0 else Transform3D()
		var global := skeleton.get_bone_global_pose(bone)
		var twisted := step * global.basis
		skeleton.set_bone_pose_rotation(bone, (parent_global.basis.inverse() * twisted).get_rotation_quaternion())
