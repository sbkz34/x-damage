class_name AbilityData
extends Resource
## Aptitude construite à partir d'une brique générique. Chaque brique lit les champs qui la concernent.

enum Kind {
	DASH, ## dash dans la direction du stick (speed, duration)
	THROWABLE, ## objet lancé qui explose après un délai (throw_*, fuse, radius, damage, min_damage_ratio)
	MULTI_DASH, ## série de dashes qui blessent les ennemis traversés (count, speed, duration, gap, damage, radius)
	BARRIER, ## mur destructible devant le héros (hp, width, height, duration)
	CHARGE, ## charge vers l'avant qui blesse et repousse (speed, duration, damage, radius, knockback, stun)
	LEAP_SLAM, ## bond vers l'endroit visé puis impact au sol (radius, damage, knockback, stun)
	ZONE, ## zone au sol : soin pour les alliés et/ou ralentissement des ennemis (radius, heal, slow, zone_duration)
	BUFF, ## renforcement temporaire du héros (duration, speed_mult, damage_mult, infinite_ammo, lifesteal)
	SHIELD_ALLY, ## bouclier sur l'allié visé, sinon sur soi (bonus_shield, bonus_shield_hold, radius = portée)
	HOOK, ## grappin : tire le premier ennemi touché devant le héros (speed, radius = portée, damage, stun)
	WAVE, ## vague qui avance en ligne droite, blesse, emporte et ralentit (speed, radius = distance, width, height, damage, knockback, slow, duration)
	MARK, ## fléchette : repère l'ennemi visé (visible à travers les murs, +15 % de dégâts reçus) (radius = portée, duration, damage)
	SPRING, ## ressort : bond vertical, garde le contrôle en l'air (speed = vitesse verticale)
}

@export var display_name := ""
@export_multiline var description := "" ## texte affiché à l'écran de choix des héros
@export var icon := "" ## pictogramme du HUD : dash, parcel, ult, wall, charge, slam, can, gas, fountain, hook, storm, wave…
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
@export var explode_on_impact := false ## explose au premier contact au lieu de se coller
@export var charge_time := 0.0 ## temps de charge avant le tir (s) ; 0 = lancer immédiat. Tir tendu si throw_gravity = 0
@export var object_color := Color(0.78, 0.52, 0.28) ## couleur de l'objet lancé
@export_group("Soin et contrôle")
@export var heal := 0 ## soin (instantané) ou soin par seconde (zone)
@export var slow := 0.0 ## ralentissement des ennemis (0,4 = -40 %)
@export var stun := 0.0 ## étourdissement (s)
@export var knockback := 0.0 ## vitesse de projection (m/s)
@export var zone_duration := 0.0 ## durée de la zone (s) ; 0 = pas de zone
@export var placed_on_self := false ## la zone apparaît aux pieds du héros au lieu d'être lancée
@export var shield_rate := 0.0 ## zone : bouclier gagné par seconde par les alliés (plafonné à bonus_shield)
@export var dome := false ## zone affichée comme un dôme (bulle) au lieu d'un disque
@export_group("Renforcement")
@export var speed_mult := 1.0 ## vitesse de déplacement pendant le renforcement
@export var damage_mult := 1.0 ## dégâts infligés pendant le renforcement
@export var infinite_ammo := false ## munitions illimitées pendant le renforcement
@export var lifesteal := 0.0 ## part des dégâts infligés rendue en PV pendant le renforcement
@export var restore_hp := false ## à l'activation : PV remis au maximum
@export var bonus_shield := 0 ## à l'activation : PV supplémentaires (bouclier temporaire)
@export var bonus_shield_hold := 6.0 ## durée avant que ce bouclier commence à s'épuiser (s)
@export var homing_deg := 0.0 ## charge : se dirige vers l'ennemi le plus proche du réticule dans ce cône (0 = tout droit)
@export var knock_up := 4.0 ## charge : projection vers le haut
@export var reveal := false ## à l'activation : tous les ennemis sont repérés pendant `duration`
@export_group("Sons")
@export var sound := "" ## à l'activation (nom dans assets/sfx)
@export var impact_sound := "" ## explosion / impact au sol / zone
@export_group("Mur")
@export var hp := 0
@export var width := 4.0
@export var height := 2.5
