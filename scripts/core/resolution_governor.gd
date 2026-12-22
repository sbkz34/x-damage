extends Node
## Résolution dynamique : si la carte graphique ne tient pas la cadence demandée, la résolution de la
## scène 3D baisse par crans de 10 % (l'interface reste nette) ; elle remonte quand il y a de la marge.
## Chaque changement coûte une image : au plus un toutes les 3 s en baisse, 12 s en hausse.

const MIN_SCALE := 0.6
var _t := 0.0
var _frames := 0
var _cool := 6.0 ## on laisse passer le démarrage
var _gpu := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(delta: float) -> void:
	_t += delta
	_frames += 1
	_gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	_cool -= delta
	if _t < 1.0:
		return
	var frame := _t / _frames * 1000.0
	var gpu := _gpu / _frames
	_t = 0.0
	_frames = 0
	_gpu = 0.0
	var vp := get_viewport()
	if not Settings.dynamic_res:
		if not is_equal_approx(vp.scaling_3d_scale, Settings.render_scale):
			vp.scaling_3d_scale = Settings.render_scale
		return
	if _cool > 0.0 or get_tree().paused or DisplayServer.get_name() == "headless":
		return
	var s := step(vp.scaling_3d_scale, Settings.render_scale, 1000.0 / float(Settings.fps_cap if Settings.fps_cap > 0 else 120), frame, gpu)
	if not is_equal_approx(s, vp.scaling_3d_scale):
		_cool = 3.0 if s < vp.scaling_3d_scale else 12.0
		vp.scaling_3d_scale = s


## Prochaine échelle. budget, frame, gpu en ms. Ne baisse que si le GPU est en cause.
static func step(scale: float, top: float, budget: float, frame: float, gpu: float) -> float:
	if frame > budget * 1.08 and gpu > budget * 0.8:
		return maxf(MIN_SCALE, scale - 0.1)
	if scale < top and gpu < budget * 0.62:
		return minf(top, scale + 0.1)
	return scale
