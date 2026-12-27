class_name MechVisual
extends Node2D

## 6-layer SD Mecha renderer (Step 2 Sprite Sheets + Step 3 Fixed-Anchor Modular Parts).
## Canvas per frame: 160x160 (displayed at ~96x96 when visual_scale = 1.0, i.e. 0.6x scale).
## Torso center anchor is fixed so swapping weapons, legs, or backpacks never drifts.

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

var _sheets: Dictionary = {}
var _part_textures: Dictionary = {}
var _anim_time: float = 0.0
var _current_anim: String = "idle"
var _squash: Vector2 = Vector2.ONE
var _tilt_rad: float = 0.0
var _bob_y: float = 0.0
var _was_jumping: bool = false
var _muzzle_flash_timer: float = 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_load_sheets()

func _load_sheets() -> void:
	for anim_name in ["idle", "walk", "slide", "shoot", "jump", "hover", "hurt"]:
		var path := "res://assets/sprites/mech/%s.png" % anim_name
		if ResourceLoader.exists(path):
			_sheets[anim_name] = load(path)
	# Optional 6-layer PNG overrides if present in assets/sprites/parts/
	for slot_id in ["arm_rifle", "arm_shotgun", "leg_standard_jump", "leg_slide_thruster", "backpack_jet_hover", "backpack_shield"]:
		var ppath := "res://assets/sprites/parts/%s.png" % slot_id
		if ResourceLoader.exists(ppath):
			_part_textures[slot_id] = load(ppath)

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

	# Procedural tweening (bobbing, tilt, squash & stretch) per art-pipeline-spec.md
	var flip_x := -1.0 if facing == Facing.LEFT else 1.0
	var target_squash := Vector2.ONE
	var target_tilt := 0.0
	var target_bob := 0.0

	if _was_jumping and not is_jumping and z_height <= 1.0:
		_squash = Vector2(1.18, 0.82)  # Landing squash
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

	if is_shooting:
		_muzzle_flash_timer = fmod(_anim_time, 1.0)
	else:
		_muzzle_flash_timer = 0.0

	queue_redraw()

