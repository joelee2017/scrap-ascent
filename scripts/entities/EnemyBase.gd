class_name EnemyBase
extends CharacterBody2D

## Enemy & Mini-Boss entity for Demo B.
## Supports: melee_raider, ranged_shooter, flying_drone, boss_heavy_mech.

signal enemy_died(enemy: EnemyBase)
signal boss_hp_changed(current: int, maximum: int)

enum Type { MELEE_RAIDER, RANGED_SHOOTER, FLYING_DRONE, BOSS_HEAVY_MECH }

@export var enemy_type: Type = Type.MELEE_RAIDER

var max_hp: int = 50
var hp: int = 50
var move_speed: float = 120.0
var hit_radius: float = 18.0
var z_height: float = 0.0
var is_dead: bool = false

var _ai_timer: float = 0.0
var _attack_cooldown: float = 1.2
var _windup_timer: float = 0.0
var _is_winding_up: bool = false
var _knockback_vel: Vector2 = Vector2.ZERO
var _hit_flash: float = 0.0
var _strafe_dir: float = 1.0
var _boss_pattern: int = 0

# Active telegraphs/effects drawn by enemy (shockwaves & missile reticles)
var _shockwaves: Array[Dictionary] = []
var _missiles: Array[Dictionary] = []

var _player: Node2D = null
var _arena: Node = null

func setup(p_type: Type, p_pos: Vector2) -> void:
	enemy_type = p_type
	global_position = p_pos

func _ready() -> void:
	add_to_group("enemies")
	_player = get_tree().get_first_node_in_group("player")
	_arena = get_tree().get_first_node_in_group("arena")

	match enemy_type:
		Type.MELEE_RAIDER:
			max_hp = 55
			move_speed = 155.0
			hit_radius = 16.0
			z_height = 0.0
			_attack_cooldown = 1.0
		Type.RANGED_SHOOTER:
			max_hp = 45
			move_speed = 105.0
			hit_radius = 16.0
			z_height = 0.0
			_attack_cooldown = 1.7
		Type.FLYING_DRONE:
			max_hp = 40
			move_speed = 135.0
			hit_radius = 15.0
			z_height = 56.0
			_attack_cooldown = 1.5
		Type.BOSS_HEAVY_MECH:
			max_hp = 420
			move_speed = 82.0
			hit_radius = 30.0
			z_height = 0.0
			_attack_cooldown = 2.0
			boss_hp_changed.emit(hp, max_hp)

	hp = max_hp
	_strafe_dir = 1.0 if randf() > 0.5 else -1.0

func _physics_process(delta: float) -> void:
	if is_dead:
		return

	_ai_timer += delta
	_hit_flash = maxf(0.0, _hit_flash - delta / 0.07)
	_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 750.0 * delta)

	_update_shockwaves(delta)
	_update_missiles(delta)

	if not is_instance_valid(_player) or _player.is_dead:
		queue_redraw()
		return

	var to_player := _player.global_position - global_position
	var dist := to_player.length()
	var dir := to_player.normalized() if dist > 1.0 else Vector2.RIGHT

	match enemy_type:
		Type.MELEE_RAIDER:
			_process_melee(delta, dir, dist)
		Type.RANGED_SHOOTER:
			_process_ranged(delta, dir, dist)
		Type.FLYING_DRONE:
			_process_drone(delta, dir, dist)
		Type.BOSS_HEAVY_MECH:
			_process_boss(delta, dir, dist)

	z_index = int(global_position.y)
	queue_redraw()

func _move_with_arena(vel: Vector2, delta: float) -> void:
	var next_pos := global_position + (vel + _knockback_vel) * delta
	if _arena:
		if enemy_type == Type.FLYING_DRONE:
			next_pos = _arena.clamp_to_arena(next_pos, hit_radius)
		else:
			next_pos = _arena.resolve_actor_movement(global_position, next_pos, hit_radius, z_height)
	global_position = next_pos

