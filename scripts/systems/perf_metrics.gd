extends CanvasLayer
## Performance metrics overlay (FPS / frame time / draw calls / memory).
## Toggled from the Settings panels (main menu + in-game) and persisted to
## user://settings.cfg so the choice survives restarts.

const SETTINGS_PATH := "user://settings.cfg"
const UPDATE_INTERVAL := 0.25

var enabled := false

var _panel: PanelContainer
var _label: Label
var _accum_time := 0.0
var _accum_frames := 0
var _fps := 0.0

func _ready() -> void:
	layer = 100
	visible = false
	_build_ui()
	_load_settings()

func _build_ui() -> void:
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.02, 0.05, 0.62)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	_panel.add_theme_stylebox_override("panel", sb)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_color", Color(0.85, 1.0, 0.9))
	_panel.add_child(_label)
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.position.y = 8.0

func _process(delta: float) -> void:
	if not enabled:
		return
	_accum_time += delta
	_accum_frames += 1
	if _accum_time < UPDATE_INTERVAL:
		return
	if _accum_time > 0.0:
		_fps = _accum_frames / _accum_time
	_accum_time = 0.0
	_accum_frames = 0
	var frame_ms := 1000.0 / maxf(_fps, 0.001)
	var proc_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var phys_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var objs := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var mem_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	_label.text = (
		"FPS %d   Frame %.1f ms   (script %.1f / physics %.1f ms)\n" % [roundi(_fps), frame_ms, proc_ms, phys_ms]
		+ "Draw calls %d   Render objects %d   Primitives %s\n" % [draws, objs, _fmt_count(prims)]
		+ "Nodes %d   Mem %.0f MB   VRAM %.0f MB" % [int(nodes), mem_mb, vram_mb]
	)

func _fmt_count(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	if n >= 1000:
		return "%.1fK" % (n / 1000.0)
	return str(n)

func set_enabled(value: bool) -> void:
	enabled = value
	visible = value
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("display", "metrics", value)
	cfg.save(SETTINGS_PATH)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		enabled = bool(cfg.get_value("display", "metrics", false))
	visible = enabled
