extends Node
## Source d'entrées du joueur (manette, ou clavier/souris pour tester sur PC).
## Même interface que le cerveau des bots : get_move(), is_fire_held() et appuis via hero.press().

var hero: Node


func _unhandled_input(event: InputEvent) -> void:
	for action in [&"jump", &"fire", &"reload", &"ability_1", &"ability_2", &"ultimate"]:
		if event.is_action_pressed(action):
			hero.press(action)
			return


func get_move() -> Vector2:
	return Controls.get_move()


func is_fire_held() -> bool:
	return Input.is_action_pressed("fire")
