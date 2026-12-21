extends CanvasLayer
## Mobile touch controls (Android / iOS):
##  - bottom-left  : virtual joystick -> move_left / move_right / move_up / move_down
##  - right side   : swipe to look around (feeds the same rotation code the mouse uses)
##  - bottom-right : action buttons mapped to the existing input actions
##                    "သုံး" -> interact, "ပြေး" -> sprint, "ခုန်" -> jump
##  - top-right    : pause button -> opens/closes the in-game Settings panel
##
## The layer is only visible on touch devices while the player camera is in the
## scene and neither the dialogue balloon nor the settings panel is open. All
## input is handled as raw InputEventScreenTouch / InputEventScreenDrag so every
## finger works at the same time (multi-touch).
##
## Visibility notes:
##  - touch is assumed available on android/ios builds even if the display
##    server fails to report a touchscreen,
##  - dialogue detection is done per frame via the "dialogue_balloon" group
##    (balloon.gd joins it), which works even when DialogueManager signals are
##    unavailable, and by pausing the game settings panel being open.

const LOOK_SENSITIVITY := 2.2      # swipe delta multiplier (mouse sensitivity is applied inside the camera)
const JOY_DEADZONE := 0.08         # ignore tiny joystick drift
const BTN_HIT_PADDING := 1.25      # forgiving tap radius around buttons
const JOY_ZONE_X := 0.45           # left part of the screen owns the joystick
const JOY_ZONE_Y := 0.30           # bottom part of the screen owns the joystick
const MOVE_ACTIONS := ["move_left", "move_right", "move_up", "move_down"]
const FONT_PATH := "res://assets/fonts/NotoSansMyanmar-Regular.ttf"
const ACCENT := Color(0.40, 0.78, 1.0)

var _joy_home := Vector2.ZERO      # resting base position
var _joy_center := Vector2.ZERO    # current base position (recenters to the touching finger)
var _joy_radius := 120.0
var _knob_offset := Vector2.ZERO
var _joy_index := -1
var _look_index := -1
var _camera: Node = null
var _screen := Vector2(1280, 720)
var _buttons: Array = []           # [{action, label, pos, r, rect}]
var _pressed_buttons := {}         # action -> touch index
var _overlay = null
var _font: Font = null
var _pause_style: StyleBoxFlat = null
var _touch_available := false
var _scene_id: Node = null
var _gs_panel: Panel = null        # in-game settings panel of the current scene

class TouchOverlay:
	extends Control
	var owner_layer: Node

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		owner_layer._draw_ui(self)


func _ready() -> void:
	layer = 50
	visible = false
	_touch_available = DisplayServer.is_touchscreen_available() \
			or OS.has_feature("android") or OS.has_feature("ios")
	_overlay = TouchOverlay.new()
	_overlay.owner_layer = self
	add_child(_overlay)
	_font = load(FONT_PATH)


func _process(delta: float) -> void:
	var active := false
	if _touch_available:
		_camera = get_tree().get_first_node_in_group("touch_look_target")
		active = _camera != null and not _ui_open()
	if visible != active:
		if not active:
			_release_all()
		visible = active
	if not visible:
		return
	# knob eases back to the centre when the finger lifts
	if _joy_index == -1 and _knob_offset != Vector2.ZERO:
		_knob_offset = _knob_offset.lerp(Vector2.ZERO, minf(1.0, 10.0 * delta))
	if _overlay.size != _screen:
		_screen = _overlay.size
		_layout()
	_overlay.queue_redraw()

func _ui_open() -> bool:
	var dialogue := get_tree().get_first_node_in_group("dialogue_balloon") != null
	if dialogue:
		return true
	var cs := get_tree().current_scene
	if cs != _scene_id:
		_scene_id = cs
		_gs_panel = null
	if _gs_panel == null and cs != null:
		_gs_panel = cs.get_node_or_null("CanvasLayer/GameSettings")
	return _gs_panel != null and _gs_panel.visible

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		get_viewport().set_input_as_handled()
		if t.pressed:
			_on_touch_down(t.index, t.position)
		else:
			_on_touch_up(t.index)
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		get_viewport().set_input_as_handled()
		if d.index == _joy_index:
			_update_joystick(d.position)
		elif d.index == _look_index and _camera != null and _camera.has_method("_rotate_look"):
			_camera._rotate_look(d.relative * LOOK_SENSITIVITY)


