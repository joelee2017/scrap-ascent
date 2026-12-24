class_name ScrapyardArena
extends Node2D

## Stage 1 Scrapyard Map for Demo B.
## Contains ground plane, boundaries, low covers, and 3 jumpable high platforms (height layer +1).

signal wave_changed(wave_num: int, total_waves: int)
signal boss_spawned(boss: EnemyBase)
signal victory
signal defeat

const ARENA_RECT := Rect2(0, 0, 1520, 980)

# Low covers: block ground movement & low projectiles (z < 34)
var covers: Array[Dictionary] = [
	{"rect": Rect2(310, 290, 96, 46), "height": 34.0, "label": "SCRAP"},
	{"rect": Rect2(1110, 290, 96, 46), "height": 34.0, "label": "SCRAP"},
	{"rect": Rect2(440, 680, 110, 44), "height": 34.0, "label": "BARRIER"},
	{"rect": Rect2(960, 680, 110, 44), "height": 34.0, "label": "BARRIER"}
]

# High platforms: jumpable containers (height = 42, layer +1)
var platforms: Array[Dictionary] = [
	{"rect": Rect2(220, 460, 170, 110), "height": 42.0, "color": Color("#3b4d63")},
	{"rect": Rect2(675, 220, 170, 105), "height": 42.0, "color": Color("#6b4c35")},
	{"rect": Rect2(1130, 460, 170, 110), "height": 42.0, "color": Color("#3b4d63")}
]

var current_wave: int = 0
var total_waves: int = 3
var _active_enemies: int = 0
var _player: PlayerMech = null

func _ready() -> void:
	add_to_group("arena")
	_player = get_node_or_null("PlayerMech")
	if _player:
		_player.died.connect(_on_player_died)
	_start_wave(1)

func is_inside_arena(pos: Vector2) -> bool:
	return ARENA_RECT.has_point(pos)

func clamp_to_arena(pos: Vector2, radius: float) -> Vector2:
	return Vector2(
		clampf(pos.x, ARENA_RECT.position.x + radius, ARENA_RECT.end.x - radius),
		clampf(pos.y, ARENA_RECT.position.y + radius, ARENA_RECT.end.y - radius)
	)

func get_floor_height_at(pos: Vector2, current_z: float) -> float:
	for p in platforms:
		var r: Rect2 = p["rect"]
		var h: float = float(p["height"])
		if r.has_point(pos) and current_z >= h - 8.0:
			return h
	return 0.0

func is_blocked_by_cover(pos: Vector2, z_height: float) -> bool:
	for c in covers:
		if Rect2(c["rect"]).has_point(pos) and z_height < float(c["height"]):
			return true
	for p in platforms:
		if Rect2(p["rect"]).has_point(pos) and z_height < float(p["height"]) - 2.0:
			return true
	return false

func resolve_actor_movement(from_pos: Vector2, to_pos: Vector2, radius: float, z_height: float) -> Vector2:
	var res := clamp_to_arena(to_pos, radius)
	var obstacles: Array[Dictionary] = []
	for c in covers:
		if z_height < float(c["height"]) - 4.0:
			obstacles.append(c)
	for p in platforms:
		if z_height < float(p["height"]) - 8.0:
			obstacles.append(p)

	for obs in obstacles:
		var r: Rect2 = obs["rect"]
		var expanded := r.grow(radius)
		if expanded.has_point(res):
			# Push out along shallowest axis
			var dx_left := absf(res.x - expanded.position.x)
			var dx_right := absf(expanded.end.x - res.x)
			var dy_top := absf(res.y - expanded.position.y)
			var dy_bot := absf(expanded.end.y - res.y)
			var min_d := minf(minf(dx_left, dx_right), minf(dy_top, dy_bot))
			if min_d == dx_left:
				res.x = expanded.position.x
			elif min_d == dx_right:
				res.x = expanded.end.x
			elif min_d == dy_top:
				res.y = expanded.position.y
			else:
				res.y = expanded.end.y
	return res

