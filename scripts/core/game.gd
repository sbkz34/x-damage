extends Node
## État global de la session : mode choisi dans le menu principal.

const MENU_SCENE := "res://scenes/menu.tscn"
const GAME_SCENE := "res://scenes/main.tscn"

var mode := "training" ## "match" (4v4 contre des bots) ou "training" (mannequins)


func start(new_mode: String) -> void:
	mode = new_mode
	get_tree().paused = false
	get_tree().change_scene_to_file(GAME_SCENE)


func back_to_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MENU_SCENE)
