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

var _ground_variants: Array[Texture2D] = []
var _tex_cover: Texture2D = null
var _tex_plat_blue: Texture2D = null
var _tex_plat_rust: Texture2D = null

func _ready() -> void:
	add_to_group("arena")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for v in range(4):
		var p := "res://assets/sprites/world/ground_tile_%d.png" % v
		if ResourceLoader.exists(p):
			_ground_variants.append(load(p))
	_tex_cover = load("res://assets/sprites/world/cover_scrap.png")
	_tex_plat_blue = load("res://assets/sprites/world/platform_blue.png")
	_tex_plat_rust = load("res://assets/sprites/world/platform_rust.png")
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
	# 0. Outer Scrapyard Abyss
	draw_rect(ARENA_RECT.grow(320.0), Color("#11131a"))

	# 1. Varied Pixel Scrapyard Ground (96x96 = 1.5x scale matching mech, non-repetitive)
	draw_rect(ARENA_RECT, Color("#242631"))
	if _ground_variants.size() > 0:
		var tile_sz := 96.0
		var cols := int(ceil(ARENA_RECT.size.x / tile_sz))
		var rows := int(ceil(ARENA_RECT.size.y / tile_sz))
		for gy in range(rows):
			for gx in range(cols):
				var tx := float(gx) * tile_sz
				var ty := float(gy) * tile_sz
				var tw := minf(tile_sz, ARENA_RECT.size.x - tx)
				var th := minf(tile_sz, ARENA_RECT.size.y - ty)
				var h_val := absi((gx * 73856093) ^ (gy * 19349663)) % 10
				var v_idx := 0 if h_val < 6 else (1 + (h_val % (_ground_variants.size() - 1))) if _ground_variants.size() > 1 else 0
				draw_texture_rect_region(_ground_variants[v_idx], Rect2(tx, ty, tw, th), Rect2(0, 0, tw / 1.5, th / 1.5))

	# Arena industrial girder & hazard border + subtle corner neon accents
	draw_rect(ARENA_RECT.grow(10.0), Color("#262230"), false, 16.0)
	draw_rect(ARENA_RECT, Color("#f59e0b"), false, 4.0)
	draw_rect(ARENA_RECT.grow(-6.0), Color("#14101a"), false, 2.0)
	for corner in [Vector2(24, 24), Vector2(ARENA_RECT.size.x - 24, 24), Vector2(24, ARENA_RECT.size.y - 24), Vector2(ARENA_RECT.size.x - 24, ARENA_RECT.size.y - 24)]:
		draw_rect(Rect2(corner - Vector2(6, 6), Vector2(12, 12)), Color("#38bdf8"))

	# 2. Pixel-Art Low Covers
	for c in covers:
		var r: Rect2 = c["rect"]
		var h: float = float(c["height"]) * 0.55
		draw_rect(Rect2(r.position + Vector2(6, 6), r.size), Color(0, 0, 0, 0.35))
		var draw_r := Rect2(r.position.x, r.position.y - h, r.size.x, r.size.y + h)
		if _tex_cover:
			draw_texture_rect(_tex_cover, draw_r, false)
		else:
			draw_rect(r, Color("#4b5563"))

	# 3. Pixel-Art High Platforms (Jumpable Containers, L1)
	for idx in range(platforms.size()):
		var p: Dictionary = platforms[idx]
		var r: Rect2 = p["rect"]
		var h: float = float(p["height"]) * 0.65
		draw_rect(Rect2(r.position + Vector2(10, 10), r.size), Color(0, 0, 0, 0.42))
		var draw_r := Rect2(r.position.x, r.position.y - h, r.size.x, r.size.y + h)
		var tex: Texture2D = _tex_plat_rust if idx == 1 else _tex_plat_blue
		if tex:
			draw_texture_rect(tex, draw_r, false)
		else:
			draw_rect(r, Color(p["color"]))
