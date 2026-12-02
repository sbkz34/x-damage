extends "res://scripts/abilities/ability.gd"
## Déploie un mur destructible 2 m devant le héros, face à la visée.

const BarrierWall := preload("res://scripts/world/barrier_wall.gd")


func _on_activate() -> void:
	var wall := BarrierWall.new()
	wall.team = hero.team
	wall.max_hp = data.hp
	wall.hp = data.hp
	wall.lifetime = data.duration
	wall.size = Vector3(data.width, data.height, 0.35)
	var forward: Vector3 = hero.forward_flat()
	wall.position = hero.global_position + forward * 2.0
	wall.rotation.y = atan2(-forward.x, -forward.z)
	hero.get_parent().add_child(wall)
