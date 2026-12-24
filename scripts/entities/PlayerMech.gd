class_name PlayerMech
extends CharacterBody2D

## Player SD Mecha controller for Demo B (45-deg oblique top-down + independent z_height).

signal hp_changed(current: int, maximum: int)
signal energy_changed(current: float, maximum: float)
signal height_layer_changed(layer: int, airborne: bool)
signal died

const GRAVITY := 980.0
const OBLIQUE_Y_SCALE := 0.84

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
var shield_active: bool = false
var aim_angle: float = 0.0
var using_touch_aim: bool = false

# External touch inputs set by TouchControls
var touch_move_vec: Vector2 = Vector2.ZERO
var touch_shoot_held: bool = false
var touch_skill_held: bool = false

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
		visual.hit_flash = maxf(0.0, visual.hit_flash - delta * 4.0)

	# 1. Movement input (keyboard + touch)
	var move_input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if touch_move_vec.length() > 0.05:
		move_input = touch_move_vec
		using_touch_aim = true

	# 2. Query floor height from arena (0 = ground, >0 = high platform)
	if _arena:
		floor_height = _arena.get_floor_height_at(global_position, z_height)
	else:
		floor_height = 0.0
	height_layer = 1 if floor_height > 10.0 else 0

	var grounded := (z_height <= floor_height + 1.5) and vz <= 0.0

	# 3. Dash / Slide
	if Input.is_action_just_pressed("dash"):
		trigger_dash()

	# 4. Jump
	if Input.is_action_just_pressed("jump"):
		trigger_jump()

	# 5. Backpack Skill (Hover or Shield)
	var skill_held := Input.is_action_pressed("skill") or touch_skill_held
	is_hovering = false
	shield_active = false

	if skill_held and energy > 2.0:
		if pack["skill_type"] == "hover":
			is_hovering = true
			energy = maxf(0.0, energy - float(pack["energy_drain"]) * delta)
			var target_alt := maxf(floor_height + float(pack["hover_altitude"]), float(pack["hover_altitude"]))
			if z_height < target_alt:
				vz = lerpf(vz, 240.0, 10.0 * delta)
			else:
				vz = lerpf(vz, 0.0, 12.0 * delta)
		elif pack["skill_type"] == "shield":
			shield_active = true
			energy = maxf(0.0, energy - float(pack["energy_drain"]) * 0.55 * delta)
	else:
		# Recharge energy (faster on ground)
		var regen_mult := 1.0 if grounded else 0.25
		energy = minf(max_energy, energy + float(pack["energy_regen"]) * regen_mult * delta)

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

	# 8. Aiming & 4-dir facing
	_update_aim_and_facing(move_input)

	# 9. Shooting (works on ground, platform, and mid-air!)
	var shoot_held := Input.is_action_pressed("shoot") or touch_shoot_held
	if shoot_held and fire_timer <= 0.0:
		_fire_weapon(arm)

	# 10. Sync visual
	if visual:
		visual.z_height = z_height
		visual.is_hovering = is_hovering
		visual.is_sliding = (dash_timer > 0.0 and leg["id"] == "slide_thruster")
		visual.shield_active = shield_active
		visual.aim_angle = aim_angle
		if move_input.length() > 0.1 and grounded and dash_timer <= 0.0:
			visual.walk_phase += delta * 14.0
		visual.queue_redraw()

	# Y-sort depth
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
	var move_input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if touch_move_vec.length() > 0.05:
		move_input = touch_move_vec
	if move_input.length() > 0.1:
		dash_dir = move_input.normalized()
	else:
		dash_dir = Vector2.from_angle(aim_angle)
	dash_timer = float(leg["dash_duration"])
	dash_cooldown_timer = float(leg["dash_cooldown"])
	if leg["id"] == "slide_thruster":
		invuln_timer = maxf(invuln_timer, 0.22)

func _update_aim_and_facing(move_input: Vector2) -> void:
	var aim_vec := Vector2.ZERO
	if not using_touch_aim and not touch_shoot_held:
		aim_vec = get_global_mouse_position() - (global_position - Vector2(0, z_height * 0.5))
	else:
		# Auto-aim nearest enemy for touch/keyboard-only play
		var nearest := _find_nearest_enemy()
		if nearest:
			aim_vec = nearest.global_position - global_position
		elif move_input.length() > 0.1:
			aim_vec = move_input
		else:
			aim_vec = Vector2.from_angle(aim_angle)

	if aim_vec.length() > 1.0:
		aim_angle = aim_vec.angle()

	# 4-direction facing
	var dir_ref := aim_vec if aim_vec.length() > 4.0 else move_input
	if dir_ref.length() > 0.1 and visual:
		if absf(dir_ref.x) >= absf(dir_ref.y):
			visual.facing = MechVisual.Facing.RIGHT if dir_ref.x >= 0.0 else MechVisual.Facing.LEFT
		else:
			visual.facing = MechVisual.Facing.DOWN if dir_ref.y >= 0.0 else MechVisual.Facing.UP

func _find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_d := 560.0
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
	var pellets := int(arm["pellets"])
	var spread := deg_to_rad(float(arm["spread_deg"]))
	var spd := float(arm["projectile_speed"])
	var dmg := int(arm["damage"])
	var rng := float(arm["range"])
	var kb := float(arm["knockback"])
	var col: Color = arm["color_accent"]

	var spawn_pos := global_position + Vector2.from_angle(aim_angle) * 18.0
	for i in range(pellets):
		var offset := 0.0
		if pellets > 1:
			offset = lerpf(-spread * 0.5, spread * 0.5, float(i) / float(pellets - 1)) + randf_range(-0.04, 0.04)
		else:
			offset = randf_range(-spread * 0.5, spread * 0.5)
		var proj := Projectile.new()
		var dir := Vector2.from_angle(aim_angle + offset)
		proj.setup(spawn_pos, z_height + 14.0, dir * spd, dmg, true, col, rng, kb)
		get_parent().add_child(proj)

func take_damage(amount: int, kb: Vector2 = Vector2.ZERO) -> void:
	if is_dead or invuln_timer > 0.0:
		return

	if shield_active and energy > 4.0:
		# Shield absorbs most damage and drains energy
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

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		using_touch_aim = false
