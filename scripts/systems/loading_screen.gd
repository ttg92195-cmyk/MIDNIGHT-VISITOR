extends Control
## Loading screen shown while the game map loads in the background.
## Started by the main menu: the target scene is threaded with
## ResourceLoader.load_threaded_request, so the game stays responsive and a
## progress bar is shown instead of a frozen black screen (the map can take a
## while to decompress on phones).

const FALLBACK_SCENE := "res://scenes/development/Adi/main_map_v6.4.tscn"

var _target_path := ""
var _started := false
var _finished := false
var _failed := false
var _time := 0.0
var _dots := 0

var _progress_bar: ProgressBar
var _percent_label: Label
var _info_label: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var title := Label.new()
	title.text = "MIDNIGHT VISITOR"
	title.add_theme_font_size_override("font_size", 58)
	title.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title.position.y = 130.0
	add_child(title)

	_info_label = Label.new()
	_info_label.text = "ဂိမ်းအခန်းကို ပြင်ဆင်နေပါသည်"
	_info_label.add_theme_font_size_override("font_size", 26)
	_info_label.add_theme_color_override("font_color", Color(0.75, 0.75, 0.78))
	_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_label.set_anchors_preset(Control.PRESET_CENTER)
	_info_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_info_label.position.y = -46.0
	add_child(_info_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 1.0
	_progress_bar.step = 0.001
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(460, 22)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.12, 0.13, 0.16, 1.0)
	bg_sb.set_corner_radius_all(6)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(0.40, 0.78, 1.0, 1.0)
	fill_sb.set_corner_radius_all(6)
	_progress_bar.add_theme_stylebox_override("background", bg_sb)
	_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	add_child(_progress_bar)
	_progress_bar.set_anchors_preset(Control.PRESET_CENTER)
	_progress_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_progress_bar.position.y = -8.0

	_percent_label = Label.new()
	_percent_label.text = "0%"
	_percent_label.add_theme_font_size_override("font_size", 20)
	_percent_label.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	_percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_percent_label.set_anchors_preset(Control.PRESET_CENTER)
	_percent_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_percent_label.position.y = 22.0
	add_child(_percent_label)

	# Begin the threaded load on the next idle frame so this screen paints first.
	_target_path = Global.pending_game_scene_path
	if _target_path.is_empty():
		_target_path = FALLBACK_SCENE
	Global.pending_game_scene_path = ""
	_started = false
	_start_load.call_deferred()

func _start_load() -> void:
	var err := ResourceLoader.load_threaded_request(_target_path, "", true)
	_started = (err == OK)
	if not _started:
		push_warning("LoadingScreen: threaded request failed (%s), falling back" % err)
		_failed = true

func _process(delta: float) -> void:
	_time += delta
	_dots = int(_time * 2.5) % 4
	if not _finished:
		_info_label.text = "ဂိမ်းအခန်းကို ပြင်ဆင်နေပါသည်" + ".".repeat(_dots)
	if not _started or _finished:
		if _failed and not _finished:
			_finished = true
			get_tree().change_scene_to_file.call_deferred(_target_path)
		return
	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(_target_path, progress)
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var p: float = 0.0
			if not progress.is_empty():
				p = clampf(progress[-1], 0.0, 1.0)
			_progress_bar.value = p
			_percent_label.text = "%d%%" % int(p * 100.0)
		ResourceLoader.THREAD_LOAD_LOADED:
			_progress_bar.value = 1.0
			_percent_label.text = "100%"
			_finished = true
			var res := ResourceLoader.load_threaded_get(_target_path)
			if res is PackedScene:
				get_tree().change_scene_to_packed.call_deferred(res)
			else:
				get_tree().change_scene_to_file.call_deferred(_target_path)
		_:
			# THREAD_LOAD_FAILED / THREAD_LOAD_INVALID_RESOURCE
			_failed = true
			_finished = false
