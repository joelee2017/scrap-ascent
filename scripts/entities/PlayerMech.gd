class_name PlayerMech
extends CharacterBody2D

## Player SD Mecha controller for Demo B (45-deg oblique top-down + independent z_height).
## Uses unified InputManager for KBM, Gamepad, and Touch with A+B hybrid soft-lock aiming.

signal hp_changed(current: int, maximum: int)
signal energy_changed(current: float, maximum: float)
signal height_layer_changed(layer: int, airborne: bool)
signal died

const GRAVITY := 980.0
const OBLIQUE_Y_SCALE := 0.84

@export var soft_lock_angle_kbm_deg: float = 18.0
@export var soft_lock_angle_gamepad_deg: float = 32.0
@export var soft_lock_range_bonus: float = 80.0
@export var aim_lerp_kbm: float = 30.0
@export var aim_lerp_gamepad_min: float = 5.5
@export var aim_lerp_gamepad_max: float = 22.0
@export var hover_resume_energy: float = 20.0

var max_hp: int = 100
var hp: int = 100
var max_energy: float = 100.0
var energy: float = 100.0
var hit_radius: float = 16.0
var is_dead: bool = false

var z_height: float = 0.0
var vz: float = 0.0
var floor_height: float = 0.0
var height_layer: int = 0

var fire_timer: float = 0.0
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_dir: Vector2 = Vector2.RIGHT
var landing_recovery: float = 0.0
var invuln_timer: float = 0.0
var knockback_vel: Vector2 = Vector2.ZERO

var is_hovering: bool = false
var _hover_locked: bool = false
var shield_active: bool = false
var aim_angle: float = 0.0
var locked_target: Node2D = null

@onready var visual: MechVisual = $MechVisual
var _arena: Node = null
var _last_layer: int = -1
var _last_airborne: bool = false

func _ready() -> void:
	add_to_group("player")
	_arena = get_tree().get_first_node_in_group("arena")
	_apply_loadout()

func _apply_loadout() -> void:
	max_hp = GameState.get_max_hp()
	hp = max_hp
	var pack := GameState.get_backpack_data()
	max_energy = float(pack.get("max_energy", 100.0))
	energy = max_energy
	if visual:
		visual.sync_from_gamestate()
	hp_changed.emit(hp, max_hp)
	energy_changed.emit(energy, max_energy)

func _physics_process(delta: float) -> void:
	if is_dead:
		return

	var arm := GameState.get_arm_data()
	var leg := GameState.get_leg_data()
	var pack := GameState.get_backpack_data()

	fire_timer = maxf(0.0, fire_timer - delta)
	dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)
	landing_recovery = maxf(0.0, landing_recovery - delta)
	invuln_timer = maxf(0.0, invuln_timer - delta)
	knockback_vel = knockback_vel.move_toward(Vector2.ZERO, 900.0 * delta)
	if visual and visual.hit_flash > 0.0:
		visual.hit_flash = maxf(0.0, visual.hit_flash - delta / 0.07)

	# 1. Unified movement input from InputManager
	var move_input := InputManager.move_vector

	# 2. Query floor height from arena (0 = ground, >0 = high platform)
	if _arena:
		floor_height = _arena.get_floor_height_at(global_position, z_height)
	else:
		floor_height = 0.0
	height_layer = 1 if floor_height > 10.0 else 0

	var grounded := (z_height <= floor_height + 1.5) and vz <= 0.0

	# 3. Jump (prioritized over Dash if both pressed on the same frame)
	var jump_pressed := InputManager.is_jump_just_pressed()
	if jump_pressed:
		trigger_jump()

	# 4. Dash / Slide (ground-focused so mid-air jump adjustments aren't hijacked)
	if InputManager.is_dash_just_pressed() and not jump_pressed and z_height <= floor_height + 10.0:
		trigger_dash()

	# 5. Backpack Skill (LB for Hover, RB for Shield/Skill; KBM E/RMB & Touch shared)
	var hover_held := InputManager.is_hover_held()
	var skill_held := InputManager.is_skill_held()
	is_hovering = false
	shield_active = false

	if _hover_locked and energy >= hover_resume_energy:
		_hover_locked = false

	if pack["skill_type"] == "hover" and hover_held and energy > 0.5 and not _hover_locked:
		is_hovering = true
		energy = maxf(0.0, energy - float(pack["energy_drain"]) * delta)
		if energy <= 0.5:
			_hover_locked = true
		var target_alt := maxf(floor_height + float(pack["hover_altitude"]), float(pack["hover_altitude"]))
		if z_height < target_alt:
			vz = lerpf(vz, 250.0, 10.0 * delta)
		else:
			vz = lerpf(vz, 0.0, 12.0 * delta)
	elif pack["skill_type"] == "shield" and skill_held and energy > 0.5:
		shield_active = true
		energy = maxf(0.0, energy - float(pack["energy_drain"]) * 0.55 * delta)
	else:
		var regen_mult := 1.0 if grounded else 0.20
		energy = minf(max_energy, energy + float(pack["energy_regen"]) * regen_mult * delta)
		if grounded and not hover_held and energy >= hover_resume_energy:
			_hover_locked = false

	energy_changed.emit(energy, max_energy)

	# 6. Vertical physics (z_height)
	if not is_hovering:
		vz -= GRAVITY * delta
	z_height += vz * delta

	if z_height <= floor_height:
		if vz < -140.0:
			landing_recovery = 0.10
		z_height = floor_height
		vz = 0.0
		grounded = true

	var airborne := z_height > floor_height + 4.0
	if height_layer != _last_layer or airborne != _last_airborne:
		_last_layer = height_layer
		_last_airborne = airborne
		height_layer_changed.emit(height_layer, airborne)

	# 7. Horizontal movement & obstacle collision
	var speed := float(leg["move_speed"])
	if is_hovering:
		speed *= float(pack.get("hover_speed_mult", 1.15))
	elif landing_recovery > 0.0:
		speed *= 0.65

	var desired_vel := Vector2.ZERO
	if dash_timer > 0.0:
		dash_timer -= delta
		desired_vel = dash_dir * float(leg["dash_speed"])
	else:
		desired_vel = move_input * speed

	desired_vel.y *= OBLIQUE_Y_SCALE
	desired_vel += knockback_vel

	var next_pos := global_position + desired_vel * delta
	if _arena:
		next_pos = _arena.resolve_actor_movement(global_position, next_pos, hit_radius, z_height)
	global_position = next_pos

	# 8. Hybrid Aiming & Soft Lock-On + 4-dir facing
	_update_aim_and_facing(move_input, arm, delta)

	# 9. Shooting (works on ground, platform, and mid-air!)
	if InputManager.is_shoot_held() and fire_timer <= 0.0:
		_fire_weapon(arm)

	# 10. Sync visual
	if visual:
		visual.z_height = z_height
		visual.vz_norm = vz / 365.0
		visual.is_moving = move_input.length() > 0.1 and grounded
		visual.is_jumping = airborne and not is_hovering
		visual.is_shooting = InputManager.is_shoot_held()
		visual.is_hovering = is_hovering
		visual.is_sliding = (dash_timer > 0.0 and leg["id"] == "slide_thruster")
		visual.shield_active = shield_active
		visual.aim_angle = aim_angle
		if move_input.length() > 0.1 and grounded and dash_timer <= 0.0:
			visual.walk_phase += delta * 14.0
		visual.queue_redraw()

	queue_redraw()
	z_index = int(global_position.y)

