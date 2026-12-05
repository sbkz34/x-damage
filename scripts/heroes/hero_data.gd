class_name HeroData
extends Resource
## Fiche d'un héros : ajouter un héros = créer une fiche .tres et ses assets, sans toucher au moteur.

enum Role { TANK, DPS, SUPPORT }

@export var display_name := ""
@export var role: Role = Role.DPS
@export var color := Color(1, 0.8, 0)
@export var max_hp := 250
@export var frontal_armor := 0.0 ## réduction des dégâts reçus de face (0,2 = -20 %)
@export var overheal_max := 0 ## soin en trop converti en bouclier (jusqu'à cette valeur)
@export var kill_heal := 0 ## PV rendus à chaque élimination (passif)
@export var steady := false ## passif « pied marin » : insensible aux projections et aux ralentissements
@export var description := "" ## résumé affiché à l'écran de choix
@export var passive := "" ## passif, en une ligne
@export_group("Gabarit")
@export var body_radius := 0.4
@export var body_height := 1.8
@export var head_radius := 0.24 ## rayon de la zone « tête » (multiplié par l'échelle du modèle)
@export var camera_height := 1.55
@export var camera_distance := 3.2
@export var model_scale := 1.0
@export_group("Déplacement")
@export var move_speed := 6.0
@export var jump_velocity := 7.2
@export var air_jumps := 0 ## sauts supplémentaires en l'air (passif « double saut » = 1)
@export var air_jump_velocity := 6.5
@export_group("Garde")
## Garde maintenue (gâchette gauche) : réduit les dégâts reçus, les dégâts parés deviennent du bouclier.
@export var guard := false
@export var guard_name := "Parade"
@export var guard_duration := 2.0 ## durée maximale de la garde (s)
@export var guard_block := 0.75 ## part des dégâts parés
@export var guard_cooldown := 3.0 ## recharge après la garde (s)
@export var guard_shield_ratio := 1.0 ## bouclier gagné par point de dégât paré
@export var guard_shield_max := 150.0 ## bouclier maximal gagné par garde
@export var guard_speed := 0.55 ## vitesse de déplacement en garde
@export var guard_riposte_time := 2.0 ## après une garde qui a paré un coup : durée de la riposte (s)
@export var guard_riposte_rate := 1.5 ## cadence de frappe multipliée pendant la riposte
@export_group("Lunette")
## Visée à la lunette (gâchette gauche maintenue) : zoom, dégâts de l'arme augmentés, déplacement ralenti.
@export var scope_fov := 0.0 ## champ de vision en visée (0 = pas de lunette)
@export var scope_damage_mult := 1.5
@export var scope_speed := 0.6
@export_group("Kit")
@export var weapon: WeaponData
@export var ability_1: AbilityData
@export var ability_2: AbilityData
@export var ability_3: AbilityData ## facultative : clic du stick droit (R3) / touche F
@export var ultimate: AbilityData
@export var ult_cost := 1000.0 ## points à accumuler : 1 point par dégât infligé
@export var ult_passive_rate := 5.0 ## points gagnés par seconde
@export_group("Visuel")
@export var model_scene: PackedScene ## modèle 3D (vide = capsule de prototypage)
@export var outfit_script: Script ## accessoires du héros (fonction statique build(model))
@export var ult_fx := "stars" ## effet visible sur le héros pendant son ultime (voir ult_fx.gd) : speed, embers, fizz, flames, bubbles, water, stars
@export var model_lift := 0.0 ## décalage vertical du modèle (ex. rollers)
