extends CanvasLayer
## Changement de héros en cours de partie : pendant le compte à rebours, mort, ou dans sa base
## (à l'entraînement : à tout moment). Croix haut / H, ou bouton tactile « Changer de héros ».
## Vivant : le changement est immédiat ; mort : il s'applique à la réapparition.

const HeroSelect := preload("res://scripts/ui/hero_select.gd")

var hero: Node
var mode: Node ## null à l'entraînement

var _select: Control = null


func _ready() -> void:
	layer = 45


func can_change() -> bool:
	if _select != null:
		return false
	if mode == null:
		return true
	return mode.can_change_hero(hero)


func is_open() -> bool:
	return _select != null


func _unhandled_input(event: InputEvent) -> void:
	if _select == null and event.is_action_pressed("hero_change") and can_change():
		get_viewport().set_input_as_handled()
		open()


func _process(_delta: float) -> void:
	# Fin de partie pendant le choix : on referme.
	if _select and mode and mode.phase == mode.Phase.MATCH_END:
		close()


func open() -> void:
	if not can_change():
		return
	hero.input_locked = true
	Controls.touch_fire = false
	Controls.touch_move = Vector2.ZERO
	_select = HeroSelect.new()
	_select.in_game = true
	add_child(_select)
	_select.chosen.connect(_on_chosen)
	_select.cancelled.connect(close)


func close() -> void:
	if _select:
		_select.queue_free()
		_select = null
	hero.input_locked = false


func _on_chosen(hero_id: String) -> void:
	var d: HeroData = load("res://heroes/%s.tres" % hero_id)
	Game.player_hero = hero_id
	if hero.alive:
		hero.pending_data = null
		hero.change_hero(d)
	else:
		hero.pending_data = null if d == hero.data else d
	close()