func _draw() -> void:
	var s := visual_scale
	# 1. Ground shadow (at y=0, shrinks & fades as z_height increases)
	var shadow_scale := clampf(1.0 - (z_height / 140.0), 0.35, 1.0)
	var shadow_alpha := clampf(0.45 - (z_height / 160.0), 0.14, 0.45)
	var shadow_center := Vector2(0, 4 * s)
	_draw_ellipse(shadow_center, Vector2(22 * s * shadow_scale, 10 * s * shadow_scale), Color(0, 0, 0, shadow_alpha))

	# Cap visual vertical lift so mecha stays visually connected to its landing shadow
	var visual_z := minf(z_height * 0.75, MAX_VISUAL_LIFT)
	if z_height > 4.0:
		# Landing spot marker ring around shadow + subtle tether line
		var ring_alpha := clampf(0.35 + z_height / 140.0, 0.35, 0.75)
		draw_arc(shadow_center, 14.0 * s, 0, TAU, 22, Color(0.22, 0.74, 0.97, ring_alpha), 1.8)
		draw_line(shadow_center, Vector2(0, -visual_z + 6 * s), Color(0.55, 0.85, 1.0, 0.22), 1.5)

	var body_origin := Vector2(0, -visual_z + _bob_y * s)
	var flip_x := -1.0 if facing == Facing.LEFT else 1.0
	var tex: Texture2D = _sheets.get(_current_anim, _sheets.get("idle"))
	var weapon_behind := sin(aim_angle) < -0.35

	# Draw rotating weapon behind body when aiming UP
	if weapon_behind:
		_draw_rotating_weapon(body_origin, s, flip_x)

	# Apply procedural tilt + squash/stretch + horizontal flip around ground/feet pivot
	draw_set_transform(body_origin, _tilt_rad, Vector2(_squash.x * flip_x, _squash.y))
	var local_origin := Vector2.ZERO

	var spr_size := FRAME_SIZE * DISPLAY_SCALE * s
	# Baseline y=60/64 -> bottom of sprite sits cleanly on shadow (always positive Rect2, flipped by transform)
	var dest_rect := Rect2(
		local_origin.x - spr_size * 0.5,
		local_origin.y - spr_size * (60.0 / 64.0),
		spr_size,
		spr_size
	)

	# Layer 1: Backpack behind body (if facing DOWN/LEFT/RIGHT)
	if facing != Facing.UP and backpack_id == "shield":
		_draw_shield_backpack_layer(local_origin, s, 1.0)

	# Layer 2-5: Animated Base Mech Sprite (2-frame hurt or 4-frame strip)
	if tex:
		var frame_count := maxi(1, int(tex.get_width() / FRAME_SIZE))
		var frame_idx := int(_anim_time) % frame_count
		var src_rect := Rect2(frame_idx * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
		# Keep original colors (no red tint); brief 0.07s bright white flash on hit
		var tint := Color(1.45, 1.45, 1.45, 1.0) if hit_flash > 0.0 else Color.WHITE
		if facing == Facing.UP:
			tint = tint.darkened(0.12)
		draw_texture_rect_region(tex, dest_rect, src_rect, tint)

	# Layer 1 (front if facing UP)
	if facing == Facing.UP and backpack_id == "shield":
		_draw_shield_backpack_layer(local_origin, s, 1.0)

	# Layer 2: Swapped Leg Overlay (Slide Thruster Skates)
	if leg_id == "slide_thruster":
		_draw_slide_legs_layer(local_origin, s, 1.0)

	# Active Shield Bubble Aura (semi-transparent <= 1.2x mech, thin outline)
	if shield_active:
		var pulse := 0.40 + 0.15 * sin(Time.get_ticks_msec() * 0.01)
		draw_circle(local_origin + Vector2(0, -30 * s), 34 * s, Color(0.25, 0.65, 1.0, 0.16))
		draw_arc(local_origin + Vector2(0, -30 * s), 34 * s, 0, TAU, 28, Color(0.55, 0.88, 1.0, pulse), 1.5)

	# Brief Hit Flash Ring (0.07s, <= 1.2x mech, alpha 0.15-0.25 + thin outline)
	if hit_flash > 0.0:
		var ring_r := 26.0 * s
		draw_circle(local_origin + Vector2(0, -30 * s), ring_r, Color(1.0, 1.0, 1.0, 0.18 * hit_flash))
		draw_arc(local_origin + Vector2(0, -30 * s), ring_r, 0, TAU, 24, Color(1.0, 1.0, 1.0, 0.55 * hit_flash), 1.5)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Draw rotating weapon in front of body when aiming side/down
	if not weapon_behind:
		_draw_rotating_weapon(body_origin, s, flip_x)

func _draw_shield_backpack_layer(origin: Vector2, s: float, flip_x: float) -> void:
	# Fixed torso-center anchor offset for Shield Emitter Wings
	if _part_textures.has("backpack_shield"):
		var t: Texture2D = _part_textures["backpack_shield"]
		var sz := 58.0 * s
		draw_texture_rect(t, Rect2(origin.x - sz * 0.5 - 2.0 * flip_x * s, origin.y - 68.0 * s, sz, sz), false)
		return
	var anchor := origin + Vector2(-10 * flip_x * s, -44 * s)
	for side: float in [-1.0, 1.0]:
		var wing := anchor + Vector2(side * 16 * s, -4 * s)
		var pts := PackedVector2Array([
			wing + Vector2(-7 * s, -12 * s),
			wing + Vector2(7 * s, -8 * s),
			wing + Vector2(8 * s, 10 * s),
			wing + Vector2(-7 * s, 14 * s)
		])
		draw_colored_polygon(pts, Color("#1d4ed8"))
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color("#0f172a"), 2.0)
		draw_rect(Rect2(wing + Vector2(-3 * s, -4 * s), Vector2(6 * s, 10 * s)), Color("#60a5fa"))

func _draw_slide_legs_layer(origin: Vector2, s: float, flip_x: float) -> void:
	# Fixed ankle/foot anchor overlay for Slide Thruster Skates
	if _part_textures.has("leg_slide_thruster"):
		var t: Texture2D = _part_textures["leg_slide_thruster"]
		var w := 46.0 * s
		var h := 38.0 * s
		draw_texture_rect(t, Rect2(origin.x - w * 0.5, origin.y - h + 4.0 * s, w, h), false)
		if is_sliding:
			draw_circle(origin + Vector2(-18 * flip_x * s, -6 * s), 4.5 * s, Color(1.0, 0.55, 0.1, 0.85))
		return
	for offset_x: float in [-11.0, 11.0]:
		var foot := origin + Vector2(offset_x * s, -6 * s)
		draw_rect(Rect2(foot - Vector2(8 * s, 4 * s), Vector2(16 * s, 7 * s)), Color("#1e293b"))
		draw_rect(Rect2(foot - Vector2(8 * s, 4 * s), Vector2(16 * s, 7 * s)), Color("#0f172a"), false, 1.5)
		draw_rect(Rect2(foot - Vector2(6 * s, 1 * s), Vector2(12 * s, 3 * s)), Color("#f97316"))
		if is_sliding:
			draw_circle(foot - Vector2(10 * flip_x * s, 0), 4.5 * s, Color(1.0, 0.55, 0.1, 0.85))

