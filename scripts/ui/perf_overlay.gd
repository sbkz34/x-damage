extends CanvasLayer
## Overlay de mesure : FPS, temps d'image, 1 % le plus lent, temps GPU/CPU.
## Comprend aussi le carré blanc du test de latence (à filmer au ralenti) : il s'allume
## dans l'image même où la touche est reçue.

const SAMPLES := 240
const REFRESH := 0.25
const FLASH_FRAMES := 3
const HITCH_MS := 40.0 ## au-delà, l'image compte comme une saccade

var _times := PackedFloat32Array()
var _index := 0
var _count := 0
var _last_usec := 0
var _refresh_t := 0.0
var _flash_frames := 0
var _panel: PanelContainer
var _label: Label
var _flash: ColorRect
var _hitches := 0
var _last_hitch := ""


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_times.resize(SAMPLES)

	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.6)
	style.set_content_margin_all(10)
	style.set_corner_radius_all(6)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.position += Vector2(-16, 16)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)

	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 18)
	_panel.add_child(_label)

	_flash = ColorRect.new()
	_flash.color = Color.WHITE
	_flash.size = Vector2(140, 140)
	_flash.position = Vector2(0, 0)
	_flash.visible = false
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)

	Controls.press_flash.connect(_on_press_flash)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_last_usec = Time.get_ticks_usec()


func _on_press_flash() -> void:
	_flash.visible = true
	_flash_frames = FLASH_FRAMES


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last_usec) / 1000.0
	_last_usec = now
	_times[_index] = ms
	_index = (_index + 1) % SAMPLES
	_count = mini(_count + 1, SAMPLES)
	if ms > HITCH_MS and _count > 30:
		_hitches += 1
		var age := Time.get_ticks_msec() - Game.last_event_ms
		var cause := Game.last_event if Game.last_event != "" and age < 500 else "cause inconnue"
		_last_hitch = "%d ms (%s)" % [roundi(ms), cause]

	if _flash_frames > 0:
		_flash_frames -= 1
	else:
		_flash.visible = false

	if Input.is_action_just_pressed("toggle_perf"):
		Settings.perf_display = (Settings.perf_display + 1) % 3
		Settings.save_settings()
	_panel.visible = Settings.perf_display > 0
	_refresh_t -= delta
	if _refresh_t <= 0.0 and _panel.visible:
		_refresh_t = REFRESH
		_refresh_text()


func _refresh_text() -> void:
	if _count == 0:
		return
	var values := _times.slice(0, _count)
	values.sort()
	var total := 0.0
	for v in values:
		total += v
	var avg := total / _count
	var p99: float = values[clampi(int(ceil(_count * 0.99)) - 1, 0, _count - 1)]
	var worst: float = values[_count - 1]
	var target := Settings.fps_cap if Settings.fps_cap > 0 else 0
	var vp := get_viewport().get_viewport_rid()
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(vp)
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	var script_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var vsync_names := ["désactivée", "activée", "mailbox"]
	var fps := 1000.0 / avg
	var lines := [
		"FPS %d  (cible %s)" % [roundi(fps), str(target) if target > 0 else "illimitée"],
		"Image %.1f ms · 1 %% bas %d FPS · max %.1f ms" % [avg, roundi(1000.0 / p99), worst],
		"GPU %.1f ms · CPU rendu %.1f ms · scripts %.1f ms" % [gpu, cpu, script_ms],
		"Écran %s Hz · physique %d Hz · rendu %d %% · VSync %s" % [
			_screen_hz(), Engine.physics_ticks_per_second,
			roundi(get_viewport().scaling_3d_scale * 100.0), vsync_names[clampi(Settings.vsync, 0, 2)]],
	]
	if Settings.perf_display == 1:
		lines = ["%d FPS · GPU %.1f ms · %d %%" % [roundi(fps), gpu, roundi(get_viewport().scaling_3d_scale * 100.0)]]
	elif _hitches > 0:
		lines.append("Saccades > %d ms : %d · dernière : %s" % [roundi(HITCH_MS), _hitches, _last_hitch])
	_label.text = "\n".join(lines)
	var goal := float(target if target > 0 else 120)
	if fps >= goal * 0.95:
		_label.modulate = Color(0.6, 1.0, 0.7)
	elif fps >= 57.0:
		_label.modulate = Color(1.0, 0.8, 0.4)
	else:
		_label.modulate = Color(1.0, 0.45, 0.45)


func _screen_hz() -> String:
	var hz := DisplayServer.screen_get_refresh_rate()
	return str(roundi(hz)) if hz > 0.0 and hz < 1000.0 else "?"
