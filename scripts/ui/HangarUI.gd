extends Control

## Simplified Hangar UI for Demo B: 3 slots x 2 parts, live 4-dir MechVisual preview, and stat comparison.

@onready var preview_mech: MechVisual = $MainLayout/Body/CenterPanel/PreviewStage/CenterAnchor/MechVisual
@onready var desc_label: Label = $MainLayout/Body/CenterPanel/PartDescLabel
@onready var stats_container: VBoxContainer = $MainLayout/Body/RightPanel/StatsBox

var _part_buttons: Dictionary = {}
var _preview_facing_idx: int = 0
var _facings := [
	MechVisual.Facing.DOWN,
	MechVisual.Facing.RIGHT,
	MechVisual.Facing.UP,
	MechVisual.Facing.LEFT
]

func _ready() -> void:
	$MainLayout/TopBar/TitleLabel.text = GameState.tr_key("game_title")
	$MainLayout/TopBar/SubtitleLabel.text = GameState.tr_key("hangar_subtitle")
	$MainLayout/Body/CenterPanel/RotateBtn.text = GameState.tr_key("btn_rotate")
	$MainLayout/Body/RightPanel/SortieBtn.text = GameState.tr_key("btn_sortie")

	_bind_slot_buttons("arm", [
		[$MainLayout/Body/LeftPanel/ArmSlot/RifleBtn, "rifle"],
		[$MainLayout/Body/LeftPanel/ArmSlot/ShotgunBtn, "shotgun"]
	])
	_bind_slot_buttons("leg", [
		[$MainLayout/Body/LeftPanel/LegSlot/JumpBtn, "standard_jump"],
		[$MainLayout/Body/LeftPanel/LegSlot/SlideBtn, "slide_thruster"]
	])
	_bind_slot_buttons("backpack", [
		[$MainLayout/Body/LeftPanel/PackSlot/ShieldBtn, "shield"],
		[$MainLayout/Body/LeftPanel/PackSlot/HoverBtn, "jet_hover"]
	])

	$MainLayout/Body/LeftPanel/ArmSlot/Label.text = GameState.tr_key("slot_arm")
	$MainLayout/Body/LeftPanel/LegSlot/Label.text = GameState.tr_key("slot_leg")
	$MainLayout/Body/LeftPanel/PackSlot/Label.text = GameState.tr_key("slot_backpack")

	$MainLayout/Body/CenterPanel/RotateBtn.pressed.connect(_on_rotate_pressed)
	$MainLayout/Body/RightPanel/SortieBtn.pressed.connect(_on_sortie_pressed)
	GameState.loadout_changed.connect(_refresh_ui)

	preview_mech.visual_scale = 2.6
	_apply_industrial_theme()
	_setup_gamepad_navigation()
	_refresh_ui()
	$MainLayout/Body/LeftPanel/ArmSlot/RifleBtn.call_deferred("grab_focus")

func _apply_industrial_theme() -> void:
	$Background.add_theme_stylebox_override("panel", ScrapTheme.make_panel_style(Color("#141720"), Color("#262230"), 0))
	$MainLayout/Body/CenterPanel/PreviewStage.add_theme_stylebox_override("panel", ScrapTheme.make_panel_style(Color("#1b202b"), Color("#3e4452"), 2))
	$MainLayout/TopBar/TitleLabel.modulate = Color("#f59e0b")
	ScrapTheme.style_button($MainLayout/Body/CenterPanel/RotateBtn)
	ScrapTheme.style_button($MainLayout/Body/RightPanel/SortieBtn, Color("#fde047"), true)

func _bind_slot_buttons(slot: String, pairs: Array) -> void:
	for pair in pairs:
		var btn: Button = pair[0]
		var part_id: String = pair[1]
		var data: Dictionary
		if slot == "arm":
			data = PartData.get_arm(part_id)
		elif slot == "leg":
			data = PartData.get_leg(part_id)
		else:
			data = PartData.get_backpack(part_id)
		btn.text = GameState.tr_key(data["name_key"])
		btn.pressed.connect(func():
			GameState.set_part(slot, part_id)
			desc_label.text = GameState.tr_key(data["desc_key"])
		)
		btn.focus_entered.connect(func():
			desc_label.text = GameState.tr_key(data["desc_key"])
		)
		_part_buttons["%s_%s" % [slot, part_id]] = btn

func _refresh_ui() -> void:
	preview_mech.sync_from_gamestate()
	preview_mech.facing = _facings[_preview_facing_idx]
	match preview_mech.facing:
		MechVisual.Facing.DOWN:
			preview_mech.aim_angle = 0.35
		MechVisual.Facing.RIGHT:
			preview_mech.aim_angle = 0.0
		MechVisual.Facing.UP:
			preview_mech.aim_angle = -PI * 0.5
		MechVisual.Facing.LEFT:
			preview_mech.aim_angle = PI
	preview_mech.is_hovering = (GameState.equipped["backpack"] == "jet_hover")
	preview_mech.shield_active = (GameState.equipped["backpack"] == "shield")

	for key: String in _part_buttons:
		var btn: Button = _part_buttons[key]
		var parts := key.split("_", false, 1)
		var slot := parts[0]
		var pid := parts[1]
		var selected: bool = (GameState.equipped[slot] == pid)
		btn.modulate = Color("#fbbf24") if selected else Color("#cbd5e1")

	_update_stats_panel()