func _process_melee(delta: float, dir: Vector2, dist: float) -> void:
	if _is_winding_up:
		_windup_timer -= delta
		_move_with_arena(Vector2.ZERO, delta)
		if _windup_timer <= 0.0:
			_is_winding_up = false
			_attack_cooldown = 1.1
			# Ground melee cannot hit player on high platform or jumping high!
			if dist <= 54.0 and _player.z_height < 26.0:
				_player.take_damage(16, dir * 180.0)
		return

	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if dist > 38.0:
		_move_with_arena(Vector2(dir.x * move_speed, dir.y * move_speed * 0.84), delta)
	else:
		_move_with_arena(Vector2.ZERO, delta)
		if _attack_cooldown <= 0.0:
			_is_winding_up = true
			_windup_timer = 0.42

func _process_ranged(delta: float, dir: Vector2, dist: float) -> void:
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	var move_v := Vector2.ZERO
	if dist > 340.0:
		move_v = dir * move_speed
	elif dist < 200.0:
		move_v = -dir * move_speed * 0.85
	else:
		move_v = Vector2(-dir.y, dir.x) * _strafe_dir * move_speed * 0.55

	_move_with_arena(Vector2(move_v.x, move_v.y * 0.84), delta)

	if _attack_cooldown <= 0.0 and dist < 540.0:
		_attack_cooldown = 1.75
		_fire_aimed_bolt(dir, 390.0, 12, Color("#f43f5e"), true)

func _process_drone(delta: float, dir: Vector2, dist: float) -> void:
	z_height = 56.0 + sin(_ai_timer * 3.5) * 5.0
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	var perp := Vector2(-dir.y, dir.x) * _strafe_dir
	var move_v := perp * move_speed * 0.8
	if dist > 280.0:
		move_v += dir * move_speed * 0.7
	elif dist < 150.0:
		move_v -= dir * move_speed * 0.6

	_move_with_arena(Vector2(move_v.x, move_v.y * 0.84), delta)

	if _attack_cooldown <= 0.0 and dist < 480.0:
		_attack_cooldown = 1.55
		_fire_aimed_bolt(dir, 360.0, 10, Color("#a855f7"), true)

func _process_boss(delta: float, dir: Vector2, dist: float) -> void:
	if _is_winding_up:
		_windup_timer -= delta
		_move_with_arena(Vector2.ZERO, delta)
		if _windup_timer <= 0.0:
			_is_winding_up = false
			_execute_boss_attack(dir)
		return

	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	var move_v := Vector2.ZERO
	if dist > 210.0:
		move_v = dir * move_speed
	elif dist < 120.0:
		move_v = -dir * move_speed * 0.5
	_move_with_arena(Vector2(move_v.x, move_v.y * 0.84), delta)

	if _attack_cooldown <= 0.0:
		# Prioritize Anti-Air Missiles if player is airborne or on high platform!
		if _player.z_height > 20.0 and _boss_pattern != 1:
			_boss_pattern = 1
		else:
			_boss_pattern = (_boss_pattern + 1) % 3
		_is_winding_up = true
		_windup_timer = 0.65 if _boss_pattern == 0 else 0.45

func _execute_boss_attack(dir: Vector2) -> void:
	match _boss_pattern:
		0:
			# Ground Shockwave (forces player to Jump or Hover!)
			_shockwaves.append({
				"origin": global_position,
				"radius": 24.0,
				"max_radius": 290.0,
				"speed": 260.0,
				"hit": false
			})
			_attack_cooldown = 2.0
		1:
			# Anti-Air Missiles (forces player to land / dodge!)
			var count := 3
			for i in range(count):
				var offset := Vector2(randf_range(-55.0, 55.0), randf_range(-45.0, 45.0))
				if i == 0:
					offset = Vector2.ZERO
				_missiles.append({
					"target": _player.global_position + offset,
					"timer": 0.95 + i * 0.22,
					"max_timer": 0.95 + i * 0.22
				})
			_attack_cooldown = 2.1
		2:
			# 3-way Burst Cannon
			for a in [-0.22, 0.0, 0.22]:
				_fire_aimed_bolt(dir.rotated(a), 420.0, 14, Color("#fb923c"), true)
			_attack_cooldown = 1.6

