class_name ScrapTheme
extends RefCounted

## Cohesive industrial scrap-metal UI StyleBox helpers matching the 24-color mech palette.

static func make_panel_style(bg: Color = Color("#1a1d26"), border: Color = Color("#3e4452"), border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(12)
	return sb

static func style_button(btn: Button, accent: Color = Color("#f59e0b"), is_primary: bool = false) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#7c2d12") if is_primary else Color("#262230")
	normal.border_color = Color("#f27d42") if is_primary else Color("#3e4452")
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8

	var hover := normal.duplicate()
	hover.bg_color = Color("#9e281d") if is_primary else Color("#313647")
	hover.border_color = accent

	var pressed := normal.duplicate()
	pressed.bg_color = Color("#d94e28") if is_primary else Color("#1e222c")
	pressed.border_color = accent

	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0.22, 0.74, 0.97, 0.14)
	focus.border_color = Color("#38bdf8")
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(4)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", focus)

static func style_progress_bar(bar: ProgressBar, fill_col: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#14101a")
	bg.border_color = Color("#3e4452")
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(2)

	bar.modulate = Color.WHITE
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
