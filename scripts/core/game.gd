extends Node
## État global de la session : mode choisi dans le menu principal.

const MENU_SCENE := "res://scenes/menu.tscn"
const GAME_SCENE := "res://scenes/main.tscn"

## Dernier événement de jeu marquant, affiché par l'overlay de mesure quand une image est trop
## longue : sert à identifier ce qui provoque une saccade sur le téléphone.
var last_event := ""
var last_event_ms := 0

var player_team := 0
var player_hero := "zip" ## fiche choisie à l'écran de sélection (heroes/<nom>.tres)
var mode := "training" ## "match" (4v4 contre des bots) ou "training" (mannequins)
var force_intro := false ## « Revoir l'intro » depuis le menu, même si elle est désactivée au lancement
var match_mode := "point" ## pour une partie : "point" (Point de contrôle) ou "convoy" (Convoi)


func start(new_mode: String) -> void:
	mode = new_mode
	Music.stop(0.6)
	get_tree().paused = false
	get_tree().change_scene_to_file(GAME_SCENE)


func back_to_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MENU_SCENE)


func mark(event: String) -> void:
	last_event = event
	last_event_ms = Time.get_ticks_msec()