func _update_stats_panel() -> void:
	for child in stats_container.get_children():
		child.queue_free()

	var arm := GameState.get_arm_data()
	var leg := GameState.get_leg_data()
	var pack := GameState.get_backpack_data()
	var max_hp := GameState.get_max_hp()

	var rows := [
		["耐久 (HP)", float(max_hp), 160.0, Color("#22c55e")],
		["移動速度", float(leg["move_speed"]), 320.0, Color("#38bdf8")],
		["跳躍高度", float(leg["jump_velocity"]), 400.0, Color("#a855f7")],
		["滑行衝刺", float(leg["dash_speed"]), 720.0, Color("#f97316")],
		["武器火力", float(arm["stats_preview"]["firepower"]), 100.0, Color("#ef4444")],
		["武器射程", float(arm["stats_preview"]["range"]), 100.0, Color("#eab308")],
		["背包防護", float(pack["stats_preview"]["defense"]), 100.0, Color("#60a5fa")],
		["空中機動", float(pack["stats_preview"]["mobility"]), 100.0, Color("#fbbf24")]
	]

	for r in rows:
		var hbox := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s: %d" % [r[0], int(r[1])]
		lbl.custom_minimum_size = Vector2(130, 0)
		var bar := ProgressBar.new()
		bar.max_value = r[2]
		bar.value = r[1]
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ScrapTheme.style_progress_bar(bar, r[3])
		hbox.add_child(lbl)
		hbox.add_child(bar)
		stats_container.add_child(hbox)

func _setup_gamepad_navigation() -> void:
	var focus_box := StyleBoxFlat.new()
	focus_box.bg_color = Color(0.22, 0.74, 0.97, 0.18)
	focus_box.border_color = Color("#38bdf8")
	focus_box.set_border_width_all(3)
	focus_box.set_corner_radius_all(6)

	var rifle: Button = $MainLayout/Body/LeftPanel/ArmSlot/RifleBtn
	var shotgun: Button = $MainLayout/Body/LeftPanel/ArmSlot/ShotgunBtn
	var jump_btn: Button = $MainLayout/Body/LeftPanel/LegSlot/JumpBtn
	var slide_btn: Button = $MainLayout/Body/LeftPanel/LegSlot/SlideBtn
	var shield_btn: Button = $MainLayout/Body/LeftPanel/PackSlot/ShieldBtn
	var hover_btn: Button = $MainLayout/Body/LeftPanel/PackSlot/HoverBtn
	var rotate_btn: Button = $MainLayout/Body/CenterPanel/RotateBtn
	var sortie_btn: Button = $MainLayout/Body/RightPanel/SortieBtn

	var left_col := [rifle, shotgun, jump_btn, slide_btn, shield_btn, hover_btn]
	var all_btns := left_col + [rotate_btn, sortie_btn]

	for b: Button in all_btns:
		b.focus_mode = Control.FOCUS_ALL
		if b != sortie_btn and b != rotate_btn:
			ScrapTheme.style_button(b)
		b.add_theme_stylebox_override("focus", focus_box)

	for i in range(left_col.size()):
		var cur: Button = left_col[i]
		var prev_b: Button = left_col[(i - 1 + left_col.size()) % left_col.size()]
		var next_b: Button = left_col[(i + 1) % left_col.size()]
		cur.focus_neighbor_top = cur.get_path_to(prev_b)
		cur.focus_neighbor_bottom = cur.get_path_to(next_b)
		cur.focus_neighbor_right = cur.get_path_to(rotate_btn)
		cur.focus_neighbor_left = cur.get_path_to(sortie_btn)

	rotate_btn.focus_neighbor_left = rotate_btn.get_path_to(rifle)
	rotate_btn.focus_neighbor_right = rotate_btn.get_path_to(sortie_btn)
	rotate_btn.focus_neighbor_top = rotate_btn.get_path_to(hover_btn)
	rotate_btn.focus_neighbor_bottom = rotate_btn.get_path_to(sortie_btn)

	sortie_btn.focus_neighbor_left = sortie_btn.get_path_to(rotate_btn)
	sortie_btn.focus_neighbor_right = sortie_btn.get_path_to(rifle)
	sortie_btn.focus_neighbor_top = sortie_btn.get_path_to(rotate_btn)
	sortie_btn.focus_neighbor_bottom = sortie_btn.get_path_to(rifle)

func _on_rotate_pressed() -> void:
	_preview_facing_idx = (_preview_facing_idx + 1) % _facings.size()
	_refresh_ui()

func _on_sortie_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/BattleScene.tscn")

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed and not event.is_echo():
		if event.button_index == JOY_BUTTON_A:
			var focused := get_viewport().gui_get_focus_owner()
			if focused is Button:
				focused.pressed.emit()
			else:
				$MainLayout/Body/LeftPanel/ArmSlot/RifleBtn.grab_focus()
			get_viewport().set_input_as_handled()
		elif event.button_index == JOY_BUTTON_B:
			var sortie_btn: Button = $MainLayout/Body/RightPanel/SortieBtn
			var rifle: Button = $MainLayout/Body/LeftPanel/ArmSlot/RifleBtn
			if get_viewport().gui_get_focus_owner() == sortie_btn:
				rifle.grab_focus()
			else:
				sortie_btn.grab_focus()
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and not (get_viewport().gui_get_focus_owner() is Button):
		$MainLayout/Body/LeftPanel/ArmSlot/RifleBtn.grab_focus()
	elif event.is_action_pressed("ui_cancel"):
		var sortie_btn: Button = $MainLayout/Body/RightPanel/SortieBtn
		var rifle: Button = $MainLayout/Body/LeftPanel/ArmSlot/RifleBtn
		if get_viewport().gui_get_focus_owner() == sortie_btn:
			rifle.grab_focus()
		else:
			sortie_btn.grab_focus()
