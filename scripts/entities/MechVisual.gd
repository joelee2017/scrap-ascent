class_name MechVisual
extends Node2D

## Integrated One-Piece Pixel Art Mecha Renderer (64x64 @ 1.5x nearest-neighbor = 96x96).
## Supports multi-set full-body sprite swapping, palette tinting, and procedural tweening.

enum Facing { DOWN, UP, LEFT, RIGHT }

const FRAME_SIZE := 64.0
const DISPLAY_SCALE := 1.50  # 64 * 1.50 = 96px in-game height (nearest-neighbor pixel art)
const MAX_VISUAL_LIFT := 52.0

@export var z_height: float = 0.0:
	set(value):
		z_height = maxf(0.0, value)
		queue_redraw()

@export var facing: Facing = Facing.DOWN:
	set(value):
		facing = value
		queue_redraw()

@export var walk_phase: float = 0.0
@export var is_moving: bool = false
@export var is_jumping: bool = false
@export var is_shooting: bool = false
@export var is_hovering: bool = false
@export var is_sliding: bool = false
@export var shield_active: bool = false
@export var hit_flash: float = 0.0
@export var aim_angle: float = 0.0
@export var visual_scale: float = 1.0
@export var vz_norm: float = 0.0

var arm_id: String = "rifle"
var leg_id: String = "standard_jump"
var backpack_id: String = "jet_hover"
var chassis_set_id: String = "starter"

var _sheets: Dictionary = {}
var _anim_time: float = 0.0
var _current_anim: String = "idle"
var _squash: Vector2 = Vector2.ONE
var _tilt_rad: float = 0.0
var _bob_y: float = 0.0
var _was_jumping: bool = false
var _muzzle_flash_timer: float = 0.0

func trigger_muzzle_flash(duration: float = 0.08) -> void:
	_muzzle_flash_timer = duration
	queue_redraw()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_load_sheets()

func _load_sheets() -> void:
	_sheets.clear()
	for anim_name in ["idle", "walk", "slide", "shoot", "jump", "hover", "hurt"]:
		var set_path := "res://assets/sprites/mech/%s/%s.png" % [chassis_set_id, anim_name]
		var default_path := "res://assets/sprites/mech/%s.png" % anim_name
		if ResourceLoader.exists(set_path):
			_sheets[anim_name] = load(set_path)
		elif ResourceLoader.exists(default_path):
			_sheets[anim_name] = load(default_path)

func sync_from_gamestate() -> void:
	arm_id = GameState.equipped["arm"]
	leg_id = GameState.equipped["leg"]
	backpack_id = GameState.equipped["backpack"]
	queue_redraw()

func set_parts(p_arm: String, p_leg: String, p_pack: String) -> void:
	arm_id = p_arm
	leg_id = p_leg
	backpack_id = p_pack
	queue_redraw()

func _process(delta: float) -> void:
	var next_anim := "idle"
	if hit_flash > 0.2 and _sheets.has("hurt"):
		next_anim = "hurt"
	elif is_hovering:
		next_anim = "hover"
	elif is_sliding:
		next_anim = "slide"
	elif is_jumping:
		next_anim = "jump"
	elif is_shooting:
		next_anim = "shoot"
	elif is_moving:
		next_anim = "walk"

	if next_anim != _current_anim:
		_current_anim = next_anim
		_anim_time = 0.0
	else:
		var fps := 10.0 if _current_anim in ["shoot", "slide", "hover"] else 7.0
		_anim_time += delta * fps

	# Procedural tweening (bobbing, tilt, squash & stretch)
	var flip_x := -1.0 if facing == Facing.LEFT else 1.0
	var target_squash := Vector2.ONE
	var target_tilt := 0.0
	var target_bob := 0.0

	if _was_jumping and not is_jumping and z_height <= 1.0:
		_squash = Vector2(1.18, 0.82)
	_was_jumping = is_jumping

	if hit_flash > 0.35:
		target_squash = Vector2(1.08, 0.92)
		target_tilt = -0.14 * flip_x
	elif is_hovering:
		target_bob = sin(Time.get_ticks_msec() * 0.008) * 4.5
		target_tilt = 0.08 * flip_x if is_moving else 0.0
	elif is_sliding:
		target_squash = Vector2(1.12, 0.88)
		target_tilt = 0.20 * flip_x
	elif is_jumping:
		var stretch := clampf(absf(vz_norm) * 0.14, 0.0, 0.14)
		target_squash = Vector2(1.0 - stretch * 0.7, 1.0 + stretch)
	elif is_shooting:
		var kick := maxf(0.0, sin(_anim_time * PI))
		target_tilt = -0.07 * flip_x * kick
		target_squash = Vector2(1.0 - 0.05 * kick, 1.0 + 0.05 * kick)
	elif is_moving:
		var stride := sin(walk_phase)
		target_bob = -absf(stride) * 6.5
		target_tilt = stride * 0.09 + 0.05 * flip_x
		target_squash = Vector2(1.0 + absf(stride) * 0.04, 1.0 - absf(stride) * 0.04)
	else:
		var breath := sin(Time.get_ticks_msec() * 0.004)
		target_squash = Vector2(1.0 + 0.025 * breath, 1.0 - 0.025 * breath)

	_squash = _squash.lerp(target_squash, minf(1.0, 14.0 * delta))
	_tilt_rad = lerpf(_tilt_rad, target_tilt, minf(1.0, 16.0 * delta))
	_bob_y = lerpf(_bob_y, target_bob, minf(1.0, 16.0 * delta))

	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer = maxf(0.0, _muzzle_flash_timer - delta)

	queue_redraw()

