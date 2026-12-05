class_name WeaponData
extends Resource
## Arme principale d'un héros.

enum Kind { HITSCAN, PROJECTILE, MELEE }

@export var display_name := ""
@export_multiline var description := "" ## texte affiché à l'écran de choix des héros
@export var kind: Kind = Kind.HITSCAN
@export var damage := 20
@export var fire_interval := 0.1 ## secondes entre deux tirs
@export var magazine := 30
@export var reload_time := 1.4
@export var spread_deg := 0.0 ## demi-angle de dispersion
@export var combo_finisher := 0.0 ## corps à corps : 3e coup d'un enchaînement (gauche, droite, crochet) × ce multiplicateur (0 = pas d'enchaînement)
@export var lunge := 0.0 ## corps à corps : petit bond vers l'avant à chaque coup (m/s)
@export var headshot_mult := 1.0 ## dégâts multipliés quand le tir passe par la tête (1 = pas de tir à la tête)
@export var pellets := 1 ## plombs par tir (tromblon) : chacun touche avec la dispersion et inflige `damage`
@export var max_range := 150.0 ## portée (pour le corps à corps : allonge du coup)
@export var melee_arc_deg := 50.0 ## corps à corps : demi-angle du cône frappé devant soi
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
@export var hit_slow := 0.0 ## ralentissement infligé à l'ennemi touché (0,2 = -20 %)
@export var hit_slow_time := 1.0
@export_group("Sons")
@export var shot_sound := "nail_shot" ## nom dans assets/sfx (sans _N.ogg)
@export var shot_volume_db := -4.0
@export var impact_sound := "" ## son à l'impact d'un projectile (vide = aucun)
@export var impact_volume_db := -2.0
