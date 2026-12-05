extends ColorRect
## Alerte PV bas du joueur (couche du HUD, sous les autres éléments) :
## - bords d'écran rouges, de plus en plus marqués sous 35 % des PV ;
## - sous 25 % : battement de cœur (de plus en plus rapide) qui fait pulser les bords ;
## - le son du jeu s'étouffe (filtre passe-bas du bus « Monde », voir AudioMix) ;
## - à chaque coup reçu, un court flash rouge sur les bords, quels que soient les PV.
## Tout s'efface en douceur dès qu'on est soigné. Désactivable : Options > Alerte PV bas.

const Sfx := preload("res://scripts/core/sfx.gd")

const LOW := 0.35 ## seuil d'apparition (part des PV max)
const HEART := 0.25 ## seuil du battement de cœur
const WORST := 0.08 ## effet maximal en dessous

const SHADER := """
shader_type canvas_item;
uniform float intensity = 0.0;
uniform vec4 tint : source_color = vec4(0.82, 0.0, 0.06, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p * vec2(0.9, 1.0));
	float edge = smoothstep(0.66, 1.36, d);
	COLOR = vec4(tint.rgb, clamp(edge * intensity * 1.8, 0.0, 0.8));
}
"""

var hero: Node
var _level := 0.0 ## niveau lissé de l'alerte (0 à 1)
var _flash := 0.0
var _pulse := 0.0
var _beat_left := 0.0
var _heart: AudioStreamPlayer
var _mat: ShaderMaterial


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	material = _mat
	visible = false
	_heart = AudioStreamPlayer.new()
	_heart.stream = Sfx.stream("heartbeat", 1.0)
	AudioMix.keep_clear(_heart)
	add_child(_heart)
	set_hero(hero)


func set_hero(h: Node) -> void:
	if hero and is_instance_valid(hero) and hero.damaged.is_connected(_on_damaged):
		hero.damaged.disconnect(_on_damaged)
	hero = h
	if hero:
		hero.damaged.connect(_on_damaged)


func _on_damaged(amount: int, _attacker: Node) -> void:
	if not Settings.low_health_fx:
		return
	_flash = clampf(_flash + 0.12 + 2.0 * amount / float(hero.data.max_hp), 0.0, 0.55)


## Part des PV restants (1 si pas de héros ou mort : pas d'alerte pendant l'écran de mort).
func _ratio() -> float:
	if hero == null or not is_instance_valid(hero) or not hero.alive:
		return 1.0
	return float(hero.hp) / hero.data.max_hp


func _process(delta: float) -> void:
	var enabled: bool = Settings.low_health_fx
	var ratio := _ratio() if enabled else 1.0
	var target := 0.0
	if ratio < LOW:
		target = lerpf(0.5, 1.0, clampf(inverse_lerp(LOW, WORST, ratio), 0.0, 1.0))
	# Monte vite (on vient de se faire toucher), redescend doucement (soin)
	_level = move_toward(_level, target, delta * (3.0 if target > _level else 1.2))
	_flash = move_toward(_flash, 0.0, delta * 2.2)
	if not enabled:
		_flash = 0.0
	# Battement de cœur : plus rapide et plus fort quand les PV baissent
	if ratio < HEART:
		var k := clampf(inverse_lerp(HEART, WORST, ratio), 0.0, 1.0)
		_beat_left -= delta
		if _beat_left <= 0.0:
			_beat_left = lerpf(1.0, 0.62, k)
			_heart.volume_db = lerpf(-12.0, -3.0, k)
			_heart.play()
			_pulse = 1.0
	else:
		_beat_left = 0.0
	_pulse = maxf(0.0, _pulse - delta * 3.2)
	var intensity := _level * 0.5 + _pulse * 0.12 * _level + _flash
	visible = intensity > 0.004
	_mat.set_shader_parameter("intensity", intensity)
	AudioMix.set_muffle(_level * 0.85)


func _exit_tree() -> void:
	AudioMix.set_muffle(0.0)