func trigger_jump() -> void:
	if is_dead:
		return
	var grounded := (z_height <= floor_height + 2.0) and vz <= 10.0
	if grounded and landing_recovery <= 0.0:
		var leg := GameState.get_leg_data()
		vz = float(leg["jump_velocity"])

func trigger_dash() -> void:
	if is_dead or dash_cooldown_timer > 0.0 or dash_timer > 0.0:
		return
	var leg := GameState.get_leg_data()
	var move_input := InputManager.move_vector
	if move_input.length() > 0.1:
		dash_dir = move_input.normalized()
	else:
		dash_dir = Vector2.from_angle(aim_angle)
	dash_timer = float(leg["dash_duration"])
	dash_cooldown_timer = float(leg["dash_cooldown"])
	if leg["id"] == "slide_thruster":
		invuln_timer = maxf(invuln_timer, 0.22)

func _update_aim_and_facing(move_input: Vector2, arm: Dictionary, delta: float) -> void:
	var weapon_range := float(arm.get("range", 600.0)) + soft_lock_range_bonus
	locked_target = null

	var base_aim := Vector2.from_angle(aim_angle)
	var lerp_speed := aim_lerp_kbm
	match InputManager.active_device:
		InputManager.Device.KBM:
			var mouse_vec := get_global_mouse_position() - (global_position - Vector2(0, z_height * 0.5))
			if mouse_vec.length() > 1.0:
				base_aim = mouse_vec.normalized()
			locked_target = _find_soft_lock_target(base_aim, weapon_range, deg_to_rad(soft_lock_angle_kbm_deg))
		InputManager.Device.GAMEPAD:
			if InputManager.right_stick_active:
				base_aim = InputManager.aim_vector.normalized()
				lerp_speed = lerpf(aim_lerp_gamepad_min, aim_lerp_gamepad_max, InputManager.aim_magnitude)
			else:
				lerp_speed = 8.0
			locked_target = _find_soft_lock_target(base_aim, weapon_range, deg_to_rad(soft_lock_angle_gamepad_deg))
		InputManager.Device.TOUCH:
			locked_target = _find_nearest_enemy(weapon_range)
			if locked_target:
				base_aim = (locked_target.global_position - global_position).normalized()
			elif move_input.length() > 0.1:
				base_aim = move_input.normalized()

	var target_angle := base_aim.angle()
	if is_instance_valid(locked_target):
		var to_target := locked_target.global_position - global_position
		if to_target.length() > 1.0:
			target_angle = to_target.angle()

	aim_angle = lerp_angle(aim_angle, target_angle, minf(1.0, lerp_speed * delta))

	# 4-direction facing follows aim direction (keeps last facing if right stick released)
	var dir_ref := Vector2.from_angle(aim_angle)
	if visual and dir_ref.length() > 0.1:
		if absf(dir_ref.x) >= absf(dir_ref.y):
			visual.facing = MechVisual.Facing.RIGHT if dir_ref.x >= 0.0 else MechVisual.Facing.LEFT
		else:
			visual.facing = MechVisual.Facing.DOWN if dir_ref.y >= 0.0 else MechVisual.Facing.UP

