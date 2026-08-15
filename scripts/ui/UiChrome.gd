extends RefCounted
class_name UiChrome

## Shared neon panel + button styling for menu / hub / HUD.

const FxSpritesScr = preload("res://scripts/systems/FxSprites.gd")

## One panel size for title / hub / pause — keeps chrome consistent.
const PANEL_W := 500.0
const PANEL_H := 620.0

## One button size for every body action (main, shop, loadout, pause, etc.).
const BTN_W := 280.0
const BTN_H := 34.0
const BTN_FONT := 12
## Footer actions (BACK / QUIT) — narrower, sit near the bottom frame edge.
const FOOTER_BTN_W := 150.0
const FOOTER_BTN_H := 28.0
const FOOTER_BTN_FONT := 11
## Alias kept for callers that still reference row sizing.
const ROW_BTN_W := BTN_W
const ROW_BTN_H := BTN_H

## panel.png (1120×928) content regions as fractions of shell size.
## Title band ends ~0.29; body mid; footer hugs bottom chrome.
const PANEL_SIDE := 0.07
const PANEL_TOP := 0.10
const PANEL_TITLE_END := 0.285
const PANEL_BODY_START := 0.335
const PANEL_BODY_END := 0.855
## ~10px lower on a 620px shell so the button sits near the panel edge.
const PANEL_FOOTER_TOP := 0.895
const PANEL_FOOTER_BOTTOM := 0.972

## Shared palette — primary cyan, muted secondary text
const COL_TEXT := Color(0.88, 0.95, 1.05)
const COL_TEXT_HOVER := Color(0.55, 1.05, 1.25)
const COL_TEXT_PRESSED := Color(0.35, 0.9, 1.1)
const COL_TEXT_DISABLED := Color(0.45, 0.5, 0.55)
const COL_BG := Color(0.04, 0.08, 0.14, 0.92)
const COL_BG_HOVER := Color(0.07, 0.14, 0.22, 0.96)
const COL_BG_PRESSED := Color(0.03, 0.06, 0.12, 0.98)
const COL_BG_DISABLED := Color(0.05, 0.06, 0.08, 0.7)
const COL_BORDER := Color(0.3, 0.85, 1.1, 0.75)
const COL_BORDER_HOVER := Color(0.45, 1.05, 1.3, 0.95)
const COL_BORDER_PRESSED := Color(0.2, 0.65, 0.9, 0.85)
const COL_BORDER_DISABLED := Color(0.25, 0.3, 0.35, 0.4)


static func make_panel_sprite(min_size: Vector2 = Vector2.ZERO) -> TextureRect:
	if min_size == Vector2.ZERO:
		min_size = Vector2(PANEL_W, PANEL_H)
	var tr := TextureRect.new()
	tr.name = "ChromePanel"
	tr.texture = FxSpritesScr.get_texture("panel")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.custom_minimum_size = min_size
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.modulate = Color(1.05, 1.1, 1.2, 0.94)
	return tr


## Shared shell size for every full-screen menu (title / hub / pause).
static func panel_size() -> Vector2:
	return Vector2(PANEL_W, PANEL_H)


## Pin a control to the panel's top title band (scales with shell size).
static func place_in_title_band(ctrl: Control) -> void:
	if ctrl == null:
		return
	ctrl.anchor_left = PANEL_SIDE
	ctrl.anchor_right = 1.0 - PANEL_SIDE
	ctrl.anchor_top = PANEL_TOP
	ctrl.anchor_bottom = PANEL_TITLE_END
	ctrl.offset_left = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_bottom = 0.0
	ctrl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ctrl.grow_vertical = Control.GROW_DIRECTION_BOTH


## Pin a control to the large body box (above the footer strip).
static func place_in_body(ctrl: Control) -> void:
	if ctrl == null:
		return
	ctrl.anchor_left = PANEL_SIDE
	ctrl.anchor_right = 1.0 - PANEL_SIDE
	ctrl.anchor_top = PANEL_BODY_START
	ctrl.anchor_bottom = PANEL_BODY_END
	ctrl.offset_left = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_bottom = 0.0
	ctrl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ctrl.grow_vertical = Control.GROW_DIRECTION_BOTH


## Pin a control to the bottom frame strip (BACK / QUIT GAME).
static func place_in_footer(ctrl: Control) -> void:
	if ctrl == null:
		return
	ctrl.anchor_left = PANEL_SIDE
	ctrl.anchor_right = 1.0 - PANEL_SIDE
	ctrl.anchor_top = PANEL_FOOTER_TOP
	ctrl.anchor_bottom = PANEL_FOOTER_BOTTOM
	ctrl.offset_left = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_bottom = 0.0
	ctrl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ctrl.grow_vertical = Control.GROW_DIRECTION_BOTH


## Full StyleBox styling — same size/colors everywhere. Optional label tint for role.
static func style_button(btn: Button, accent: Color = COL_TEXT_HOVER, _wide: bool = false) -> void:
	if btn == null:
		return
	# One size for all body buttons (wide flag ignored — keep API stable).
	btn.custom_minimum_size = Vector2(BTN_W, BTN_H)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", BTN_FONT)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", accent)
	btn.add_theme_color_override("font_pressed_color", accent.lightened(0.12))
	btn.add_theme_color_override("font_disabled_color", COL_TEXT_DISABLED)
	btn.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12))
	btn.add_theme_constant_override("outline_size", 2)

	btn.add_theme_stylebox_override("normal", _box(COL_BG, COL_BORDER, 1))
	btn.add_theme_stylebox_override("hover", _box(COL_BG_HOVER, COL_BORDER_HOVER, 2))
	btn.add_theme_stylebox_override("pressed", _box(COL_BG_PRESSED, COL_BORDER_PRESSED, 1))
	btn.add_theme_stylebox_override("disabled", _box(COL_BG_DISABLED, COL_BORDER_DISABLED, 1))
	btn.add_theme_stylebox_override("focus", _box(COL_BG_HOVER, accent, 2))


