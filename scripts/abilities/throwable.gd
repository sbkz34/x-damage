extends "res://scripts/abilities/ability.gd"
## Lance un objet qui explose : après un délai (Colis piégé) ou à l'impact (Canette pétillante,
## Gaz collant). L'explosion blesse les ennemis, soigne les alliés et/ou crée une zone.

const Parcel := preload("res://scripts/abilities/parcel.gd")


func _on_activate() -> void:
	throw_object(data, hero)


static func throw_object(d: AbilityData, thrower: Node) -> void:
	var parcel := Parcel.new()
	parcel.data = d
	parcel.thrower = thrower
	var aim: Vector3 = thrower.rig.aim_direction() if thrower.rig else thrower.forward_flat()
	parcel.velocity = aim * d.throw_speed + Vector3.UP * d.throw_up
	parcel.set_meta("spawn_position", thrower.global_position + Vector3.UP * (thrower.data.camera_height - 0.15)
		+ thrower.forward_flat() * 0.6)
	thrower.get_parent().add_child(parcel)
