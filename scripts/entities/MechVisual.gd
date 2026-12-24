class_name MechVisual
extends Node2D

## Procedural layered SD Mecha renderer supporting 4 directions, part swapping,
## independent z_height offset, ground shadow, hover thrusters, and energy shield.

enum Facing { DOWN, UP, LEFT, RIGHT }

@export var z_height: float = 0.0:
	set(value):
		z_height = maxf(0.0, value)
		queue_redraw()

@export var facing: Facing = Facing.DOWN:
	set(value):
		facing = value
		queue_redraw()

@export var walk_phase: float = 0.0
@export var is_hovering: bool = false
@export var is_sliding: bool = false
@export var shield_active: bool = false
@export var hit_flash: float = 0.0
@export var aim_angle: float = 0.0
@export var visual_scale: float = 1.0

var arm_id: String = "rifle"
var leg_id: String = "standard_jump"
var backpack_id: String = "jet_hover"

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

func _process(_delta: float) -> void:
	if is_hovering or shield_active or hit_flash > 0.0 or is_sliding:
		queue_redraw()

func _draw() -> void:
	var s := visual_scale
	# 1. Ground shadow (always on ground plane y=0, shrinks slightly with z_height)
	var shadow_scale := clampf(1.0 - (z_height / 180.0), 0.45, 1.0)
	var shadow_alpha := clampf(0.45 - (z_height / 260.0), 0.18, 0.45)
	_draw_ellipse(Vector2(0, 4 * s), Vector2(18 * s * shadow_scale, 9 * s * shadow_scale), Color(0, 0, 0, shadow_alpha))

	# If airborne, draw subtle vertical drop-line for crisp landing spot reading
	if z_height > 6.0:
		draw_line(Vector2(0, 4 * s), Vector2(0, -z_height + 10 * s), Color(1, 1, 1, 0.14), 1.5)

	# Offset body up by z_height
	var body_origin := Vector2(0, -z_height)
	var bob := sin(walk_phase * 2.0) * 1.8 * s if (z_height < 1.0 and not is_sliding) else 0.0
	body_origin.y += bob

	var arm_data := PartData.get_arm(arm_id)
	var leg_data := PartData.get_leg(leg_id)
	var pack_data := PartData.get_backpack(backpack_id)

	var flip_x := -1.0 if facing == Facing.LEFT else 1.0
	var is_side := (facing == Facing.LEFT or facing == Facing.RIGHT)

	# Draw order depends on facing: if facing UP, weapon & head are behind backpack
	if facing == Facing.UP:
		_draw_weapon(body_origin, arm_data, s, flip_x, is_side)
		_draw_legs(body_origin, leg_data, s, flip_x)
		_draw_body(body_origin, s)
		_draw_head(body_origin, s, flip_x, is_side)
		_draw_backpack(body_origin, pack_data, s, flip_x, true)
	else:
		_draw_backpack(body_origin, pack_data, s, flip_x, false)
		_draw_legs(body_origin, leg_data, s, flip_x)
		_draw_body(body_origin, s)
		_draw_head(body_origin, s, flip_x, is_side)
		_draw_weapon(body_origin, arm_data, s, flip_x, is_side)

	# Shield aura
	if shield_active:
		var pulse := 0.5 + 0.25 * sin(Time.get_ticks_msec() * 0.01)
		draw_circle(body_origin + Vector2(0, -14 * s), 28 * s, Color(0.25, 0.65, 1.0, 0.22))
		draw_arc(body_origin + Vector2(0, -14 * s), 28 * s, 0, TAU, 28, Color(0.45, 0.85, 1.0, pulse), 2.5)

	# Hit flash overlay
	if hit_flash > 0.0:
		draw_circle(body_origin + Vector2(0, -14 * s), 20 * s, Color(1, 1, 1, minf(hit_flash * 0.7, 0.7)))

func _draw_backpack(origin: Vector2, pack_data: Dictionary, s: float, flip_x: float, front: bool) -> void:
	var c1: Color = pack_data["color_primary"]
	var c2: Color = pack_data["color_accent"]
	var pack_offset := Vector2(-8 * flip_x * s, -16 * s) if not front else Vector2(0, -17 * s)
	if facing == Facing.DOWN:
		pack_offset = Vector2(0, -18 * s)

	if pack_data["id"] == "jet_hover":
		# Twin thruster pods
		var spread := 11.0 * s if not (facing == Facing.LEFT or facing == Facing.RIGHT) else 5.0 * s
		for side: float in [-1.0, 1.0]:
			var pod_pos := origin + pack_offset + Vector2(side * spread, 0)
			draw_rect(Rect2(pod_pos - Vector2(4 * s, 7 * s), Vector2(8 * s, 14 * s)), c1)
			draw_rect(Rect2(pod_pos - Vector2(3 * s, 5 * s), Vector2(6 * s, 4 * s)), c2)
			if is_hovering:
				var flame_len := (10.0 + randf_range(0.0, 6.0)) * s
				var pts := PackedVector2Array([
					pod_pos + Vector2(-3 * s, 7 * s),
					pod_pos + Vector2(3 * s, 7 * s),
					pod_pos + Vector2(0, 7 * s + flame_len)
				])
				draw_colored_polygon(pts, Color(1.0, 0.7, 0.15, 0.9))
	else:
		# Shield emitter pack (hex-like plate)
		var w := 22.0 * s if not (facing == Facing.LEFT or facing == Facing.RIGHT) else 10.0 * s
		draw_rect(Rect2(origin + pack_offset - Vector2(w * 0.5, 8 * s), Vector2(w, 15 * s)), c1)
		draw_rect(Rect2(origin + pack_offset - Vector2(w * 0.3, 5 * s), Vector2(w * 0.6, 8 * s)), c2)