# == TOUCH HANDLING ==

func _on_touch_down(index: int, pos: Vector2) -> void:
	# action buttons first
	for b in _buttons:
		if pos.distance_to(b.pos) <= b.r * BTN_HIT_PADDING:
			_pressed_buttons[b.action] = index
			if b.action == "__pause":
				_trigger_pause()
			else:
				Input.action_press(b.action)
			return
	# joystick zone (bottom-left quadrant)
	if index != -1 and _joy_index == -1 and pos.x < _screen.x * JOY_ZONE_X and pos.y > _screen.y * JOY_ZONE_Y:
		_joy_index = index
		_joy_center = _clamp_joy_center(pos)
		_knob_offset = Vector2.ZERO
		return
	# everything else (right side / upper area) looks around
	if _look_index == -1:
		_look_index = index


func _on_touch_up(index: int) -> void:
	if index == _joy_index:
		_joy_index = -1
		_joy_center = _joy_home
		for a in MOVE_ACTIONS:
			Input.action_release(a)
	elif index == _look_index:
		_look_index = -1
	else:
		for action in _pressed_buttons.keys():
			if _pressed_buttons[action] == index:
				if action != "__pause":
					Input.action_release(action)
				_pressed_buttons.erase(action)


func _update_joystick(pos: Vector2) -> void:
	var v := pos - _joy_center
	if v.length() > _joy_radius:
		v = v.normalized() * _joy_radius
	_knob_offset = v
	var norm := v / _joy_radius
	_set_axis("move_right", norm.x)
	_set_axis("move_left", -norm.x)
	_set_axis("move_down", norm.y)
	_set_axis("move_up", -norm.y)


func _set_axis(action: String, value: float) -> void:
	if value <= JOY_DEADZONE:
		Input.action_release(action)
	else:
		Input.action_press(action, minf(value, 1.0))


func _release_all() -> void:
	for a in MOVE_ACTIONS:
		Input.action_release(a)
	Input.action_release("sprint")
	Input.action_release("interact")
	_pressed_buttons.clear()
	_joy_index = -1
	_look_index = -1
	_knob_offset = Vector2.ZERO
	if _overlay != null:
		_overlay.queue_redraw()


func _trigger_pause() -> void:
	var cs := get_tree().current_scene
	if cs == null:
		return
	var gs := cs.get_node_or_null("CanvasLayer/GameSettings")
	if gs != null and gs.has_method("toggle"):
		gs.call("toggle")
	else:
		# fallback: emulate ui_cancel so panels listening for it react
		var ev := InputEventAction.new()
		ev.action = "ui_cancel"
		ev.pressed = true
		Input.parse_input_event(ev)


# == LAYOUT ==

func _layout() -> void:
	var s := clampf(_screen.y / 720.0, 0.75, 1.6)
	_joy_radius = 120.0 * s
	_joy_home = Vector2(_screen.x * 0.13, _screen.y - _joy_radius - 40.0 * s)
	if _joy_index == -1:
		_joy_center = _joy_home
	var pad := 84.0 * s
	var pause_rect := Rect2(_screen.x - 66.0 * s, 18.0 * s, 48.0 * s, 38.0 * s)
	_pause_style = StyleBoxFlat.new()
	_pause_style.bg_color = Color(0.02, 0.05, 0.09, 0.45)
	_pause_style.set_corner_radius_all(int(10.0 * s))
	_pause_style.border_width_left = 2
	_pause_style.border_width_top = 2
	_pause_style.border_width_right = 2
	_pause_style.border_width_bottom = 2
	_pause_style.border_color = Color(1, 1, 1, 0.45)
	_buttons = [
		{"action": "interact", "label": "သုံး", "pos": Vector2(_screen.x - pad - 40.0 * s, _screen.y - pad - 10.0 * s), "r": 62.0 * s, "rect": Rect2()},
		{"action": "sprint", "label": "ပြေး", "pos": Vector2(_screen.x - pad - 200.0 * s, _screen.y - pad + 20.0 * s), "r": 50.0 * s, "rect": Rect2()},
		{"action": "jump", "label": "ခုန်", "pos": Vector2(_screen.x - pad - 120.0 * s, _screen.y - pad - 160.0 * s), "r": 50.0 * s, "rect": Rect2()},
		{"action": "__pause", "label": "", "pos": pause_rect.get_center(), "r": 44.0 * s, "rect": pause_rect},
	]


