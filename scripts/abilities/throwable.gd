extends "res://scripts/abilities/ability.gd"
## Lance un objet qui explose après un délai (Colis piégé).

const Parcel := preload("res://scripts/abilities/parcel.gd")


func _on_activate() -> void:
	var parcel := Parcel.new()
	parcel.data = data
	parcel.thrower = hero
	var aim: Vector3 = hero.rig.aim_direction() if hero.rig else hero.forward_flat()
	parcel.velocity = aim * data.throw_speed + Vector3.UP * data.throw_up
	parcel.set_meta("spawn_position", hero.global_position + Vector3.UP * 1.4 + hero.forward_flat() * 0.6)
	hero.get_parent().add_child(parcel)