func _find_soft_lock_target(aim_dir: Vector2, max_range: float, max_angle_rad: float) -> Node2D:
	var best: Node2D = null
	var best_angle := max_angle_rad
	var best_dist := max_range
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.is_dead:
			continue
		var to_e: Vector2 = e.global_position - global_position
		var dist := to_e.length()
		if dist > max_range or dist < 1.0:
			continue
		var ang_ground := absf(aim_dir.angle_to(to_e.normalized()))
		var e_z: float = float(e.get("z_height"))
		var to_visual: Vector2 = (e.global_position + Vector2(0, -e_z)) - (global_position + Vector2(0, -z_height * 0.5))
		var ang_visual := absf(aim_dir.angle_to(to_visual.normalized())) if to_visual.length() > 1.0 else ang_ground
		var ang := minf(ang_ground, ang_visual)
		if ang <= max_angle_rad:
			# Priority: closest to crosshair angle > closest to player
			if ang < best_angle - 0.015 or (absf(ang - best_angle) <= 0.015 and dist < best_dist):
				best_angle = ang
				best_dist = dist
				best = e
	return best

func _find_nearest_enemy(max_range: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_range
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.is_dead:
			continue
		var d := global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best

func _fire_weapon(arm: Dictionary) -> void:
	fire_timer = float(arm["fire_interval"])
	if visual:
		visual.trigger_muzzle_flash(0.08)
	var pellets := int(arm["pellets"])
	var spread := deg_to_rad(float(arm["spread_deg"]))
	var spd := float(arm["projectile_speed"])
	var dmg := int(arm["damage"])
	var rng := float(arm["range"])
	var kb := float(arm["knockback"])
	var col: Color = arm["color_accent"]

	var spawn_pos := global_position + Vector2.from_angle(aim_angle) * 30.0
	var spawn_z := z_height + 28.0
	var target_vz := 0.0
	if is_instance_valid(locked_target):
		var target_z := float(locked_target.get("z_height")) + 20.0
		var dist := maxf(24.0, global_position.distance_to(locked_target.global_position))
		target_vz = (target_z - spawn_z) / (dist / spd)

	for i in range(pellets):
		var offset := 0.0
		if pellets > 1:
			offset = lerpf(-spread * 0.5, spread * 0.5, float(i) / float(pellets - 1)) + randf_range(-0.04, 0.04)
		else:
			offset = randf_range(-spread * 0.5, spread * 0.5)
		var proj := Projectile.new()
		var dir := Vector2.from_angle(aim_angle + offset)
		proj.setup(spawn_pos, spawn_z, dir * spd, dmg, true, col, rng, kb)
		proj.vz = target_vz
		get_parent().add_child(proj)

func take_damage(amount: int, kb: Vector2 = Vector2.ZERO) -> void:
	if is_dead or invuln_timer > 0.0:
		return

	if shield_active and energy > 4.0:
		energy = maxf(0.0, energy - float(amount) * 0.9)
		energy_changed.emit(energy, max_energy)
		amount = maxi(1, int(round(float(amount) * 0.15)))
		kb *= 0.25

	hp = maxi(0, hp - amount)
	knockback_vel += kb
	invuln_timer = 0.18
	if visual:
		visual.hit_flash = 1.0
	hp_changed.emit(hp, max_hp)

	if hp <= 0:
		is_dead = true
		died.emit()

func _draw() -> void:
	if is_dead:
		return
	# Subtle aim direction indicator from horizontal gun barrel height
	var aim_origin := Vector2(0, -minf(z_height * 0.75, 52.0) - 40.0)
	var aim_dir := Vector2.from_angle(aim_angle)
	draw_line(aim_origin + aim_dir * 26.0, aim_origin + aim_dir * 42.0, Color(0.22, 0.74, 0.97, 0.6), 2.0)
	# Subtle soft-lock / auto-lock reticle on locked enemy
	if is_instance_valid(locked_target) and not locked_target.is_dead:
		var rel := locked_target.global_position - global_position + Vector2(0, -float(locked_target.get("z_height")) - 14.0)
		var r: float = float(locked_target.get("hit_radius")) + 8.0
		draw_arc(rel, r, 0, TAU, 20, Color(1.0, 0.85, 0.2, 0.75), 2.0)