func _start_wave(wave_num: int) -> void:
	current_wave = wave_num
	wave_changed.emit(current_wave, total_waves)

	match wave_num:
		1:
			_spawn_enemy(EnemyBase.Type.MELEE_RAIDER, Vector2(240, 200))
			_spawn_enemy(EnemyBase.Type.MELEE_RAIDER, Vector2(1280, 200))
			_spawn_enemy(EnemyBase.Type.MELEE_RAIDER, Vector2(760, 140))
			_spawn_enemy(EnemyBase.Type.RANGED_SHOOTER, Vector2(300, 820))
			_spawn_enemy(EnemyBase.Type.RANGED_SHOOTER, Vector2(1220, 820))
		2:
			_spawn_enemy(EnemyBase.Type.MELEE_RAIDER, Vector2(180, 500))
			_spawn_enemy(EnemyBase.Type.MELEE_RAIDER, Vector2(1340, 500))
			_spawn_enemy(EnemyBase.Type.RANGED_SHOOTER, Vector2(760, 150))
			_spawn_enemy(EnemyBase.Type.RANGED_SHOOTER, Vector2(760, 850))
			_spawn_enemy(EnemyBase.Type.FLYING_DRONE, Vector2(420, 180))
			_spawn_enemy(EnemyBase.Type.FLYING_DRONE, Vector2(1100, 180))
		3:
			var boss := _spawn_enemy(EnemyBase.Type.BOSS_HEAVY_MECH, Vector2(760, 180))
			boss_spawned.emit(boss)
			_spawn_enemy(EnemyBase.Type.MELEE_RAIDER, Vector2(220, 220))
			_spawn_enemy(EnemyBase.Type.MELEE_RAIDER, Vector2(1300, 220))
			_spawn_enemy(EnemyBase.Type.FLYING_DRONE, Vector2(760, 860))

func _spawn_enemy(p_type: EnemyBase.Type, p_pos: Vector2) -> EnemyBase:
	var e := EnemyBase.new()
	e.setup(p_type, p_pos)
	e.enemy_died.connect(_on_enemy_died)
	add_child(e)
	_active_enemies += 1
	return e

func _on_enemy_died(_enemy: EnemyBase) -> void:
	_active_enemies = maxi(0, _active_enemies - 1)
	if _active_enemies == 0:
		if current_wave < total_waves:
			await get_tree().create_timer(1.2).timeout
			if is_inside_tree():
				_start_wave(current_wave + 1)
		else:
			victory.emit()

func _on_player_died() -> void:
	defeat.emit()

func _draw() -> void:
	# 1. Twilight Scrapyard Ground
	draw_rect(ARENA_RECT, Color("#1f242d"))
	# Subtle ground plates & grid
	var tile := 120.0
	for x in range(0, int(ARENA_RECT.size.x), int(tile)):
		draw_line(Vector2(x, 0), Vector2(x, ARENA_RECT.size.y), Color(1, 1, 1, 0.04), 1.0)
	for y in range(0, int(ARENA_RECT.size.y), int(tile)):
		draw_line(Vector2(0, y), Vector2(ARENA_RECT.size.x, y), Color(1, 1, 1, 0.04), 1.0)

	# Arena hazard boundary
	draw_rect(ARENA_RECT, Color("#d97706"), false, 6.0)
	draw_rect(ARENA_RECT.grow(-10), Color(0.95, 0.6, 0.1, 0.25), false, 2.0)

	# 2. Low Covers (2.5D extruded box)
	for c in covers:
		var r: Rect2 = c["rect"]
		var h: float = float(c["height"]) * 0.55
		# Shadow
		draw_rect(Rect2(r.position + Vector2(6, 6), r.size), Color(0, 0, 0, 0.35))
		# Front face
		draw_rect(r, Color("#4b5563"))
		# Top face (offset up by h)
		var top_r := Rect2(r.position - Vector2(0, h), r.size)
		draw_rect(top_r, Color("#6b7280"))
		draw_rect(top_r, Color("#111827"), false, 2.0)
		# Hazard accent
		draw_rect(Rect2(top_r.position + Vector2(6, 4), Vector2(top_r.size.x - 12, 5)), Color("#f59e0b"))

	# 3. High Platforms (Jumpable Containers, L1)
	for p in platforms:
		var r: Rect2 = p["rect"]
		var h: float = float(p["height"]) * 0.65
		var col: Color = p["color"]
		# Shadow
		draw_rect(Rect2(r.position + Vector2(10, 10), r.size), Color(0, 0, 0, 0.42))
		# Front vertical wall
		draw_rect(r, col.darkened(0.35))
		draw_rect(r, Color("#0f172a"), false, 2.0)
		# Top walkable deck
		var top_r := Rect2(r.position - Vector2(0, h), r.size)
		draw_rect(top_r, col.lightened(0.12))
		draw_rect(top_r, Color("#38bdf8"), false, 2.0)
		# Corrugated container ribs
		for rx in range(int(top_r.position.x) + 18, int(top_r.end.x) - 10, 22):
			draw_line(Vector2(rx, top_r.position.y + 6), Vector2(rx, top_r.end.y - 6), Color(0, 0, 0, 0.18), 3.0)
