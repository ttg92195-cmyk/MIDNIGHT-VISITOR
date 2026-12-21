extends CanvasLayer
## Mobile touch controls (Android / iOS):
##  - bottom-left  : virtual joystick -> move_left / move_right / move_up / move_down
##  - right side   : swipe to look around (feeds the same rotation code the mouse uses)
##  - bottom-right : action buttons mapped to the existing input actions
##                    "သုံး" -> interact, "ပြေး" -> sprint, "ခုန်" -> jump
##
## The layer is only visible on touchscreen devices, while the player camera is
## in the scene and no dialogue balloon is open. All input is handled as raw
## InputEventScreenTouch / InputEventScreenDrag so every finger works at the
## same time (multi-touch).

const LOOK_SENSITIVITY := 2.2      # swipe delta multiplier (mouse sensitivity is applied inside the camera)
const JOY_DEADZONE := 0.08         # ignore tiny joystick drift
const BTN_HIT_PADDING := 1.25      # forgiving tap radius around buttons
const JOY_ZONE_X := 0.45           # left part of the screen owns the joystick
const JOY_ZONE_Y := 0.35           # bottom part of the screen owns the joystick
const MOVE_ACTIONS := ["move_left", "move_right", "move_up", "move_down"]
const FONT_PATH := "res://assets/fonts/NotoSansMyanmar-Regular.ttf"

var _joy_home := Vector2.ZERO      # resting base position
var _joy_center := Vector2.ZERO    # current base position (recenters to the touching finger)
var _joy_radius := 120.0
var _knob_offset := Vector2.ZERO
var _joy_index := -1
var _look_index := -1
var _dialogue_open := false
var _camera: Node = null
var _screen := Vector2(1280, 720)
var _buttons: Array = []           # [{action: String, label: String, pos: Vector2, r: float}]
var _pressed_buttons := {}         # action -> touch index
var _overlay = null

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
	_overlay = TouchOverlay.new()
	_overlay.owner_layer = self
	add_child(_overlay)
	var dm: Node = Engine.get_singleton("DialogueManager")
	if dm != null:
		dm.dialogue_started.connect(_on_dialogue_started)
		dm.dialogue_ended.connect(_on_dialogue_ended)


func _process(_delta: float) -> void:
	var active := false
	if not _dialogue_open and DisplayServer.is_touchscreen_available():
		_camera = get_tree().get_first_node_in_group("touch_look_target")
		active = _camera != null
	if visible != active:
		if not active:
			_release_all()
		visible = active
	if visible:
		if _overlay.size != _screen:
			_screen = _overlay.size
			_layout()
		_overlay.queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or _dialogue_open:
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
		_knob_offset = Vector2.ZERO
		_joy_center = _joy_home
		for a in MOVE_ACTIONS:
			Input.action_release(a)
	elif index == _look_index:
		_look_index = -1
	else:
		for action in _pressed_buttons.keys():
			if _pressed_buttons[action] == index:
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


func _on_dialogue_started(_resource: Resource) -> void:
	_dialogue_open = true
	_release_all()


func _on_dialogue_ended(_resource: Resource) -> void:
	_dialogue_open = false


# == LAYOUT ==

func _layout() -> void:
	var s := clampf(_screen.y / 720.0, 0.8, 1.5)
	_joy_radius = 120.0 * s
	_joy_home = Vector2(_screen.x * 0.14, _screen.y - _joy_radius - 60.0 * s)
	if _joy_index == -1:
		_joy_center = _joy_home
	var pad := 90.0 * s
	_buttons = [
		{"action": "interact", "label": "သုံး", "pos": Vector2(_screen.x - pad - 40.0 * s, _screen.y - pad - 10.0 * s), "r": 62.0 * s},
		{"action": "sprint", "label": "ပြေး", "pos": Vector2(_screen.x - pad - 200.0 * s, _screen.y - pad + 20.0 * s), "r": 50.0 * s},
		{"action": "jump", "label": "ခုန်", "pos": Vector2(_screen.x - pad - 120.0 * s, _screen.y - pad - 160.0 * s), "r": 50.0 * s},
	]


func _clamp_joy_center(pos: Vector2) -> Vector2:
	return Vector2(
		clampf(pos.x, _joy_radius + 20.0, _screen.x * JOY_ZONE_X),
		clampf(pos.y, _screen.y * JOY_ZONE_Y, _screen.y - _joy_radius - 20.0)
	)


# == DRAWING ==

func _draw_ui(o: Control) -> void:
	var s := clampf(_screen.y / 720.0, 0.8, 1.5)
	var font: Font = load(FONT_PATH)
	# joystick base + knob
	o.draw_circle(_joy_center, _joy_radius, Color(1, 1, 1, 0.10))
	o.draw_arc(_joy_center, _joy_radius, 0.0, TAU, 64, Color(1, 1, 1, 0.35), 3.0, true)
	o.draw_circle(_joy_center + _knob_offset, 46.0 * s, Color(1, 1, 1, 0.30))
	# action buttons
	for b in _buttons:
		var pressed: bool = _pressed_buttons.has(b.action)
		o.draw_circle(b.pos, b.r, Color(1, 1, 1, 0.22) if pressed else Color(1, 1, 1, 0.10))
		o.draw_arc(b.pos, b.r, 0.0, TAU, 48, Color(1, 1, 1, 0.70) if pressed else Color(1, 1, 1, 0.40), 3.0, true)
		var fs := int(30.0 * s)
		var w := font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		o.draw_string(font, Vector2(b.pos.x - w / 2.0, b.pos.y + fs * 0.36), b.label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.92))
