class_name TouchControls
extends Control

## Virtual Joystick + Action Buttons for mobile & touch testing.

var player: PlayerMech = null

var _joy_center := Vector2(135, 560)
var _joy_radius := 72.0
var _joy_touch_id: int = -1
var _joy_knob_pos := Vector2(135, 560)

var _btn_rects: Dictionary = {}
var _btn_touch_ids: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_layout()
	get_viewport().size_changed.connect(_update_layout)

func _update_layout() -> void:
	var vp := get_viewport_rect().size
	_joy_center = Vector2(130, vp.y - 140)
	if _joy_touch_id == -1:
		_joy_knob_pos = _joy_center

	var rx := vp.x - 110
	var ry := vp.y - 120
	_btn_rects = {
		"shoot": Rect2(rx - 44, ry - 44, 88, 88),
		"jump": Rect2(rx - 145, ry - 10, 76, 76),
		"dash": Rect2(rx - 130, ry - 110, 74, 74),
		"skill": Rect2(rx - 20, ry - 150, 76, 76)
	}
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible or not is_instance_valid(player):
		return

	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			if pos.distance_to(_joy_center) <= _joy_radius * 1.6 and _joy_touch_id == -1:
				_joy_touch_id = event.index
				_update_joystick(pos)
			else:
				for bname in _btn_rects:
					if Rect2(_btn_rects[bname]).has_point(pos):
						_btn_touch_ids[event.index] = bname
						_set_action(bname, true)
						break
		else:
			if event.index == _joy_touch_id:
				_joy_touch_id = -1
				_joy_knob_pos = _joy_center
				player.touch_move_vec = Vector2.ZERO
				queue_redraw()
			elif _btn_touch_ids.has(event.index):
				var bname: String = _btn_touch_ids[event.index]
				_btn_touch_ids.erase(event.index)
				_set_action(bname, false)

	elif event is InputEventScreenDrag:
		if event.index == _joy_touch_id:
			_update_joystick(event.position)

func _update_joystick(pos: Vector2) -> void:
	var diff := pos - _joy_center
	if diff.length() > _joy_radius:
		diff = diff.normalized() * _joy_radius
	_joy_knob_pos = _joy_center + diff
	if is_instance_valid(player):
		player.touch_move_vec = diff / _joy_radius
	queue_redraw()

func _set_action(bname: String, pressed: bool) -> void:
	if not is_instance_valid(player):
		return
	match bname:
		"shoot":
			player.touch_shoot_held = pressed
		"skill":
			player.touch_skill_held = pressed
		"jump":
			if pressed:
				player.trigger_jump()
		"dash":
			if pressed:
				player.trigger_dash()
	queue_redraw()

func _draw() -> void:
	if not visible:
		return
	# Joystick base & knob
	draw_circle(_joy_center, _joy_radius, Color(1, 1, 1, 0.12))
	draw_arc(_joy_center, _joy_radius, 0, TAU, 32, Color(1, 1, 1, 0.35), 2.5)
	draw_circle(_joy_knob_pos, 28.0, Color(0.22, 0.74, 0.97, 0.55))

	# Action buttons
	var labels := {"shoot": "FIRE", "jump": "JUMP", "dash": "DASH", "skill": "SKILL"}
	var colors := {
		"shoot": Color(0.94, 0.27, 0.27, 0.45),
		"jump": Color(0.13, 0.77, 0.37, 0.45),
		"dash": Color(0.98, 0.45, 0.09, 0.45),
		"skill": Color(0.23, 0.51, 0.96, 0.45)
	}
	for bname in _btn_rects:
		var r: Rect2 = _btn_rects[bname]
		var center := r.get_center()
		var rad := r.size.x * 0.5
		draw_circle(center, rad, colors[bname])
		draw_arc(center, rad, 0, TAU, 24, Color(1, 1, 1, 0.5), 2.0)
		draw_string(ThemeDB.fallback_font, center + Vector2(-18, 5), labels[bname], HORIZONTAL_ALIGNMENT_CENTER, -1, 13, Color.WHITE)