func _draw_rotating_weapon(body_origin: Vector2, s: float, flip_x: float) -> void:
	var aim_wrapped := wrapf(aim_angle, -PI, PI)
	var aiming_right := absf(aim_wrapped) < PI * 0.5
	var recoil := 4.0 * s * maxf(0.0, sin(_muzzle_flash_timer * PI)) if is_shooting else 0.0
	var wep_pivot := body_origin + Vector2(7.0 * flip_x * s, -22.0 * s) - Vector2.from_angle(aim_angle) * recoil
	var muzzle_dist := 34.0 * s

	if arm_id == "shotgun" and _part_textures.has("arm_shotgun"):
		var t: Texture2D = _part_textures["arm_shotgun"]
		var wep_sz := 44.0 * s
		var rot := (aim_angle - 0.66) if aiming_right else (aim_angle - PI + 0.66)
		var sc := Vector2(1.0, 1.0) if aiming_right else Vector2(-1.0, 1.0)
		draw_set_transform(wep_pivot, rot, sc)
		draw_texture_rect(t, Rect2(-14.0 * s, -22.0 * s, wep_sz, wep_sz), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		muzzle_dist = 32.0 * s
	elif _part_textures.has("arm_rifle"):
		var t: Texture2D = _part_textures["arm_rifle"]
		var wep_sz := 52.0 * s  # Larger, chunky readable rifle
		var rot := aim_angle if aiming_right else (aim_angle - PI)
		var sc := Vector2(-1.0, 1.0) if aiming_right else Vector2(1.0, 1.0)
		draw_set_transform(wep_pivot, rot, sc)
		# Grip in 48x48 is around (31, 28) -> normalized offset (-31/48, -28/48)
		draw_texture_rect(t, Rect2(-31.0 / 48.0 * wep_sz, -27.0 / 48.0 * wep_sz, wep_sz, wep_sz), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		muzzle_dist = 34.0 * s
	else:
		_draw_shotgun_arm_layer(body_origin, s, flip_x)
		return

	# Crisp muzzle flash at actual gun barrel tip when shooting
	if is_shooting and _muzzle_flash_timer < 0.55:
		var tip := wep_pivot + Vector2.from_angle(aim_angle) * muzzle_dist
		draw_circle(tip, 7.5 * s, Color(1.0, 0.65, 0.15, 0.85))
		draw_circle(tip, 4.0 * s, Color(1.0, 0.96, 0.75, 0.95))

func _draw_shotgun_arm_layer(origin: Vector2, s: float, flip_x: float) -> void:
	# Fixed right-arm weapon mount anchor for Shrapnel Shotgun
	if _part_textures.has("arm_shotgun"):
		var t: Texture2D = _part_textures["arm_shotgun"]
		var sz := 38.0 * s
		draw_texture_rect(t, Rect2(origin.x - 10.0 * s, origin.y - 38.0 * s, sz, sz), false)
		return
	var mount := origin + Vector2(8 * flip_x * s, -22 * s)
	var dir := Vector2(flip_x * 0.92, 0.36).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var p0 := mount - perp * 5.0 * s
	var p1 := mount + perp * 5.0 * s
	var p2 := mount + dir * 24.0 * s + perp * 6.0 * s
	var p3 := mount + dir * 24.0 * s - perp * 6.0 * s
	draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), Color("#92400e"))
	draw_polyline(PackedVector2Array([p0, p1, p2, p3, p0]), Color("#111827"), 2.0)
	draw_line(mount + dir * 5.0 * s, mount + dir * 22.0 * s, Color("#f59e0b"), 3.5 * s)

func _draw_ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 18
	for i in range(steps):
		var a := float(i) / float(steps) * TAU
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(pts, color)