func _clamp_joy_center(pos: Vector2) -> Vector2:
	return Vector2(
		clampf(pos.x, _joy_radius + 20.0, _screen.x * JOY_ZONE_X),
		clampf(pos.y, _screen.y * JOY_ZONE_Y, _screen.y - _joy_radius - 20.0)
	)


# == DRAWING ==

func _draw_ui(o: Control) -> void:
	var s := clampf(_screen.y / 720.0, 0.75, 1.6)
	var font := _font
	if font == null:
		font = load(FONT_PATH)
	# joystick base
	o.draw_circle(_joy_center, _joy_radius, Color(0.02, 0.05, 0.09, 0.40))
	o.draw_arc(_joy_center, _joy_radius, 0.0, TAU, 64, Color(1, 1, 1, 0.38), 3.0, true)
	o.draw_arc(_joy_center, _joy_radius * 0.6, 0.0, TAU, 48, Color(1, 1, 1, 0.10), 2.0, true)
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		o.draw_circle(_joy_center + dir * _joy_radius * 0.8, 3.0 * s, Color(1, 1, 1, 0.30))
	# joystick knob
	var knob_pos := _joy_center + _knob_offset
	var touching := _joy_index != -1
	o.draw_circle(knob_pos, 46.0 * s, ACCENT if touching else Color(1, 1, 1, 0.30))
	o.draw_arc(knob_pos, 46.0 * s, 0.0, TAU, 48, Color(1, 1, 1, 0.85), 3.0, true)
	o.draw_circle(knob_pos, 14.0 * s, Color(1, 1, 1, 0.6 if touching else 0.35))
	# action buttons
	for b in _buttons:
		var pressed: bool = _pressed_buttons.has(b.action)
		if b.action == "__pause":
			if _pause_style != null:
				var sb := _pause_style.duplicate() as StyleBoxFlat
				sb.bg_color = ACCENT if pressed else Color(0.02, 0.05, 0.09, 0.45)
				sb.border_color = Color(1, 1, 1, 0.8 if pressed else 0.45)
				o.draw_style_box(sb, b.rect)
				var bar_w: float = 5.0 * s
				var bar_h: float = b.rect.size.y * 0.5
				var cx: float = b.pos.x
				var cy: float = b.pos.y
				var bar_color := Color(1, 1, 1, 0.92) if not pressed else Color(0.02, 0.05, 0.09, 0.9)
				o.draw_rect(Rect2(cx - bar_w - 2.0 * s, cy - bar_h / 2.0, bar_w, bar_h), bar_color)
				o.draw_rect(Rect2(cx + 2.0 * s, cy - bar_h / 2.0, bar_w, bar_h), bar_color)
			continue
		var base := ACCENT if pressed else Color(0.02, 0.05, 0.09, 0.40)
		var ring := Color(1, 1, 1, 0.9) if pressed else Color(1, 1, 1, 0.45)
		var fill_alpha := 0.55 if pressed else 0.0
		o.draw_circle(b.pos, b.r, base)
		if pressed:
			o.draw_circle(b.pos, b.r, Color(1, 1, 1, fill_alpha))
		o.draw_arc(b.pos, b.r, 0.0, TAU, 48, ring, 3.5, true)
		var fs := int(30.0 * s)
		var w := font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		o.draw_string(font, Vector2(b.pos.x - w / 2.0, b.pos.y + fs * 0.36), b.label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95))
