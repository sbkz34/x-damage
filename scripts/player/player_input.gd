extends Node
## Source d'entrées du joueur (manette, écran tactile, ou clavier/souris pour tester sur PC).
## Même interface que le cerveau des bots : get_move(), is_fire_held() et appuis via hero.press().
## Les boutons tactiles appellent hero.press() directement (voir touch_controls.gd).

var hero: Node


func _unhandled_input(event: InputEvent) -> void:
	if hero.input_locked:
		return
	for action in [&"jump", &"fire", &"reload", &"ability_1", &"ability_2", &"ability_3", &"ultimate"]:
		if event.is_action_pressed(action):
			hero.press(action)
			return


func get_move() -> Vector2:
	return Vector2.ZERO if hero.input_locked else Controls.get_move()


## Garde (Gong) ou lunette (Mira) : gâchette gauche ou bouton tactile maintenus.
func is_guard_held() -> bool:
	return not hero.input_locked and (Input.is_action_pressed("alt_fire") or Controls.touch_guard)


func is_fire_held() -> bool:
	return not hero.input_locked and (Input.is_action_pressed("fire") or Controls.touch_fire)