func _draw_legs(origin: Vector2, leg_data: Dictionary, s: float, flip_x: float) -> void:
	var c1: Color = leg_data["color_primary"]
	var c2: Color = leg_data["color_accent"]
	var stride := sin(walk_phase) * 4.5 * s if (z_height < 1.0 and not is_sliding) else 0.0
	var slide_lean := 5.0 * flip_x * s if is_sliding else 0.0

	if leg_data["id"] == "slide_thruster":
		# Angled hover-skates
		for side: float in [-1.0, 1.0]:
			var lx := side * 7.0 * s + slide_lean
			var ly := -4.0 * s + (stride * side * 0.5)
			draw_rect(Rect2(origin + Vector2(lx - 4 * s, ly - 5 * s), Vector2(8 * s, 8 * s)), c1)
			draw_rect(Rect2(origin + Vector2(lx - 5 * s, ly + 1 * s), Vector2(10 * s, 4 * s)), c2)
			if is_sliding:
				draw_circle(origin + Vector2(lx - 6 * flip_x * s, ly + 2 * s), 3.5 * s, Color(1.0, 0.55, 0.1, 0.85))
	else:
		# Chunky piston jump legs
		for side: float in [-1.0, 1.0]:
			var lx := side * 7.0 * s
			var ly := -4.0 * s + (stride * side * 0.6)
			draw_rect(Rect2(origin + Vector2(lx - 4.5 * s, ly - 6 * s), Vector2(9 * s, 10 * s)), c1)
			draw_rect(Rect2(origin + Vector2(lx - 3.5 * s, ly + 1 * s), Vector2(7 * s, 3 * s)), c2)

func _draw_body(origin: Vector2, s: float) -> void:
	# SD chunky torso (scrap orange-rust + steel)
	var torso_rect := Rect2(origin + Vector2(-12 * s, -22 * s), Vector2(24 * s, 16 * s))
	draw_rect(torso_rect, Color("#d97736"))
	draw_rect(torso_rect, Color("#1f2937"), false, 2.0)
	# Chest plate & core
	draw_rect(Rect2(origin + Vector2(-8 * s, -19 * s), Vector2(16 * s, 8 * s)), Color("#4b5563"))
	if facing != Facing.UP:
		draw_rect(Rect2(origin + Vector2(-3 * s, -17 * s), Vector2(6 * s, 4 * s)), Color("#facc15"))

func _draw_head(origin: Vector2, s: float, flip_x: float, is_side: bool) -> void:
	# SD oversized helmet
	var head_rect := Rect2(origin + Vector2(-10 * s, -34 * s), Vector2(20 * s, 14 * s))
	draw_rect(head_rect, Color("#9ca3af"))
	draw_rect(head_rect, Color("#1f2937"), false, 2.0)
	# Antenna
	draw_line(origin + Vector2(7 * flip_x * s, -34 * s), origin + Vector2(10 * flip_x * s, -41 * s), Color("#f59e0b"), 2.2 * s)
	# Visor
	if facing == Facing.DOWN:
		draw_rect(Rect2(origin + Vector2(-7 * s, -29 * s), Vector2(14 * s, 5 * s)), Color("#38bdf8"))
	elif is_side:
		var vx := 1.0 * s if flip_x > 0 else -9.0 * s
		draw_rect(Rect2(origin + Vector2(vx, -29 * s), Vector2(8 * s, 5 * s)), Color("#38bdf8"))
	else:
		# Back vent
		draw_rect(Rect2(origin + Vector2(-5 * s, -29 * s), Vector2(10 * s, 4 * s)), Color("#374151"))

func _draw_weapon(origin: Vector2, arm_data: Dictionary, s: float, flip_x: float, is_side: bool) -> void:
	var c1: Color = arm_data["color_primary"]
	var c2: Color = arm_data["color_accent"]
	var mount := origin + Vector2(11 * flip_x * s, -14 * s)
	if not is_side:
		mount = origin + Vector2(12 * s, -14 * s)

	var dir := Vector2.from_angle(aim_angle)
	var perp := Vector2(-dir.y, dir.x)

	if arm_data["id"] == "shotgun":
		# Wide chunky twin-barrel shotgun
		var p0 := mount - perp * 3.5 * s
		var p1 := mount + perp * 3.5 * s
		var p2 := mount + dir * 15 * s + perp * 4.5 * s
		var p3 := mount + dir * 15 * s - perp * 4.5 * s
		draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), c1)
		draw_line(mount + dir * 6 * s, mount + dir * 16 * s, c2, 3.0 * s)
	else:
		# Long sleek rifle
		var p0 := mount - perp * 2.2 * s
		var p1 := mount + perp * 2.2 * s
		var p2 := mount + dir * 20 * s + perp * 2.2 * s
		var p3 := mount + dir * 20 * s - perp * 2.2 * s
		draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), c1)
		draw_line(mount + dir * 12 * s, mount + dir * 21 * s, c2, 2.5 * s)

func _draw_ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 18
	for i in range(steps):
		var a := float(i) / float(steps) * TAU
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(pts, color)
