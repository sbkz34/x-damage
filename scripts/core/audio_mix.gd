extends Node
## Mixage du jeu (autoload « AudioMix »). Deux bus en plus du principal :
## - « Monde » : tous les sons du jeu (armes, impacts, pas, voix des héros…). Il porte un filtre
##   passe-bas qui étouffe le son quand le joueur est à bout de PV (set_muffle) ;
## - « Clair » : ce qui doit rester net (musique, annonces, battement de cœur, interface).
## Tout lecteur audio créé sur le bus principal passe automatiquement sur « Monde » ; ceux qui
## doivent rester nets se déclarent avec keep_clear(lecteur).

const WORLD := &"Monde"
const CLEAR := &"Clair"
const OPEN_HZ := 20000.0
const MUFFLED_HZ := 900.0

var _world_idx := -1
var _filter: AudioEffectLowPassFilter
var _muffle := 0.0


func _ready() -> void:
	_world_idx = _add_bus(WORLD)
	_add_bus(CLEAR)
	_filter = AudioEffectLowPassFilter.new()
	_filter.cutoff_hz = OPEN_HZ
	_filter.resonance = 0.6
	AudioServer.add_bus_effect(_world_idx, _filter)
	AudioServer.set_bus_effect_enabled(_world_idx, 0, false)
	get_tree().node_added.connect(_on_node_added)
	Settings.changed.connect(_apply_volume)
	_apply_volume()


func _add_bus(bus_name: StringName) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		return idx
	AudioServer.add_bus()
	idx = AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, &"Master")
	return idx


func _on_node_added(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer3D or node is AudioStreamPlayer2D:
		if node.bus == &"Master" and not node.has_meta("clear"):
			node.bus = WORLD


## Le lecteur reste net (pas d'étouffement).
func keep_clear(player: Node) -> void:
	player.set_meta("clear", true)
	player.bus = CLEAR


## Étouffement des sons du monde : 0 = normal, 1 = très étouffé (filtre grave et volume un peu plus bas).
func set_muffle(amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	if is_equal_approx(amount, _muffle):
		return
	_muffle = amount
	var on := amount > 0.001
	AudioServer.set_bus_effect_enabled(_world_idx, 0, on)
	# Courbe exponentielle : la coupure descend vite au début, comme une oreille qui se ferme
	_filter.cutoff_hz = OPEN_HZ * pow(MUFFLED_HZ / OPEN_HZ, amount)
	_apply_volume()


## Volume du bus Monde : réglage « Volume des effets », un peu plus bas quand le son est étouffé.
func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(_world_idx, linear_to_db(maxf(Settings.sfx_volume, 0.0001)) - 4.0 * _muffle)


func muffle() -> float:
	return _muffle
