class_name AbilityData
extends Resource
## Aptitude construite à partir d'une brique générique. Chaque brique lit les champs qui la concernent.

enum Kind {
	DASH, ## dash dans la direction du stick (speed, duration)
	THROWABLE, ## objet lancé qui explose après un délai (throw_*, fuse, radius, damage, min_damage_ratio)
	MULTI_DASH, ## série de dashes qui blessent les ennemis traversés (count, speed, duration, gap, damage, radius)
}

@export var display_name := ""
@export var kind: Kind = Kind.DASH
@export var cooldown := 5.0
@export_group("Mouvement")
@export var speed := 18.0
@export var duration := 0.16
@export var count := 1
@export var gap := 0.15
@export_group("Dégâts")
@export var damage := 0
@export var radius := 0.0
@export var min_damage_ratio := 1.0 ## dégâts au bord de la zone (part des dégâts au centre)
@export_group("Lancer")
@export var throw_speed := 15.0
@export var throw_up := 4.0
@export var throw_gravity := 18.0
@export var fuse := 1.0
