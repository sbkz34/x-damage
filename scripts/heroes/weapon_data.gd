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
@export var projectile_size := 0.45 ## longueur (m) du projectile affiché
@export var projectile_color := Color(1.0, 0.95, 0.7)
@export_group("Effets")
@export var splash_radius := 0.0 ## dégâts de zone autour de l'impact (0 = aucun)
@export var splash_ratio := 0.5 ## dégâts de zone au centre (part des dégâts directs)
@export var heal := 0 ## > 0 : les projectiles soignent les alliés touchés
@export_group("Sons")
@export var shot_sound := "nail_shot" ## nom dans assets/sfx (sans _N.ogg)
@export var shot_volume_db := -4.0
@export var impact_sound := "" ## son à l'impact d'un projectile (vide = aucun)
@export var impact_volume_db := -2.0
