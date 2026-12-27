class_name Projectile
extends Node2D

## 2.5D projectile with independent z_height, ground shadow, cover collision, and height-tolerant hit detection.

var velocity: Vector2 = Vector2.ZERO
var vz: float = 0.0
var z_height: float = 14.0
var gravity: float = 0.0
var damage: int = 15
var knockback: float = 40.0
var is_player: bool = true
var is_anti_air: bool = false
var max_range: float = 600.0
var traveled: float = 0.0
var radius: float = 6.0
var color: Color = Color("#38bdf8")

var _arena: Node = null

func setup(p_pos: Vector2, p_z: float, p_vel: Vector2, p_damage: int, p_is_player: bool, p_color: Color, p_range: float = 600.0, p_knockback: float = 40.0) -> void:
	global_position = p_pos
	z_height = p_z
	velocity = p_vel
	damage = p_damage
	is_player = p_is_player
	color = p_color
	max_range = p_range
	knockback = p_knockback

func _ready() -> void:
	_arena = get_tree().get_first_node_in_group("arena")

func _physics_process(delta: float) -> void:
	var step := velocity * delta
	global_position += step
	traveled += step.length()

	if gravity != 0.0:
		vz -= gravity * delta
	if vz != 0.0 or gravity != 0.0:
		z_height = maxf(0.0, z_height + vz * delta)

	if traveled >= max_range or (_arena and not _arena.is_inside_arena(global_position)):
		queue_free()
		return

	# Check cover / platform obstacle collision based on z_height
	if _arena and _arena.is_blocked_by_cover(global_position, z_height):
		queue_free()
		return

	# Hit detection
	if is_player:
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(enemy) or enemy.is_dead:
				continue
			var dist := global_position.distance_to(enemy.global_position)
			var z_diff := absf(z_height - (enemy.z_height + 16.0))
			if dist <= (enemy.hit_radius + radius) and z_diff <= 34.0:
				enemy.take_damage(damage, velocity.normalized() * knockback)
				queue_free()
				return
	else:
		var player := get_tree().get_first_node_in_group("player")
		if player and is_instance_valid(player) and not player.is_dead:
			var dist := global_position.distance_to(player.global_position)
			var z_diff := absf(z_height - (player.z_height + 16.0))
			if dist <= (player.hit_radius + radius) and z_diff <= 28.0:
				player.take_damage(damage, velocity.normalized() * knockback)
				queue_free()
				return

	queue_redraw()

func _draw() -> void:
	# Pixel ground shadow
	draw_rect(Rect2(-4, 0, 8, 4), Color(0, 0, 0, 0.35))
	# Pixel projectile bolt at -z_height with 1px dark outline
	var pos := Vector2(0, -z_height)
	var sz := radius * 1.6
	draw_rect(Rect2(pos - Vector2(sz * 0.5 + 1.5, sz * 0.5 + 1.5), Vector2(sz + 3.0, sz + 3.0)), Color("#14101a"))
	draw_rect(Rect2(pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), color)
	draw_rect(Rect2(pos - Vector2(sz * 0.25, sz * 0.25), Vector2(sz * 0.5, sz * 0.5)), Color("#fef9c3"))
