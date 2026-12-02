class_name HeroData
extends Resource
## Fiche d'un héros : ajouter un héros = créer une fiche .tres et ses assets, sans toucher au moteur.

enum Role { TANK, DPS, SUPPORT }

@export var display_name := ""
@export var role: Role = Role.DPS
@export var color := Color(1, 0.8, 0)
@export var max_hp := 250
@export_group("Déplacement")
@export var move_speed := 6.0
@export var jump_velocity := 7.2
@export var air_jumps := 0 ## sauts supplémentaires en l'air (passif « double saut » = 1)
@export var air_jump_velocity := 6.5
@export_group("Kit")
@export var weapon: WeaponData
@export var ability_1: AbilityData
@export var ability_2: AbilityData
@export var ultimate: AbilityData
@export var ult_cost := 1000.0 ## points à accumuler : 1 point par dégât infligé
@export var ult_passive_rate := 5.0 ## points gagnés par seconde
@export_group("Visuel")
@export var model_scene: PackedScene ## modèle 3D (vide = capsule de prototypage)
@export var outfit_script: Script ## accessoires du héros (fonction statique build(model))
@export var model_lift := 0.0 ## décalage vertical du modèle (ex. rollers)