func _draw() -> void:
	var s := visual_scale
	# 1. Ground shadow (shrinks & fades as z_height increases)
	var shadow_scale := clampf(1.0 - (z_height / 140.0), 0.35, 1.0)
	var shadow_alpha := clampf(0.45 - (z_height / 160.0), 0.14, 0.45)
	var shadow_center := Vector2(0, 4 * s)
	_draw_ellipse(shadow_center, Vector2(22 * s * shadow_scale, 10 * s * shadow_scale), Color(0, 0, 0, shadow_alpha))

	var visual_z := minf(z_height * 0.75, MAX_VISUAL_LIFT)
	if z_height > 4.0:
		var ring_alpha := clampf(0.35 + z_height / 140.0, 0.35, 0.75)
		draw_arc(shadow_center, 14.0 * s, 0, TAU, 22, Color(0.22, 0.74, 0.97, ring_alpha), 1.8)
		draw_line(shadow_center, Vector2(0, -visual_z + 6 * s), Color(0.55, 0.85, 1.0, 0.22), 1.5)

	var body_origin := Vector2(0, -visual_z + _bob_y * s)
	var flip_x := -1.0 if facing == Facing.LEFT else 1.0
	var tex: Texture2D = _sheets.get(_current_anim, _sheets.get("idle"))

	# Apply procedural tilt + squash/stretch + horizontal flip around ground/feet pivot
	draw_set_transform(body_origin, _tilt_rad, Vector2(_squash.x * flip_x, _squash.y))

	var spr_size := FRAME_SIZE * DISPLAY_SCALE * s
	var dest_rect := Rect2(
		-spr_size * 0.5,
		-spr_size * (60.0 / 64.0),
		spr_size,
		spr_size
	)

	# Integrated One-Piece Mech Sprite (no floating overlays)
	if tex:
		var frame_count := maxi(1, int(tex.get_width() / FRAME_SIZE))
		var frame_idx := int(_anim_time) % frame_count
		var src_rect := Rect2(frame_idx * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
		var tint := Color(1.45, 1.45, 1.45, 1.0) if hit_flash > 0.0 else Color.WHITE
		if facing == Facing.UP:
			tint = tint.darkened(0.12)
		draw_texture_rect_region(tex, dest_rect, src_rect, tint)

	# Active Shield Bubble Aura (semi-transparent <= 1.2x mech, thin outline)
	if shield_active:
		var pulse := 0.40 + 0.15 * sin(Time.get_ticks_msec() * 0.01)
		draw_circle(Vector2(0, -30 * s), 34 * s, Color(0.25, 0.65, 1.0, 0.16))
		draw_arc(Vector2(0, -30 * s), 34 * s, 0, TAU, 28, Color(0.55, 0.88, 1.0, pulse), 1.5)

	# Brief Hit Flash Ring (0.07s, <= 1.2x mech, alpha 0.15-0.25 + thin outline)
	if hit_flash > 0.0:
		var ring_r := 26.0 * s
		draw_circle(Vector2(0, -30 * s), ring_r, Color(1.0, 1.0, 1.0, 0.18 * hit_flash))
		draw_arc(Vector2(0, -30 * s), ring_r, 0, TAU, 24, Color(1.0, 1.0, 1.0, 0.55 * hit_flash), 1.5)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Pixel-art muzzle flash synced to actual shot trigger at horizontal barrel height
	if _muzzle_flash_timer > 0.0:
		var flash_pos := body_origin + Vector2(0, -40 * s) + Vector2.from_angle(aim_angle) * 32.0 * s
		draw_rect(Rect2(flash_pos - Vector2(6 * s, 6 * s), Vector2(12 * s, 12 * s)), Color("#14101a"))
		draw_rect(Rect2(flash_pos - Vector2(5 * s, 5 * s), Vector2(10 * s, 10 * s)), Color("#f59e0b"))
		draw_rect(Rect2(flash_pos - Vector2(3 * s, 3 * s), Vector2(6 * s, 6 * s)), Color("#fef9c3"))

func _draw_ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 18
	for i in range(steps):
		var a := float(i) / float(steps) * TAU
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(pts, color)