func _update_shockwaves(delta: float) -> void:
	for i in range(_shockwaves.size() - 1, -1, -1):
		var sw: Dictionary = _shockwaves[i]
		sw["radius"] += float(sw["speed"]) * delta
		if not sw["hit"] and is_instance_valid(_player) and not _player.is_dead:
			var d := _player.global_position.distance_to(sw["origin"])
			if absf(d - float(sw["radius"])) < 22.0 and _player.z_height < 22.0:
				sw["hit"] = true
				var push := (_player.global_position - Vector2(sw["origin"])).normalized() * 240.0
				_player.take_damage(20, push)
		if float(sw["radius"]) >= float(sw["max_radius"]):
			_shockwaves.remove_at(i)

func _update_missiles(delta: float) -> void:
	for i in range(_missiles.size() - 1, -1, -1):
		var m: Dictionary = _missiles[i]
		m["timer"] -= delta
		if float(m["timer"]) <= 0.0:
			# Detonate missile: hits any altitude at target spot!
			if is_instance_valid(_player) and not _player.is_dead:
				var d := _player.global_position.distance_to(m["target"])
				if d <= 48.0:
					_player.take_damage(18, (_player.global_position - Vector2(m["target"])).normalized() * 160.0)
			_missiles.remove_at(i)

func _fire_aimed_bolt(dir: Vector2, speed: float, dmg: int, col: Color, track_z: bool) -> void:
	var proj := Projectile.new()
	var spawn_z := z_height + 14.0
	var vel := dir * speed
	var dist := maxf(1.0, global_position.distance_to(_player.global_position))
	var travel_time := dist / speed
	proj.setup(global_position + dir * 18.0, spawn_z, vel, dmg, false, col, 650.0, 60.0)
	if track_z and is_instance_valid(_player):
		# Adjust vz so projectile reaches player's z_height (hits platforms & hovering players)
		proj.vz = ((_player.z_height + 14.0) - spawn_z) / travel_time
	get_parent().add_child(proj)

func take_damage(amount: int, kb: Vector2 = Vector2.ZERO) -> void:
	if is_dead:
		return
	hp = maxi(0, hp - amount)
	_hit_flash = 1.0
	var kb_resist := 0.2 if enemy_type == Type.BOSS_HEAVY_MECH else 1.0
	_knockback_vel += kb * kb_resist

	if enemy_type == Type.BOSS_HEAVY_MECH:
		boss_hp_changed.emit(hp, max_hp)

	if hp <= 0:
		is_dead = true
		enemy_died.emit(self)
		queue_free()

