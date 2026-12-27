extends CanvasLayer

## Battle HUD: HP, Energy, Height Layer indicator, Wave & Boss HP, Touch UI toggle, and End overlay.

@onready var hp_bar: ProgressBar = $Root/TopLeft/HPBar
@onready var hp_label: Label = $Root/TopLeft/HPLabel
@onready var energy_bar: ProgressBar = $Root/TopLeft/EnergyBar
@onready var alt_label: Label = $Root/TopLeft/AltLabel
@onready var wave_label: Label = $Root/TopCenter/WaveLabel
@onready var boss_panel: VBoxContainer = $Root/TopCenter/BossPanel
@onready var boss_bar: ProgressBar = $Root/TopCenter/BossPanel/BossBar
@onready var boss_label: Label = $Root/TopCenter/BossPanel/BossLabel
@onready var touch_controls: TouchControls = $Root/TouchControls
@onready var end_panel: PanelContainer = $Root/EndPanel
@onready var end_title: Label = $Root/EndPanel/VBox/EndTitle

func _ready() -> void:
	boss_panel.visible = false
	end_panel.visible = false
	$Root/TopRight/HangarBtn.text = GameState.tr_key("btn_hangar")
	$Root/EndPanel/VBox/Buttons/RetryBtn.text = GameState.tr_key("btn_retry")
	$Root/EndPanel/VBox/Buttons/BackHangarBtn.text = GameState.tr_key("btn_hangar")

	$Root/TopRight/HangarBtn.pressed.connect(_go_hangar)
	$Root/TopRight/TouchToggleBtn.pressed.connect(_toggle_touch)
	$Root/EndPanel/VBox/Buttons/RetryBtn.pressed.connect(_retry)
	$Root/EndPanel/VBox/Buttons/BackHangarBtn.pressed.connect(_go_hangar)

	ScrapTheme.style_progress_bar(hp_bar, Color("#22c55e"))
	ScrapTheme.style_progress_bar(energy_bar, Color("#38bdf8"))
	ScrapTheme.style_progress_bar(boss_bar, Color("#d94e28"))
	end_panel.add_theme_stylebox_override("panel", ScrapTheme.make_panel_style(Color("#1a1d26"), Color("#f59e0b"), 2))
	ScrapTheme.style_button($Root/TopRight/TouchToggleBtn)
	ScrapTheme.style_button($Root/TopRight/HangarBtn)
	ScrapTheme.style_button($Root/EndPanel/VBox/Buttons/RetryBtn, Color("#fde047"), true)
	ScrapTheme.style_button($Root/EndPanel/VBox/Buttons/BackHangarBtn)

	# Industrial dark-steel backing frame for TopLeft status HUD
	var tl_bg := Panel.new()
	tl_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_bg.position = Vector2(10, 8)
	tl_bg.size = Vector2(264, 96)
	tl_bg.add_theme_stylebox_override("panel", ScrapTheme.make_panel_style(Color(0.08, 0.09, 0.13, 0.84), Color("#3e4452"), 2))
	$Root.add_child(tl_bg)
	$Root.move_child(tl_bg, 0)

	InputManager.device_changed.connect(_on_device_changed)
	_on_device_changed(InputManager.active_device)

	var arena := get_tree().get_first_node_in_group("arena")
	var player := get_tree().get_first_node_in_group("player")
	if player:
		touch_controls.player = player
		player.hp_changed.connect(_on_hp_changed)
		player.energy_changed.connect(_on_energy_changed)
		player.height_layer_changed.connect(_on_height_changed)
		_on_hp_changed(player.hp, player.max_hp)
		_on_energy_changed(player.energy, player.max_energy)

	if arena:
		arena.wave_changed.connect(_on_wave_changed)
		arena.boss_spawned.connect(_on_boss_spawned)
		arena.victory.connect(_on_victory)
		arena.defeat.connect(_on_defeat)

func _on_hp_changed(cur: int, mx: int) -> void:
	hp_bar.max_value = mx
	hp_bar.value = cur
	hp_label.text = "HP: %d / %d" % [cur, mx]

func _on_energy_changed(cur: float, mx: float) -> void:
	energy_bar.max_value = mx
	energy_bar.value = cur

func _on_height_changed(layer: int, airborne: bool) -> void:
	if airborne:
		alt_label.text = GameState.tr_key("hud_air")
		alt_label.modulate = Color("#fbbf24")
	elif layer >= 1:
		alt_label.text = GameState.tr_key("hud_platform")
		alt_label.modulate = Color("#38bdf8")
	else:
		alt_label.text = GameState.tr_key("hud_ground")
		alt_label.modulate = Color("#94a3b8")

func _on_wave_changed(w: int, total: int) -> void:
	wave_label.text = "WAVE %d / %d" % [w, total]

func _on_boss_spawned(boss: EnemyBase) -> void:
	boss_panel.visible = true
	boss_label.text = GameState.tr_key("boss_name")
	boss_bar.max_value = boss.max_hp
	boss_bar.value = boss.hp
	boss.boss_hp_changed.connect(func(c: int, m: int):
		boss_bar.max_value = m
		boss_bar.value = c
		if c <= 0:
			boss_panel.visible = false
	)

func _on_victory() -> void:
	end_title.text = GameState.tr_key("wave_clear")
	end_title.modulate = Color("#22c55e")
	end_panel.visible = true
	$Root/EndPanel/VBox/Buttons/RetryBtn.grab_focus()

func _on_defeat() -> void:
	end_title.text = GameState.tr_key("mech_down")
	end_title.modulate = Color("#ef4444")
	end_panel.visible = true
	$Root/EndPanel/VBox/Buttons/RetryBtn.grab_focus()

func _input(event: InputEvent) -> void:
	if not end_panel.visible:
		return
	if event is InputEventJoypadButton and event.pressed and not event.is_echo():
		if event.button_index == JOY_BUTTON_A:
			var focused := get_viewport().gui_get_focus_owner()
			if focused is Button:
				focused.pressed.emit()
				get_viewport().set_input_as_handled()
		elif event.button_index == JOY_BUTTON_B:
			_go_hangar()
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if end_panel.visible and event.is_action_pressed("ui_cancel"):
		_go_hangar()

func _on_device_changed(dev: InputManager.Device) -> void:
	match dev:
		InputManager.Device.KBM:
			$Root/BottomHint.text = GameState.tr_key("controls_hint_kbm")
		InputManager.Device.GAMEPAD:
			$Root/BottomHint.text = GameState.tr_key("controls_hint_gamepad")
		InputManager.Device.TOUCH:
			$Root/BottomHint.text = GameState.tr_key("controls_hint_touch")
	touch_controls.visible = (dev == InputManager.Device.TOUCH) or GameState.force_touch_ui

func _toggle_touch() -> void:
	GameState.force_touch_ui = not GameState.force_touch_ui
	InputManager.active_device = InputManager.Device.TOUCH if GameState.force_touch_ui else InputManager.Device.KBM
	_on_device_changed(InputManager.active_device)

func _retry() -> void:
	get_tree().reload_current_scene()

func _go_hangar() -> void:
	get_tree().change_scene_to_file("res://scenes/HangarScene.tscn")
