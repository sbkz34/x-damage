extends Node
## Réglages joueur (visée, performances, affichage), sauvegardés dans user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"
const SECTION := "settings"
## Exposants de la courbe de réponse du stick de visée : linéaire, expo douce, expo forte.
const CURVE_EXPONENTS := [1.0, 1.6, 2.2]
const VSYNC_MODES := [
	DisplayServer.VSYNC_DISABLED,
	DisplayServer.VSYNC_ENABLED,
	DisplayServer.VSYNC_MAILBOX,
]

# Visée manette
var sens_x_deg := 240.0 ## vitesse de rotation horizontale à fond de stick (°/s)
var sens_y_deg := 160.0 ## vitesse de rotation verticale à fond de stick (°/s)
var deadzone_look := 0.08
var deadzone_move := 0.12
var curve := 1
var invert_y := false
var cam_distance := 0.8 ## distance de la caméra, relative à celle prévue pour le héros
var cam_shoulder := 0.6 ## décalage de la caméra sur la droite (m) ; 0 = centrée derrière le héros
var fov := 80.0
var aim_assist := 2 ## 0 désactivée, 1 faible, 2 moyenne, 3 forte (manette uniquement)
var mouse_sens := 0.12 ## degrés par pixel (tests sur PC uniquement)
var bot_difficulty := 1 ## 0 facile, 1 normal, 2 difficile
var touch_controls := 0 ## 0 automatique (dès qu'on touche l'écran), 1 toujours, 2 jamais
var touch_sens := 22.0 ## visée tactile : centièmes de degré par pixel glissé
var touch_scale := 1.0 ## taille des boutons tactiles
var touch_left_fire := true ## second bouton de tir à gauche

# Performances (par défaut : réglages validés sur le Poco X8 Pro)
var fps_cap := 120 ## 0 = illimité
var vsync := 0
var render_scale := 1.0
var shadows := false

# Affichage
var hud_scale := 1.0
var show_perf := true
var latency_flash := false
# Son
var master_volume := 1.0 ## volume général
var sfx_volume := 1.0 ## volume des effets du jeu (armes, impacts, voix des héros)
var music_volume := 0.7
var intro_on_launch := true ## intro cinématique au lancement du jeu
var low_health_fx := true ## alerte PV bas : bords rouges, battement de cœur, son étouffé
var enemy_outline := 0 ## couleur du contour des ennemis : 0 rouge, 1 magenta, 2 jaune (daltonisme)

const KEYS := [
	"sens_x_deg", "sens_y_deg", "deadzone_look", "deadzone_move", "curve", "invert_y",
	"cam_distance", "cam_shoulder", "fov", "aim_assist", "mouse_sens", "bot_difficulty", "fps_cap", "vsync", "render_scale", "shadows", "hud_scale",
	"show_perf", "latency_flash", "touch_controls", "touch_sens", "touch_scale", "touch_left_fire",
	"music_volume", "intro_on_launch", "low_health_fx", "master_volume", "sfx_volume", "enemy_outline",
]


func _ready() -> void:
	load_settings()
	apply()


func curve_exponent() -> float:
	return CURVE_EXPONENTS[clampi(curve, 0, CURVE_EXPONENTS.size() - 1)]


## Valeur par défaut d'un réglage (celle du script, avant chargement du fichier).
static func default_value(key: String) -> Variant:
	var fresh: Node = load("res://scripts/core/settings.gd").new()
	var v: Variant = fresh.get(key)
	fresh.free()
	return v


func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	Engine.max_fps = fps_cap
	DisplayServer.window_set_vsync_mode(VSYNC_MODES[clampi(vsync, 0, VSYNC_MODES.size() - 1)])
	get_tree().root.scaling_3d_scale = render_scale
	changed.emit()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for key in KEYS:
		if cfg.has_section_key(SECTION, key):
			set(key, cfg.get_value(SECTION, key))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in KEYS:
		cfg.set_value(SECTION, key, get(key))
	cfg.save(PATH)