static func style_primary_button(btn: Button) -> void:
	## Same size/font as other buttons — only fill color marks primary.
	style_button(btn, Color(0.5, 1.05, 0.8))
	var bg := Color(0.05, 0.16, 0.14, 0.95)
	var bg_h := Color(0.08, 0.22, 0.18, 0.98)
	var border := Color(0.4, 1.0, 0.75, 0.9)
	btn.add_theme_stylebox_override("normal", _box(bg, border, 2))
	btn.add_theme_stylebox_override("hover", _box(bg_h, border.lightened(0.15), 2))
	btn.add_theme_stylebox_override("pressed", _box(Color(0.03, 0.12, 0.1, 0.98), border.darkened(0.15), 1))
	btn.add_theme_stylebox_override("focus", _box(bg_h, border, 2))


static func style_danger_button(btn: Button) -> void:
	style_button(btn, Color(1.0, 0.55, 0.5))
	var bg := Color(0.14, 0.05, 0.06, 0.92)
	var bg_h := Color(0.2, 0.07, 0.08, 0.96)
	var border := Color(1.0, 0.4, 0.38, 0.75)
	btn.add_theme_stylebox_override("normal", _box(bg, border, 1))
	btn.add_theme_stylebox_override("hover", _box(bg_h, border.lightened(0.1), 2))
	btn.add_theme_stylebox_override("pressed", _box(Color(0.1, 0.03, 0.04, 0.98), border.darkened(0.1), 1))
	btn.add_theme_stylebox_override("focus", _box(bg_h, border, 2))


## Compact BACK / QUIT for the bottom frame strip (narrower than body buttons).
static func style_footer_button(btn: Button, danger: bool = false) -> void:
	if btn == null:
		return
	if danger:
		style_danger_button(btn)
	else:
		style_button(btn)
	btn.custom_minimum_size = Vector2(FOOTER_BTN_W, FOOTER_BTN_H)
	btn.add_theme_font_size_override("font_size", FOOTER_BTN_FONT)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


static func style_row_button(btn: Button, enabled: bool = true) -> void:
	style_button(btn, COL_TEXT_HOVER, true)
	btn.disabled = not enabled
	if not enabled:
		btn.modulate = Color(0.7, 0.7, 0.75)


static func _box(bg: Color, border: Color, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


static func make_hud_plate(size: Vector2, edge_color: Color = Color(0.3, 0.9, 1.15, 0.55)) -> Control:
	var root := Control.new()
	root.name = "HudChrome"
	root.custom_minimum_size = size
	root.size = size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.05, 0.1, 0.62)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)

	var top := ColorRect.new()
	top.color = edge_color
	top.position = Vector2(0, 0)
	top.size = Vector2(size.x, 2)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)

	var left := ColorRect.new()
	left.color = edge_color
	left.position = Vector2(0, 0)
	left.size = Vector2(3, size.y)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left)

	var bot := ColorRect.new()
	bot.color = Color(edge_color.r, edge_color.g, edge_color.b, edge_color.a * 0.45)
	bot.position = Vector2(0, size.y - 2)
	bot.size = Vector2(size.x, 2)
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bot)

	for p in [Vector2(size.x - 14, 0), Vector2(size.x - 14, size.y - 2)]:
		var tick := ColorRect.new()
		tick.color = Color(1.1, 0.35, 0.9, 0.55)
		tick.position = p
		tick.size = Vector2(14, 2)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(tick)
	return root


## Pause overlay (dim + panel + resume / quit-to-menu / quit). Callbacks from Main.
static func build_pause_overlay(ui: CanvasLayer, on_resume: Callable, on_menu: Callable, on_quit: Callable) -> Control:
	var pause := Control.new()
	pause.name = "PauseMenu"
	pause.visible = false
	pause.process_mode = Node.PROCESS_MODE_ALWAYS
	pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(pause)
	if ui:
		ui.process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.06, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	pause.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause.add_child(center)

	var shell := Control.new()
	shell.custom_minimum_size = panel_size()
	center.add_child(shell)

	var panel := make_panel_sprite(panel_size())
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_child(panel)

	var header := CenterContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place_in_title_band(header)
	shell.add_child(header)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.45, 0.95, 1.1))
	title.add_theme_color_override("font_outline_color", Color(0.4, 0.1, 0.6))
	title.add_theme_constant_override("outline_size", 5)
	var title_pad := MarginContainer.new()
	title_pad.add_theme_constant_override("margin_top", 8)
	title_pad.add_child(title)
	header.add_child(title_pad)

	var body := VBoxContainer.new()
	place_in_body(body)
	body.add_theme_constant_override("separation", 10)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	shell.add_child(body)

	var resume_btn := Button.new()
	resume_btn.text = "RESUME"
	resume_btn.pressed.connect(on_resume)
	style_primary_button(resume_btn)
	body.add_child(resume_btn)

	var menu_btn := Button.new()
	menu_btn.text = "QUIT TO MENU"
	menu_btn.pressed.connect(on_menu)
	style_button(menu_btn)
	body.add_child(menu_btn)

	var footer := CenterContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place_in_footer(footer)
	shell.add_child(footer)

	var quit_btn := Button.new()
	quit_btn.text = "QUIT"
	quit_btn.pressed.connect(on_quit)
	style_footer_button(quit_btn, true)
	footer.add_child(quit_btn)
	return pause

