extends Node

## Unified Input Abstraction Layer for KBM, Gamepad, and Touch (Issue #1 & #2).
## All edge detection & stick sampling run in _physics_process to stay 1:1 with PlayerMech.

enum Device { KBM, GAMEPAD, TOUCH }

signal device_changed(new_device: Device)

const GAMEPAD_DEADZONE := 0.20
const RIGHT_STICK_CURVE_EXP := 2.2
const RIGHT_STICK_FIRE_THRESHOLD := 0.90
const TRIGGER_THRESHOLD := 0.25

var active_device: Device = Device.KBM:
	set(value):
		if active_device != value:
			active_device = value
			device_changed.emit(active_device)

var move_vector: Vector2 = Vector2.ZERO
var aim_vector: Vector2 = Vector2.RIGHT
var aim_magnitude: float = 0.0
var right_stick_active: bool = false

# Touch state fed by TouchControls
var _touch_move: Vector2 = Vector2.ZERO
var _touch_shoot: bool = false
var _touch_skill: bool = false
var _touch_jump_latched: bool = false
var _touch_dash_latched: bool = false

# KBM latched edge flags (captured in _input so high-FPS never drops a tap)
var _kbm_jump_latched: bool = false
var _kbm_dash_latched: bool = false

# Gamepad edge-detection state (updated in _physics_process)
var _prev_joy_jump: bool = false
var _prev_joy_dash: bool = false
var _jump_just_pressed: bool = false
var _dash_just_pressed: bool = false

func _ready() -> void:
	if DisplayServer.is_touchscreen_available():
		active_device = Device.TOUCH

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		active_device = Device.TOUCH
	elif event is InputEventJoypadButton and event.pressed:
		active_device = Device.GAMEPAD
	elif event is InputEventJoypadMotion and absf(event.axis_value) > GAMEPAD_DEADZONE:
		active_device = Device.GAMEPAD
	elif event is InputEventKey and event.pressed and not event.echo:
		active_device = Device.KBM
		if event.is_action("jump"):
			_kbm_jump_latched = true
		if event.is_action("dash"):
			_kbm_dash_latched = true
	elif event is InputEventMouseButton and event.pressed:
		if not GameState.force_touch_ui:
			active_device = Device.KBM
	elif event is InputEventMouseMotion and event.relative.length_squared() > 36.0:
		if not GameState.force_touch_ui:
			active_device = Device.KBM

func _physics_process(_delta: float) -> void:
	# 1. Compute move_vector across devices
	var kbm_move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var joy_move := _read_stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, GAMEPAD_DEADZONE)

	if active_device == Device.TOUCH and _touch_move.length() > 0.05:
		move_vector = _touch_move
	elif joy_move.length() > 0.0:
		move_vector = joy_move
	else:
		move_vector = kbm_move

	# 2. Compute gamepad right-stick aim_vector with response curve (keeps last aim when released)
	var joy_aim := _read_stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, GAMEPAD_DEADZONE)
	var raw_mag := joy_aim.length()
	right_stick_active = raw_mag > 0.0
	if right_stick_active:
		aim_magnitude = pow(clampf(raw_mag, 0.0, 1.0), RIGHT_STICK_CURVE_EXP)
		aim_vector = joy_aim.normalized()
	else:
		aim_magnitude = 0.0

	# 3. Physics-synced edge detection for Jump & Dash (never drops or double-triggers)
	var joy_jump := _is_any_joy_button_pressed([JOY_BUTTON_A])
	var joy_dash := _is_any_joy_button_pressed([JOY_BUTTON_B])

	_jump_just_pressed = _kbm_jump_latched or (joy_jump and not _prev_joy_jump) or _touch_jump_latched
	_dash_just_pressed = _kbm_dash_latched or (joy_dash and not _prev_joy_dash) or _touch_dash_latched

	_prev_joy_jump = joy_jump
	_prev_joy_dash = joy_dash
	_kbm_jump_latched = false
	_kbm_dash_latched = false
	_touch_jump_latched = false
	_touch_dash_latched = false

func _read_stick(axis_x: JoyAxis, axis_y: JoyAxis, deadzone: float) -> Vector2:
	for dev in Input.get_connected_joypads():
		var raw := Vector2(Input.get_joy_axis(dev, axis_x), Input.get_joy_axis(dev, axis_y))
		var mag := raw.length()
		if mag > deadzone:
			var scaled := clampf((mag - deadzone) / (1.0 - deadzone), 0.0, 1.0)
			return raw.normalized() * scaled
	return Vector2.ZERO

func _is_any_joy_button_pressed(buttons: Array) -> bool:
	for dev in Input.get_connected_joypads():
		for b in buttons:
			if Input.is_joy_button_pressed(dev, b):
				return true
	return false

func _get_max_joy_axis(axis: JoyAxis) -> float:
	var best := 0.0
	for dev in Input.get_connected_joypads():
		best = maxf(best, Input.get_joy_axis(dev, axis))
	return best

func is_shoot_held() -> bool:
	if _touch_shoot or Input.is_action_pressed("shoot"):
		return true
	if _get_max_joy_axis(JOY_AXIS_TRIGGER_RIGHT) > TRIGGER_THRESHOLD:
		return true
	var joy_aim := _read_stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, GAMEPAD_DEADZONE)
	if joy_aim.length() >= RIGHT_STICK_FIRE_THRESHOLD:
		return true
	return false

func is_hover_held() -> bool:
	if _touch_skill or Input.is_action_pressed("skill"):
		return true
	if _is_any_joy_button_pressed([JOY_BUTTON_LEFT_SHOULDER]):
		return true
	if _get_max_joy_axis(JOY_AXIS_TRIGGER_LEFT) > TRIGGER_THRESHOLD:
		return true
	return false

func is_skill_held() -> bool:
	if _touch_skill or Input.is_action_pressed("skill"):
		return true
	if _is_any_joy_button_pressed([JOY_BUTTON_RIGHT_SHOULDER]):
		return true
	return false

func is_jump_just_pressed() -> bool:
	return _jump_just_pressed

func is_dash_just_pressed() -> bool:
	return _dash_just_pressed

# --- Touch API ---
func set_touch_move(vec: Vector2) -> void:
	active_device = Device.TOUCH
	_touch_move = vec

func set_touch_shoot(pressed: bool) -> void:
	active_device = Device.TOUCH
	_touch_shoot = pressed

func set_touch_skill(pressed: bool) -> void:
	active_device = Device.TOUCH
	_touch_skill = pressed

func trigger_touch_jump() -> void:
	active_device = Device.TOUCH
	_touch_jump_latched = true

func trigger_touch_dash() -> void:
	active_device = Device.TOUCH
	_touch_dash_latched = true