func _draw() -> void:
	# Ground shadow
	var shadow_r := 26.0 if enemy_type == Type.BOSS_HEAVY_MECH else 14.0
	draw_circle(Vector2(0, 4), shadow_r, Color(0, 0, 0, 0.38))

	var body_pos := Vector2(0, -z_height)

	# Draw Boss Shockwaves (in local coordinates)
	for sw in _shockwaves:
		var local_orig := Vector2(sw["origin"]) - global_position
		var r := float(sw["radius"])
		draw_arc(local_orig, r, 0, TAU, 48, Color(1.0, 0.45, 0.1, 0.85), 6.0)
		draw_arc(local_orig, r - 6.0, 0, TAU, 48, Color(1.0, 0.85, 0.3, 0.4), 2.5)

	# Draw Boss Anti-Air Missile Reticles & Falling Missiles
	for m in _missiles:
		var local_t := Vector2(m["target"]) - global_position
		var prog := 1.0 - clampf(float(m["timer"]) / float(m["max_timer"]), 0.0, 1.0)
		draw_circle(local_t, 44.0, Color(0.95, 0.2, 0.2, 0.18))
		draw_arc(local_t, 44.0, 0, TAU, 24, Color(1.0, 0.3, 0.3, 0.85), 2.5)
		draw_arc(local_t, 44.0 * (1.0 - prog), 0, TAU, 20, Color(1.0, 0.8, 0.2, 0.9), 2.0)
		var missile_y := lerpf(-220.0, 0.0, prog)
		draw_circle(local_t + Vector2(0, missile_y), 7.0, Color("#fb923c"))

	# Draw Enemy Body
	match enemy_type:
		Type.MELEE_RAIDER:
			draw_rect(Rect2(body_pos + Vector2(-12, -26), Vector2(24, 24)), Color("#dc2626"))
			draw_rect(Rect2(body_pos + Vector2(-8, -22), Vector2(16, 6)), Color("#fef08a"))
			if _is_winding_up:
				draw_arc(body_pos + Vector2(0, -12), 34.0, 0, TAU, 24, Color(1, 0.3, 0.2, 0.7), 2.5)
		Type.RANGED_SHOOTER:
			draw_rect(Rect2(body_pos + Vector2(-11, -28), Vector2(22, 26)), Color("#0f766e"))
			draw_rect(Rect2(body_pos + Vector2(-7, -23), Vector2(14, 6)), Color("#5eead4"))
			draw_rect(Rect2(body_pos + Vector2(8, -18), Vector2(12, 5)), Color("#334155"))
		Type.FLYING_DRONE:
			draw_line(Vector2(0, 4), body_pos + Vector2(0, 8), Color(1, 1, 1, 0.15), 1.5)
			var pts := PackedVector2Array([
				body_pos + Vector2(0, -24),
				body_pos + Vector2(18, -12),
				body_pos + Vector2(0, 0),
				body_pos + Vector2(-18, -12)
			])
			draw_colored_polygon(pts, Color("#7e22ce"))
			draw_circle(body_pos + Vector2(0, -12), 6.0, Color("#e879f9"))
		Type.BOSS_HEAVY_MECH:
			draw_rect(Rect2(body_pos + Vector2(-26, -54), Vector2(52, 50)), Color("#7f1d1d"))
			draw_rect(Rect2(body_pos + Vector2(-26, -54), Vector2(52, 50)), Color("#fbbf24"), false, 2.5)
			draw_rect(Rect2(body_pos + Vector2(-16, -44), Vector2(32, 10)), Color("#f97316"))
			# Shoulder pods
			draw_rect(Rect2(body_pos + Vector2(-34, -48), Vector2(12, 18)), Color("#451a03"))
			draw_rect(Rect2(body_pos + Vector2(22, -48), Vector2(12, 18)), Color("#451a03"))
			if _is_winding_up:
				var ring_col := Color(1, 0.5, 0.1, 0.8) if _boss_pattern == 0 else Color(1, 0.2, 0.3, 0.8)
				draw_arc(body_pos + Vector2(0, -20), 46.0, 0, TAU, 28, ring_col, 3.0)

	# Hit flash (subtle 0.07s semi-transparent flash + thin outline)
	if _hit_flash > 0.0:
		draw_circle(body_pos + Vector2(0, -16), hit_radius * 1.05, Color(1, 1, 1, 0.22 * _hit_flash))
		draw_arc(body_pos + Vector2(0, -16), hit_radius * 1.05, 0, TAU, 20, Color(1, 1, 1, 0.5 * _hit_flash), 1.5)

	# HP Bar (for non-boss enemies)
	if enemy_type != Type.BOSS_HEAVY_MECH and hp < max_hp:
		var bw := 28.0
		var ratio := float(hp) / float(max_hp)
		draw_rect(Rect2(body_pos + Vector2(-bw * 0.5, -36), Vector2(bw, 4)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(body_pos + Vector2(-bw * 0.5, -36), Vector2(bw * ratio, 4)), Color("#ef4444"))
