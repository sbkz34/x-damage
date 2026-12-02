class_name WeaponData
extends Resource
## Arme principale d'un héros.

enum Kind { HITSCAN, PROJECTILE }

@export var display_name := ""
@export var kind: Kind = Kind.HITSCAN
@export var damage := 20
@export var fire_interval := 0.1 ## secondes entre deux tirs
@export var magazine := 30
@export var reload_time := 1.4
@export var spread_deg := 0.0 ## demi-angle de dispersion
@export var max_range := 150.0
@export_group("Projectile")
@export var projectile_speed := 100.0
@export var projectile_gravity := 0.0
@export var projectile_lifetime := 1.5
