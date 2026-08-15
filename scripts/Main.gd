extends Node2D

## Nebulon Strike — main orchestrator (menu, meta hub, run, HUD, juice).

const MetaHubScript := preload("res://scripts/ui/MetaHub.gd")
const UiChromeScr := preload("res://scripts/ui/UiChrome.gd")

@onready var world: Node2D = $World
@onready var player: CharacterBody2D = $World/Player
@onready var camera: Camera2D = $Camera2D
@onready var level_runner: Node = $LevelRunner
@onready var ui: CanvasLayer = $UI
@onready var hud: Control = $UI/HUD
@onready var health_label: Label = $UI/HUD/HealthLabel
@onready var wave_label: Label = $UI/HUD/WaveLabel
@onready var score_label: Label = $UI/HUD/ScoreLabel
@onready var sector_label: Label = $UI/HUD/SectorLabel
@onready var diff_label: Label = $UI/HUD/DiffLabel
@onready var banner_label: Label = $UI/HUD/BannerLabel
@onready var end_screen: Control = $UI/EndScreen
@onready var end_title: Label = $UI/EndScreen/VBox/Title
@onready var end_stats: Label = $UI/EndScreen/VBox/Stats
@onready var end_hint: Label = $UI/EndScreen/VBox/Hint
@onready var menu: Control = $UI/Menu

@onready var menu_vbox: VBoxContainer = $UI/Menu/VBox

var _cam_base: Vector2 = Vector2.ZERO
var _shake_time: float = 0.0
var _shake_intensity: float = 0.0
var _banner_tween: Tween
var _end_shown: bool = false

# Runtime HUD extras
var _hp_bar_bg: ColorRect
var _hp_bar_fill: ColorRect
var _shield_bg: ColorRect
var _shield_fill: ColorRect
var _shield_label: Label
var _overdrive_bg: ColorRect
var _overdrive_fill: ColorRect
var _overdrive_label: Label
var _stats_label: Label
var _hud_hp_plate: Control
var _hud_score_plate: Control
var _hud_wave_plate: Control
var _hud_bar_w: float = 160.0
var _hud_last_vp: Vector2 = Vector2.ZERO
var _best_label: Label
var _diff_btn: Button
var _music: AudioStreamPlayer
var _music_streams: Dictionary = {}  # "menu" | "game" | "boss" → AudioStreamWAV
var _music_track: String = ""
var _meta_hub: Control
var _start_btn: Button
var _pause_menu: Control
var _paused: bool = false
var _pilot_select: Control
var _pilot_list: VBoxContainer
var _pilot_confirm: Control
var _pilot_confirm_label: Label
var _pending_delete_slot: int = -1
var _pilot_back_slot: int = -1

func _ready() -> void:
	# Main + UI stay awake for Esc / pause menu; world freezes when tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	if world:
		world.process_mode = Node.PROCESS_MODE_PAUSABLE
	if level_runner:
		level_runner.process_mode = Node.PROCESS_MODE_PAUSABLE
	if camera:
		camera.process_mode = Node.PROCESS_MODE_PAUSABLE
	if ui:
		ui.process_mode = Node.PROCESS_MODE_ALWAYS
	# Prefer full screen on real displays; keep windowed for headless/CI.
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_cam_base = camera.position if camera else Vector2.ZERO
	_setup_environment()
	_build_extra_hud()
	_layout_run_hud()
	_build_menu_extras()
	_build_pilot_select()
	_build_meta_hub()
	_build_pause_menu()
	_style_end_screen()
	_setup_music()

	if not GameManager.run_ended.is_connected(_on_run_ended):
		GameManager.run_ended.connect(_on_run_ended)
	if not GameManager.wave_changed.is_connected(_on_wave_changed):
		GameManager.wave_changed.connect(_on_wave_changed)
	if not GameManager.health_changed.is_connected(_on_health_changed):
		GameManager.health_changed.connect(_on_health_changed)
	if not GameManager.meta_changed.is_connected(_on_meta_changed):
		GameManager.meta_changed.connect(_on_meta_changed)
	if player and player.has_signal("health_updated") and not player.health_updated.is_connected(_on_health_changed):
		player.health_updated.connect(_on_health_changed)

	if level_runner and level_runner.has_signal("step_started"):
		if not level_runner.step_started.is_connected(_on_step_started):
			level_runner.step_started.connect(_on_step_started)

	# Last pilot (or PLAYER1) is restored in GameManager; picker only if that fails.
	if GameManager.has_active_profile():
		_show_menu()
	else:
		_show_pilot_select()
	if camera:
		camera.make_current()

func _setup_environment() -> void:
	# Soft bloom so HDR-ish polygon colors (RGB > 1) read as neon glow.
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_normalized = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	env.glow_bloom = 0.22
	env.glow_hdr_threshold = 0.85
	env.glow_hdr_scale = 1.4
	env.set_glow_level(1, 1.0)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.7)
	env.set_glow_level(4, 0.4)
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

## Park HP / score / CDs in the leftover screen margins
## ((100 − ARENA_WIDTH_PERCENT) / 2, e.g. 15% at 70% arena).
func _layout_run_hud() -> void:
	if hud == null:
		return
	var vp := get_viewport_rect().size
	_hud_last_vp = vp
	var pad := 8.0
	var gutter := vp.x * (100.0 - Playfield.ARENA_WIDTH_PERCENT) * 0.005
	var left_w := maxf(120.0, gutter - pad * 2.0)
	var right_w := left_w
	_hud_bar_w = maxf(96.0, left_w - 16.0)

	if _hud_hp_plate:
		_hud_hp_plate.custom_minimum_size = Vector2(left_w, 102.0)
		_hud_hp_plate.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_hud_hp_plate.position = Vector2(pad, pad)
		_hud_hp_plate.size = Vector2(left_w, 102.0)
	if health_label:
		health_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
		health_label.position = Vector2(pad + 6.0, pad + 4.0)
		health_label.size = Vector2(left_w - 12.0, 24.0)
		health_label.add_theme_font_size_override("font_size", 16)
	if _hp_bar_bg:
		_hp_bar_bg.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_hp_bar_bg.position = Vector2(pad + 8.0, pad + 32.0)
		_hp_bar_bg.size = Vector2(_hud_bar_w, 9.0)
	if _hp_bar_fill:
		_hp_bar_fill.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_hp_bar_fill.position = Vector2(pad + 8.0, pad + 32.0)
		_hp_bar_fill.size.y = 9.0
	if _stats_label:
		_stats_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_stats_label.position = Vector2(pad + 6.0, pad + 44.0)
		_stats_label.size = Vector2(left_w - 12.0, 52.0)
		_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	if _hud_score_plate:
		_hud_score_plate.custom_minimum_size = Vector2(right_w, 78.0)
		_hud_score_plate.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_hud_score_plate.position = Vector2(-pad - right_w, pad)
		_hud_score_plate.size = Vector2(right_w, 78.0)
	if score_label:
		score_label.offset_left = -pad - right_w + 4.0
		score_label.offset_right = -pad - 4.0
		score_label.offset_top = pad + 4.0
		score_label.offset_bottom = pad + 28.0
		score_label.add_theme_font_size_override("font_size", 16)
	if sector_label:
		sector_label.offset_left = -pad - right_w + 4.0
		sector_label.offset_right = -pad - 4.0
		sector_label.offset_top = pad + 28.0
		sector_label.offset_bottom = pad + 46.0
	if diff_label:
		diff_label.offset_left = -pad - right_w + 4.0
		diff_label.offset_right = -pad - 4.0
		diff_label.offset_top = pad + 46.0
		diff_label.offset_bottom = pad + 64.0

	var wave_w := clampf(vp.x - gutter * 2.0 - 24.0, 160.0, 240.0)
	if _hud_wave_plate:
		_hud_wave_plate.custom_minimum_size = Vector2(wave_w, 32.0)
		_hud_wave_plate.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_hud_wave_plate.position = Vector2(-wave_w * 0.5, pad)
		_hud_wave_plate.size = Vector2(wave_w, 32.0)
	if wave_label:
		wave_label.offset_left = -wave_w * 0.5 + 4.0
		wave_label.offset_right = wave_w * 0.5 - 4.0
		wave_label.offset_top = pad + 2.0
		wave_label.offset_bottom = pad + 28.0
		wave_label.add_theme_font_size_override("font_size", 16)

	# Shield / arc: screen bottom-left (player corner), left 15% gutter.
	# Set anchors + offsets only — never .position (that jumps them off-screen).
	var cd_x := pad + 6.0
	_pin_bottom_left(_overdrive_label, cd_x, 96.0, left_w - 10.0, 16.0)
	_pin_bottom_left(_overdrive_bg, cd_x, 78.0, _hud_bar_w, 10.0)
	_pin_bottom_left(_overdrive_fill, cd_x, 78.0, _hud_bar_w, 10.0)
	_pin_bottom_left(_shield_label, cd_x, 54.0, left_w - 10.0, 16.0)
	_pin_bottom_left(_shield_bg, cd_x, 36.0, _hud_bar_w, 10.0)
	_pin_bottom_left(_shield_fill, cd_x, 36.0, _hud_bar_w, 10.0)


func _build_extra_hud() -> void:
	_hud_hp_plate = UiChromeScr.make_hud_plate(Vector2(180, 102), Color(0.3, 0.9, 1.15, 0.6))
	_hud_hp_plate.name = "HudPlate"
	hud.add_child(_hud_hp_plate)
	hud.move_child(_hud_hp_plate, 0)

	_hud_score_plate = UiChromeScr.make_hud_plate(Vector2(180, 78), Color(1.0, 0.85, 0.35, 0.5))
	_hud_score_plate.name = "ScorePlate"
	_hud_score_plate.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hud.add_child(_hud_score_plate)
	hud.move_child(_hud_score_plate, 0)

	_hud_wave_plate = UiChromeScr.make_hud_plate(Vector2(220, 32), Color(0.55, 0.85, 1.1, 0.5))
	_hud_wave_plate.name = "WavePlate"
	_hud_wave_plate.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud.add_child(_hud_wave_plate)
	hud.move_child(_hud_wave_plate, 0)

	_hp_bar_bg = ColorRect.new()
	_hp_bar_bg.name = "HpBarBg"
	_hp_bar_bg.color = Color(0.06, 0.08, 0.12, 0.9)
	hud.add_child(_hp_bar_bg)

	_hp_bar_fill = ColorRect.new()
	_hp_bar_fill.name = "HpBarFill"
	_hp_bar_fill.color = Color(0.35, 0.95, 0.7, 1.0)
	hud.add_child(_hp_bar_fill)

	_stats_label = Label.new()
	_stats_label.name = "WeaponStats"
	_stats_label.add_theme_font_size_override("font_size", 11)
	_stats_label.add_theme_color_override("font_color", Color(0.72, 0.9, 1.05))
	_stats_label.add_theme_color_override("font_outline_color", Color(0, 0.05, 0.12))
	_stats_label.add_theme_constant_override("outline_size", 3)
	_stats_label.text = "DMG %.0f  RATE %.1f\nREACH %.0f  SPD %.0f" % [
		Balance.BASE_DAMAGE, Balance.BASE_FIRE_RATE,
		Balance.BASE_REACH * Balance.BOLT_SPEED, Balance.PLAYER_MOVE_SPEED
	]
	hud.add_child(_stats_label)

	_shield_bg = _make_cd_bar("ShieldCdBg", Color(0.06, 0.08, 0.12, 0.9), Vector2(8, 120))
	_shield_fill = _make_cd_bar("ShieldCdFill", Color(0.55, 1.3, 1.8, 1.0), Vector2(8, 120))
	_shield_label = _make_cd_label("ShieldLabel", Color(0.65, 1.45, 1.9), Vector2(8, 104))
	_overdrive_bg = _make_cd_bar("OverdriveCdBg", Color(0.06, 0.08, 0.12, 0.9), Vector2(8, 152))
	_overdrive_fill = _make_cd_bar("OverdriveCdFill", Color(1.35, 0.95, 0.4, 1.0), Vector2(8, 152))
	_overdrive_label = _make_cd_label("OverdriveLabel", Color(1.3, 1.0, 0.5), Vector2(8, 136))

func _pin_bottom_left(n: Control, left: float, from_bottom: float, w: float, h: float) -> void:
	if n == null:
		return
	n.visible = true
	n.z_index = 20
	n.anchor_left = 0.0
	n.anchor_right = 0.0
	n.anchor_top = 1.0
	n.anchor_bottom = 1.0
	n.offset_left = left
	n.offset_right = left + w
	n.offset_top = -from_bottom
	n.offset_bottom = -from_bottom + h


func _make_cd_bar(name: String, color: Color, pos: Vector2) -> ColorRect:
	var bar := ColorRect.new()
	bar.name = name
	bar.color = color
	bar.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bar.position = pos
	bar.size = Vector2(160, 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bar)
	return bar

func _make_cd_label(name: String, color: Color, pos: Vector2) -> Label:
	var lbl := Label.new()
	lbl.name = name
	lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	lbl.position = pos
	lbl.size = Vector2(180, 16)
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0.05, 0.12))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(lbl)
	return lbl

func _build_menu_extras() -> void:
	if menu_vbox == null or menu == null:
		return

	# Rebuild layout: panel shell wraps VBox so buttons always sit inside chrome
	_layout_menu_shell()

	# Compact stack so the body holds every action without scrolling.
	menu_vbox.add_theme_constant_override("separation", 6)

	for i in menu_vbox.get_child_count():
		var c := menu_vbox.get_child(i)
		if c is Button and c.name == "StartButton":
			_start_btn = c
			_start_btn.text = "PLAY"
			UiChromeScr.style_primary_button(_start_btn)
			break

	_diff_btn = Button.new()
	_diff_btn.name = "DifficultyButton"
	_diff_btn.text = "DIFFICULTY: NORMAL"
	_diff_btn.pressed.connect(_on_easy_toggled)
	UiChromeScr.style_button(_diff_btn)
	var insert_at := 3
	if _start_btn:
		insert_at = _start_btn.get_index() + 1
	menu_vbox.add_child(_diff_btn)
	menu_vbox.move_child(_diff_btn, insert_at)
	_refresh_diff_button()

	var shop_btn := Button.new()
	shop_btn.name = "ShopButton"
	shop_btn.text = "SHOP"
	shop_btn.pressed.connect(_on_shop_pressed)
	UiChromeScr.style_button(shop_btn)
	menu_vbox.add_child(shop_btn)
	menu_vbox.move_child(shop_btn, insert_at + 1)

	var loadout_btn := Button.new()
	loadout_btn.name = "LoadoutButton"
	loadout_btn.text = "LOADOUT"
	loadout_btn.pressed.connect(_on_loadout_pressed)
	UiChromeScr.style_button(loadout_btn)
	menu_vbox.add_child(loadout_btn)
	menu_vbox.move_child(loadout_btn, insert_at + 2)

	var scores_btn := Button.new()
	scores_btn.name = "HighscoreButton"
	scores_btn.text = "HIGHSCORES"
	scores_btn.pressed.connect(_on_highscores_pressed)
	UiChromeScr.style_button(scores_btn)
	menu_vbox.add_child(scores_btn)
	menu_vbox.move_child(scores_btn, insert_at + 3)

	var bosses_btn := Button.new()
	bosses_btn.name = "BossesButton"
	bosses_btn.text = "BOSS PRACTICE"
	bosses_btn.pressed.connect(_on_bosses_pressed)
	UiChromeScr.style_button(bosses_btn)
	menu_vbox.add_child(bosses_btn)

	# Debug cheat only in editor / debug builds — never in release exports.
	if OS.is_debug_build():
		var gold_btn := Button.new()
		gold_btn.name = "GoldButton"
		gold_btn.text = "+1000 GOLD + UNLOCK ALL (debug)"
		gold_btn.pressed.connect(_on_gold_cheat_pressed)
		UiChromeScr.style_button(gold_btn)
		menu_vbox.add_child(gold_btn)

	var switch_btn := Button.new()
	switch_btn.name = "SwitchPilotButton"
	switch_btn.text = "SWITCH PILOT"
	switch_btn.pressed.connect(_on_switch_pilot_pressed)
	UiChromeScr.style_button(switch_btn)
	menu_vbox.add_child(switch_btn)

	# QUIT lives in the panel footer strip (not the body stack).
	var shell := menu.get_node_or_null("MenuShell") as Control
	if shell:
		var footer := CenterContainer.new()
		footer.name = "MenuFooter"
		footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiChromeScr.place_in_footer(footer)
		shell.add_child(footer)
		var quit_btn := Button.new()
		quit_btn.name = "QuitButton"
		quit_btn.text = "QUIT"
		quit_btn.pressed.connect(_quit_game)
		UiChromeScr.style_footer_button(quit_btn, true)
		footer.add_child(quit_btn)

	# Strip leftover labels (title lives in MenuHeader, not the button stack)
	for i in menu_vbox.get_child_count():
		var c := menu_vbox.get_child(i)
		if c is Label:
			c.visible = false
			c.queue_free()

func _style_end_screen() -> void:
	if end_screen == null:
		return
	var retry := end_screen.get_node_or_null("VBox/RetryButton") as Button
	var menu_btn := end_screen.get_node_or_null("VBox/MenuButton") as Button
	if retry:
		UiChromeScr.style_primary_button(retry)
	if menu_btn:
		UiChromeScr.style_button(menu_btn)

func _layout_menu_shell() -> void:
	## Title in header band; compact buttons in body; QUIT in footer strip.
	if menu == null or menu_vbox == null:
		return
	if menu.get_node_or_null("MenuShell") != null:
		return

	var shell := Control.new()
	shell.name = "MenuShell"
	shell.set_anchors_preset(Control.PRESET_CENTER)
	var shell_sz := UiChromeScr.panel_size()
	var shell_w := shell_sz.x
	var shell_h := shell_sz.y
	shell.offset_left = -shell_w * 0.5
	shell.offset_top = -shell_h * 0.5
	shell.offset_right = shell_w * 0.5
	shell.offset_bottom = shell_h * 0.5
	shell.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var panel := UiChromeScr.make_panel_sprite(shell_sz)
	panel.name = "MenuChrome"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_child(panel)

	# Header = title band (wordmark sits lower in the plate)
	var header := CenterContainer.new()
	header.name = "MenuHeader"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiChromeScr.place_in_title_band(header)
	shell.add_child(header)

	var title_lbl: Label = menu_vbox.get_node_or_null("Title") as Label
	if title_lbl:
		menu_vbox.remove_child(title_lbl)
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title_lbl.add_theme_font_size_override("font_size", 26)
		title_lbl.add_theme_constant_override("outline_size", 5)
		title_lbl.text = "NEBULON STRIKE"
		var title_pad := MarginContainer.new()
		title_pad.add_theme_constant_override("margin_top", 10)
		title_pad.add_child(title_lbl)
		header.add_child(title_pad)

	# Body = compact button stack (no scroll — footer holds QUIT)
	var body := CenterContainer.new()
	body.name = "MenuBody"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiChromeScr.place_in_body(body)
	shell.add_child(body)

	var parent := menu_vbox.get_parent()
	if parent:
		parent.remove_child(menu_vbox)
	body.add_child(menu_vbox)

	menu.add_child(shell)
	if menu.get_child_count() > 1:
		menu.move_child(shell, 1)

	menu_vbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_vbox.custom_minimum_size = Vector2(shell_w * (1.0 - 2.0 * UiChromeScr.PANEL_SIDE) - 8.0, 0)
	menu_vbox.add_theme_constant_override("separation", 6)
	menu_vbox.alignment = BoxContainer.ALIGNMENT_CENTER

func _build_pilot_select() -> void:
	## Same panel chrome as title menu — 3 pilot slots + delete confirm.
	_pilot_select = Control.new()
	_pilot_select.name = "PilotSelect"
	_pilot_select.visible = false
	_pilot_select.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pilot_select.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(_pilot_select)

	var shell := Control.new()
	shell.name = "PilotShell"
	shell.set_anchors_preset(Control.PRESET_CENTER)
	var shell_sz := UiChromeScr.panel_size()
	var shell_w := shell_sz.x
	var shell_h := shell_sz.y
	shell.offset_left = -shell_w * 0.5
	shell.offset_top = -shell_h * 0.5
	shell.offset_right = shell_w * 0.5
	shell.offset_bottom = shell_h * 0.5
	shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pilot_select.add_child(shell)

	var panel := UiChromeScr.make_panel_sprite(shell_sz)
	panel.name = "PilotChrome"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_child(panel)

	var header := CenterContainer.new()
	header.name = "PilotHeader"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiChromeScr.place_in_title_band(header)
	shell.add_child(header)

	var title_lbl := Label.new()
	title_lbl.text = "SELECT PILOT"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 26)
	title_lbl.add_theme_color_override("font_color", Color(0.4, 0.95, 1.1))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.5, 0.1, 0.7))
	title_lbl.add_theme_constant_override("outline_size", 5)
	var title_pad := MarginContainer.new()
	title_pad.add_theme_constant_override("margin_top", 10)
	title_pad.add_child(title_lbl)
	header.add_child(title_pad)

	var body := CenterContainer.new()
	body.name = "PilotBody"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiChromeScr.place_in_body(body)
	shell.add_child(body)

	_pilot_list = VBoxContainer.new()
	_pilot_list.name = "PilotList"
	_pilot_list.add_theme_constant_override("separation", 10)
	_pilot_list.alignment = BoxContainer.ALIGNMENT_CENTER
	_pilot_list.custom_minimum_size = Vector2(shell_w * (1.0 - 2.0 * UiChromeScr.PANEL_SIDE) - 8.0, 0)
	body.add_child(_pilot_list)

	var footer := CenterContainer.new()
	footer.name = "PilotFooter"
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiChromeScr.place_in_footer(footer)
	shell.add_child(footer)
	var back_btn := Button.new()
	back_btn.name = "PilotBackButton"
	back_btn.text = "BACK"
	back_btn.pressed.connect(_on_pilot_back_pressed)
	UiChromeScr.style_footer_button(back_btn, false)
	footer.add_child(back_btn)

	# Confirm overlay (hidden until delete).
	_pilot_confirm = Control.new()
	_pilot_confirm.name = "PilotConfirm"
	_pilot_confirm.visible = false
	_pilot_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pilot_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	_pilot_select.add_child(_pilot_confirm)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.06, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_pilot_confirm.add_child(dim)

	var conf_center := CenterContainer.new()
	conf_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pilot_confirm.add_child(conf_center)

	var conf_box := VBoxContainer.new()
	conf_box.add_theme_constant_override("separation", 14)
	conf_box.alignment = BoxContainer.ALIGNMENT_CENTER
	conf_box.custom_minimum_size = Vector2(360, 0)
	conf_center.add_child(conf_box)

	_pilot_confirm_label = Label.new()
	_pilot_confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pilot_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pilot_confirm_label.custom_minimum_size = Vector2(340, 0)
	_pilot_confirm_label.add_theme_font_size_override("font_size", 14)
	_pilot_confirm_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.88))
	_pilot_confirm_label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.04))
	_pilot_confirm_label.add_theme_constant_override("outline_size", 3)
	_pilot_confirm_label.text = "Delete PLAYER1?\nAll progress will be deleted."
	conf_box.add_child(_pilot_confirm_label)

	var conf_row := HBoxContainer.new()
	conf_row.add_theme_constant_override("separation", 12)
	conf_row.alignment = BoxContainer.ALIGNMENT_CENTER
	conf_box.add_child(conf_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "CANCEL"
	cancel_btn.pressed.connect(_on_delete_cancel)
	UiChromeScr.style_button(cancel_btn)
	cancel_btn.custom_minimum_size = Vector2(130, UiChromeScr.BTN_H)
	conf_row.add_child(cancel_btn)

	var del_btn := Button.new()
	del_btn.text = "DELETE"
	del_btn.pressed.connect(_on_delete_confirm)
	UiChromeScr.style_danger_button(del_btn)
	del_btn.custom_minimum_size = Vector2(130, UiChromeScr.BTN_H)
	conf_row.add_child(del_btn)

func _refresh_pilot_list() -> void:
	if _pilot_list == null:
		return
	while _pilot_list.get_child_count() > 0:
		var c := _pilot_list.get_child(0)
		_pilot_list.remove_child(c)
		c.free()

	var summaries: Array = GameManager.get_slot_summaries()
	for entry in summaries:
		var idx: int = int(entry.get("index", 0))
		var used: bool = bool(entry.get("used", false))
		var pname: String = str(entry.get("name", "PLAYER%d" % (idx + 1)))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		_pilot_list.add_child(row)

		var pick := Button.new()
		if used:
			# Furthest story progress (clears); floor at 1 for a brand-new used slot.
			var secs: int = maxi(1, int(entry.get("sectors_cleared", 0)))
			pick.text = "%s - SECTOR %d" % [pname, secs]
			UiChromeScr.style_primary_button(pick)
			pick.pressed.connect(_on_pilot_pick.bind(idx, false))
		else:
			pick.text = "%s - NEW GAME" % pname
			UiChromeScr.style_button(pick)
			pick.pressed.connect(_on_pilot_pick.bind(idx, true))
		# Same width as main-menu body buttons.
		pick.custom_minimum_size = Vector2(UiChromeScr.BTN_W, UiChromeScr.BTN_H)
		row.add_child(pick)

		var del := Button.new()
		del.text = "DEL"
		del.disabled = not used
		if used:
			UiChromeScr.style_danger_button(del)
			del.pressed.connect(_on_pilot_delete_pressed.bind(idx))
		else:
			UiChromeScr.style_button(del)
			del.modulate = Color(0.55, 0.55, 0.6)
		del.custom_minimum_size = Vector2(52, UiChromeScr.BTN_H)
		del.add_theme_font_size_override("font_size", UiChromeScr.BTN_FONT)
		row.add_child(del)

func _show_pilot_select() -> void:
	_resume_game()
	if level_runner:
		level_runner.stop_level()
	GameManager.is_running = false
	GameManager.practice_mode = false
	_end_shown = false
	world.visible = true
	hud.visible = false
	end_screen.visible = false
	if _meta_hub and _meta_hub.has_method("close_hub"):
		_meta_hub.close_hub()
	menu.visible = false
	if _pilot_confirm:
		_pilot_confirm.visible = false
	_pending_delete_slot = -1
	if _pilot_select:
		_pilot_select.visible = true
		if _pilot_select.get_parent():
			_pilot_select.get_parent().move_child(_pilot_select, -1)
	_refresh_pilot_list()
	_set_music_track("menu", -14.0, _music_track != "menu", 1.0)
	if player:
		player.reset_for_run()
		player.global_position = Vector2(0.0, Playfield.PLAYER_Y)

func _on_pilot_pick(index: int, is_new: bool) -> void:
	var ok := false
	if is_new:
		ok = GameManager.create_slot(index)
	else:
		ok = GameManager.select_slot(index)
	if not ok:
		_refresh_pilot_list()
		return
	Sfx.play("start", 0.9)
	_pilot_back_slot = -1
	if _pilot_select:
		_pilot_select.visible = false
	_show_menu()

func _on_pilot_delete_pressed(index: int) -> void:
	if not GameManager.is_slot_used(index):
		return
	_pending_delete_slot = index
	if _pilot_confirm_label:
		var n := GameManager.slot_display_name(index)
		_pilot_confirm_label.text = "Delete %s?\nAll progress will be deleted." % n
	if _pilot_confirm:
		_pilot_confirm.visible = true

func _on_delete_cancel() -> void:
	_pending_delete_slot = -1
	if _pilot_confirm:
		_pilot_confirm.visible = false

func _on_delete_confirm() -> void:
	var idx := _pending_delete_slot
	_pending_delete_slot = -1
	if _pilot_confirm:
		_pilot_confirm.visible = false
	if idx < 0:
		return
	GameManager.delete_slot(idx)
	Sfx.play("hurt", 0.7)
	_refresh_pilot_list()

func _on_switch_pilot_pressed() -> void:
	_pilot_back_slot = GameManager.active_slot
	GameManager.clear_active_profile()
	_show_pilot_select()

func _on_pilot_back_pressed() -> void:
	_pending_delete_slot = -1
	if _pilot_confirm:
		_pilot_confirm.visible = false
	if _pilot_back_slot >= 0 and GameManager.select_slot(_pilot_back_slot):
		_show_menu()

func _build_meta_hub() -> void:
	_meta_hub = MetaHubScript.new()
	_meta_hub.name = "MetaHub"
	ui.add_child(_meta_hub)
	# Ensure hub fills the canvas after entering the tree
	if _meta_hub is Control:
		(_meta_hub as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _meta_hub.has_signal("play_requested"):
		_meta_hub.play_requested.connect(_start_game)
	if _meta_hub.has_signal("boss_practice_requested"):
		_meta_hub.boss_practice_requested.connect(_start_boss_practice)
	if _meta_hub.has_signal("closed_to_title"):
		_meta_hub.closed_to_title.connect(_on_hub_closed)

func _build_pause_menu() -> void:
	_pause_menu = UiChromeScr.build_pause_overlay(ui, _resume_game, _pause_quit_to_menu, _quit_game)

func _setup_music() -> void:
	## Three beds: menu (chime E), game (pulse B), boss (rush D).
	const TRACKS := {
		"menu": "res://assets/sounds/music/loop_menu.wav",
		"game": "res://assets/sounds/music/loop_game.wav",
		"boss": "res://assets/sounds/music/loop_boss.wav",
	}
	_music_streams.clear()
	for key in TRACKS:
		var stream := _load_loop_wav(str(TRACKS[key]))
		if stream:
			_music_streams[key] = stream
	# Fallback: legacy single loop.wav if a track is missing
	if _music_streams.is_empty():
		var legacy := _load_loop_wav("res://assets/sounds/music/loop.wav")
		if legacy:
			_music_streams["menu"] = legacy
			_music_streams["game"] = legacy
			_music_streams["boss"] = legacy
	_music = AudioStreamPlayer.new()
	_music.name = "Music"
	_music.bus = "Master"
	_music.process_mode = Node.PROCESS_MODE_ALWAYS  # keep bed during pause
	add_child(_music)
	if _music_streams.has("menu"):
		_set_music_track("menu", -14.0, true)
		print("[Music] Tracks ready: %s" % ", ".join(PackedStringArray(_music_streams.keys())))
	else:
		push_warning("[Music] No loop files found")

func _load_loop_wav(path: String) -> AudioStreamWAV:
	# Same as Sfx: exported builds must use ResourceLoader (remapped .sample),
	# not load_from_file on the res:// path.
	# Imported music is usually QOA (compress/mode=2) — stream.data is compressed
	# bytes, NOT PCM. loop_end must be sample frames from get_length*mix_rate;
	# data.size() math cuts the loop ~40% early and sounds like a hard jump.
	var stream: AudioStreamWAV = null
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path, "AudioStream")
		if res is AudioStreamWAV:
			stream = (res as AudioStreamWAV).duplicate()
	if stream == null and FileAccess.file_exists(path):
		stream = AudioStreamWAV.load_from_file(path)
	if stream == null:
		push_warning("[Music] Failed to load: %s" % path)
		return null
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	var frames := int(round(stream.get_length() * float(stream.mix_rate)))
	if frames <= 0:
		# Raw PCM fallback only (load_from_file / uncompressed import).
		frames = stream.data.size()
		if stream.format == AudioStreamWAV.FORMAT_16_BITS:
			frames = int(frames / 2)
		if stream.stereo:
			frames = int(frames / 2)
	stream.loop_end = maxi(frames, 1)
	return stream

## Switch bed. `restart` forces a seek-to-start (used when entering a new mode).
func _set_music_track(track: String, volume_db: float = -9.0, restart: bool = true, pitch: float = 1.0) -> void:
	if _music == null:
		return
	if not _music_streams.has(track):
		# Soft fallback chain
		if _music_streams.has("game"):
			track = "game"
		elif not _music_streams.is_empty():
			track = str(_music_streams.keys()[0])
		else:
			return
	var stream: AudioStream = _music_streams[track]
	var same := _music_track == track and _music.stream == stream
	_music.volume_db = volume_db
	_music.pitch_scale = clampf(pitch, 0.85, 1.15)
	if same and _music.playing and not restart:
		return
	_music_track = track
	_music.stream = stream
	_music.play()

func set_boss_music() -> void:
	# Boss bed: slight sector flavor via pitch of the last sector theme.
	var pitch := 1.0
	if GameManager.last_run_practice:
		match GameManager.last_practice_boss:
			"warden":
				pitch = 0.97
			"harbinger":
				pitch = 1.03
			"apex":
				pitch = 1.05
			"nexus":
				pitch = 0.94
			"tyrant":
				pitch = 0.9
			"viscid":
				pitch = 1.06
			"sentinel":
				pitch = 0.95
			"omega":
				pitch = 1.0
	else:
		var sec: Dictionary = GameManager.SECTORS.get(GameManager.selected_sector, {})
		pitch = float(sec.get("music_pitch", 1.0))
	_set_music_track("boss", -8.5, true, pitch)


func _apply_sector_music(sector_id: String) -> void:
	var sec: Dictionary = GameManager.SECTORS.get(sector_id, {})
	var pitch := float(sec.get("music_pitch", 1.0))
	var db := float(sec.get("music_db", -9.0))
	_set_music_track("game", db, true, pitch)

func _refresh_diff_button() -> void:
	if _diff_btn == null:
		return
	var name := GameManager.difficulty_name()
	_diff_btn.text = "DIFFICULTY: %s" % name
	if GameManager.difficulty == 0:
		UiChromeScr.style_button(_diff_btn, Color(0.5, 1.0, 0.7))
	elif GameManager.difficulty == 2:
		UiChromeScr.style_button(_diff_btn, Color(1.0, 0.55, 0.55))
	else:
		UiChromeScr.style_button(_diff_btn)

func _refresh_best_label() -> void:
	# Stats live in HIGHSCORES hub view; nothing to show on title.
	pass

func _on_meta_changed() -> void:
	pass

func _on_highscores_pressed() -> void:
	menu.visible = false
	if _meta_hub and _meta_hub.has_method("open_stats"):
		_meta_hub.open_stats()

func _on_easy_toggled() -> void:
	GameManager.difficulty = (GameManager.difficulty + 1) % 3
	GameManager.save_game()
	_refresh_diff_button()
	Sfx.play("start", 1.2 if GameManager.difficulty == 0 else 0.85)

func _on_shop_pressed() -> void:
	menu.visible = false
	if _meta_hub and _meta_hub.has_method("open_shop"):
		_meta_hub.open_shop()

func _on_loadout_pressed() -> void:
	menu.visible = false
	if _meta_hub and _meta_hub.has_method("open_loadout"):
		_meta_hub.open_loadout()

func _on_bosses_pressed() -> void:
	menu.visible = false
	if _meta_hub and _meta_hub.has_method("open_bosses"):
		_meta_hub.open_bosses()

func _on_gold_cheat_pressed() -> void:
	## Debug: gold + unlock every sector (no need to re-clear for testing).
	GameManager.gold += 1000
	GameManager.unlock_all_sectors()
	# Unlock all loadouts so kits are testable too
	for id in GameManager.get_loadout_list():
		if not GameManager.is_loadout_unlocked(id):
			if not id in GameManager.unlocked_loadouts:
				GameManager.unlocked_loadouts.append(id)
	GameManager.save_game()
	GameManager.meta_changed.emit()
	_refresh_best_label()

func _on_hub_closed() -> void:
	menu.visible = true
	_refresh_diff_button()

func _quit_game() -> void:
	get_tree().paused = false
	get_tree().quit()

func _pause_game() -> void:
	if _paused or not GameManager.is_running:
		return
	# Victory outro already locked the run — Esc here would abort the clear.
	if GameManager.outro_active:
		return
	if end_screen.visible or menu.visible:
		return
	if _meta_hub and _meta_hub.visible:
		return
	_paused = true
	get_tree().paused = true
	if _pause_menu:
		_pause_menu.visible = true
		_pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS
		if _pause_menu.get_parent():
			_pause_menu.get_parent().move_child(_pause_menu, -1)

func _resume_game() -> void:
	if not _paused:
		return
	_paused = false
	get_tree().paused = false
	if _pause_menu:
		_pause_menu.visible = false

func _pause_quit_to_menu() -> void:
	_resume_game()
	if level_runner:
		level_runner.stop_level()
	# Abort run quietly — no end-screen / gold / clear bookkeeping
	GameManager.is_running = false
	GameManager.practice_mode = false
	GameManager.run_won = false
	GameManager.outro_active = false
	_show_menu()

func _process(delta: float) -> void:
	if _shake_time > 0.0 and camera and not _paused:
		_shake_time -= delta
		var t := _shake_time
		camera.position = _cam_base + Vector2(
			randf_range(-_shake_intensity, _shake_intensity),
			randf_range(-_shake_intensity * 0.6, _shake_intensity * 0.6)
		) * clampf(t * 8.0, 0.0, 1.0)
		if _shake_time <= 0.0:
			camera.position = _cam_base

	var vs := get_viewport_rect().size
	if vs != _hud_last_vp:
		_layout_run_hud()

	if GameManager.is_running and player and is_instance_valid(player) and not _paused:
		score_label.text = "SCORE %04d" % GameManager.score
		if "current_health" in player and "max_health" in player:
			_on_health_changed(float(player.current_health), float(player.max_health))
		_update_weapon_stats()
		_update_active_hud()

	if Input.is_action_just_pressed("pause"):
		if _paused:
			_resume_game()
		elif GameManager.is_running and not end_screen.visible and not menu.visible:
			_pause_game()
		elif _pilot_select and _pilot_select.visible and _pilot_confirm and _pilot_confirm.visible:
			_on_delete_cancel()
		elif menu.visible and not (_meta_hub and _meta_hub.visible):
			# Esc on title can also quit fullscreen convenience
			pass

	if Input.is_action_just_pressed("restart"):
		if _paused:
			return
		if _pilot_select and _pilot_select.visible:
			return
		if end_screen.visible:
			# Loss → retry same run; victory → back to map / boss list.
			if GameManager.run_won:
				_on_menu_from_end()
			else:
				_on_retry_from_end()
		elif _meta_hub and _meta_hub.visible:
			if _meta_hub.has_method("close_hub"):
				_meta_hub.close_hub()
			_on_hub_closed()
		elif menu.visible:
			_on_start_pressed()

func _update_weapon_stats() -> void:
	if _stats_label == null or player == null:
		return
	var weapon: Node = player.get_node_or_null("Weapon")
	if weapon == null:
		return
	var pwr := float(weapon.get("damage")) if "damage" in weapon else Balance.BASE_DAMAGE
	var rate := float(weapon.get("fire_rate")) if "fire_rate" in weapon else Balance.BASE_FIRE_RATE
	var reach := float(weapon.get("projectile_lifetime")) if "projectile_lifetime" in weapon else Balance.BASE_REACH
	var spd := float(player.get("move_speed")) if "move_speed" in player else Balance.PLAYER_MOVE_SPEED
	# REACH shown as distance units (lifetime × bolt speed) for a readable "distance" feel
	var bolt_spd := float(weapon.get("projectile_speed")) if "projectile_speed" in weapon else Balance.BOLT_SPEED
	var dist := reach * bolt_spd
	_stats_label.text = "DMG %.0f  RATE %.1f\nREACH %.0f  SPD %.0f" % [
		pwr, rate, dist, spd
	]

## Bottom-left active-item plates: fill = readiness, text = cooldown countdown.
## Plates hide entirely when the shop item isn't owned (level 0).
func _update_active_hud() -> void:
	if player == null or not is_instance_valid(player) or _shield_label == null or _overdrive_label == null:
		return
	var have_shield := GameManager.shop_level("shield") > 0
	var have_od := GameManager.shop_level("plasma_arc") > 0
	# Always keep the two CD slots in the left gutter during a run.
	_shield_bg.visible = true
	_shield_fill.visible = true
	_shield_label.visible = true
	_overdrive_bg.visible = true
	_overdrive_fill.visible = true
	_overdrive_label.visible = true

	var shield_cd := 0.0
	var shield_active := 0.0
	if "shield_cd" in player:
		shield_cd = float(player.shield_cd)
	if "shield_active" in player:
		shield_active = float(player.shield_active)
	var shield_max := 10.0
	if player.has_method("shield_cooldown"):
		shield_max = player.shield_cooldown()
	if not have_shield:
		_shield_label.text = "SHIELD —"
		_shield_fill.color = Color(0.25, 0.35, 0.4, 0.7)
		_shield_fill.size.x = 0.0
	elif shield_active > 0.0:
		_shield_label.text = "SHIELD [1] UP"
		_shield_fill.color = Color(0.6, 1.7, 2.1, 1.0)
		_shield_fill.size.x = _hud_bar_w
	elif shield_cd > 0.0:
		_shield_label.text = "SHIELD [1]  %d" % int(ceil(shield_cd))
		_shield_fill.color = Color(0.35, 0.8, 1.1, 1.0)
		_shield_fill.size.x = _hud_bar_w * (1.0 - shield_cd / maxf(shield_max, 1.0))
	else:
		_shield_label.text = "SHIELD [1]"
		_shield_fill.color = Color(0.55, 1.3, 1.8, 1.0)
		_shield_fill.size.x = _hud_bar_w

	var od_cd := 0.0
	if "overdrive_cd" in player:
		od_cd = float(player.overdrive_cd)
	var od_max := 5.0
	if "OVERDRIVE_COOLDOWN" in player:
		od_max = float(player.OVERDRIVE_COOLDOWN)
	if not have_od:
		_overdrive_label.text = "ARC —"
		_overdrive_fill.color = Color(0.4, 0.3, 0.15, 0.7)
		_overdrive_fill.size.x = 0.0
	elif od_cd > 0.0:
		_overdrive_label.text = "ARC [2]  %d" % int(ceil(od_cd))
		_overdrive_fill.color = Color(0.9, 0.6, 0.2, 1.0)
		_overdrive_fill.size.x = _hud_bar_w * (1.0 - od_cd / maxf(od_max, 1.0))
	else:
		_overdrive_label.text = "ARC [2]"
		_overdrive_fill.color = Color(1.35, 0.95, 0.4, 1.0)
		_overdrive_fill.size.x = _hud_bar_w

func add_screen_shake(intensity: float = 3.0, duration: float = 0.1) -> void:
	_shake_intensity = intensity
	_shake_time = maxf(_shake_time, duration)

func spawn_float_text(world_pos: Vector2, text: String, color: Color = Color(0.6, 1.0, 1.0)) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.z_index = 50
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.1))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var screen := world_pos
	if camera:
		var half := get_viewport_rect().size * 0.5
		screen = (world_pos - camera.get_screen_center_position()) * camera.zoom + half
	lbl.position = screen - Vector2(60, 10)
	lbl.size = Vector2(120, 28)
	ui.add_child(lbl)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 48.0, 0.7)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.7)
	tw.chain().tween_callback(lbl.queue_free)

func on_boss_phase(phase: int, boss_id: String = "") -> void:
	var label := "PHASE %d" % phase
	if phase >= 3:
		label = "PHASE 3 — RAGE"
	elif phase == 2:
		label = "PHASE 2"
	_flash_banner(label, 1.3)
	# TEMPEST never shakes: its phase swaps must read as pure movement, and a
	# camera kick makes the boss look like it teleports.
	if boss_id != "tempest":
		add_screen_shake(5.0, 0.18)


func flash_level_cleared() -> void:
	_flash_banner("LEVEL CLEARED", 1.8)
	add_screen_shake(6.0, 0.2)

func _show_menu() -> void:
	# No pilot loaded → profile screen (boot / after delete active).
	if not GameManager.has_active_profile():
		_show_pilot_select()
		return
	_resume_game()
	if level_runner:
		level_runner.stop_level()
	GameManager.is_running = false
	GameManager.practice_mode = false
	_end_shown = false
	world.visible = true
	hud.visible = false
	end_screen.visible = false
	if _meta_hub and _meta_hub.has_method("close_hub"):
		_meta_hub.close_hub()
	if _pilot_select:
		_pilot_select.visible = false
	menu.visible = true
	_set_music_track("menu", -14.0, _music_track != "menu", 1.0)
	if player:
		player.reset_for_run()
		player.global_position = Vector2(0.0, Playfield.PLAYER_Y)
	_refresh_diff_button()
	_refresh_best_label()

func _prepare_run_player() -> Node:
	var weapon: Node = null
	if player:
		if "max_health" in player:
			player.max_health = GameManager.get_starting_max_health()
		if "move_speed" in player:
			player.move_speed = Balance.PLAYER_MOVE_SPEED
		weapon = player.get_node_or_null("Weapon")
		if weapon:
			# All cannon defaults live in Balance.gd — _ready already applied
			# them; reset_to_base() re-establishes the pristine base stats.
			if weapon.has_method("reset_to_base"):
				weapon.reset_to_base()
		if player.has_method("reset_for_run"):
			player.reset_for_run()
	return weapon

func _begin_hud(launch_name: String) -> void:
	menu.visible = false
	end_screen.visible = false
	if _meta_hub and _meta_hub.has_method("close_hub"):
		_meta_hub.close_hub()
	hud.visible = true
	_end_shown = false
	banner_label.text = ""
	banner_label.modulate.a = 0.0
	wave_label.text = "READY"
	score_label.text = "SCORE 0000"
	sector_label.text = ""
	diff_label.text = "DIFF: %s" % GameManager.difficulty_name()
	if player and "current_health" in player and "max_health" in player:
		player.current_health = player.max_health
	var hp := 100.0
	var max_hp := 100.0
	if player:
		if "current_health" in player:
			hp = float(player.current_health)
		if "max_health" in player:
			max_hp = float(player.max_health)
	_on_health_changed(hp, max_hp)
	_update_weapon_stats()
	_layout_run_hud()
	_update_active_hud()
	_flash_banner(launch_name, 1.1)
	Sfx.play("start")

func _start_game() -> void:
	_resume_game()
	var weapon := _prepare_run_player()
	GameManager.start_run(player, weapon, false)
	var sec: Dictionary = GameManager.SECTORS.get(GameManager.selected_sector, {})
	var launch_name := str(sec.get("name", "NEBULON STRIKE"))
	_begin_hud(launch_name)
	_apply_sector_music(GameManager.selected_sector)
	_apply_sector_bg(GameManager.selected_sector)
	sector_label.text = str(sec.get("name", "SECTOR"))
	if level_runner and level_runner.has_method("start_level"):
		level_runner.start_level(world, player, GameManager.selected_sector)

func _apply_sector_bg(sector_id: String) -> void:
	var bg := world.get_node_or_null("Background") if world else null
	if bg and bg.has_method("set_sector_theme"):
		bg.set_sector_theme(sector_id)

func _start_boss_practice(boss_id: String) -> void:
	_resume_game()
	var weapon := _prepare_run_player()
	var bid := boss_id.to_lower()
	if bid == "":
		bid = GameManager.last_practice_boss
	GameManager.start_run(player, weapon, true, bid)
	_begin_hud("PRACTICE — %s" % bid.to_upper())
	sector_label.text = "BOSS PRACTICE"
	# Practice is a pure boss fight — use boss bed immediately.
	_set_music_track("boss", -8.5, true)
	var theme := "sector_1"
	match bid:
		"warden":
			theme = "sector_2"
		"harbinger":
			theme = "sector_3"
		"apex":
			theme = "sector_4"
		"nexus":
			theme = "sector_5"
		"tyrant":
			theme = "sector_6"
		"tempest":
			theme = "sector_7"
		"viscid":
			theme = "sector_8"
		"sentinel":
			theme = "sector_9"
		"omega":
			theme = "sector_10"
	_apply_sector_bg(theme)
	if level_runner and level_runner.has_method("start_boss_practice"):
		level_runner.start_boss_practice(world, player, bid)

func _on_start_pressed() -> void:
	# Open map so player can pick sector before launch
	menu.visible = false
	if _meta_hub and _meta_hub.has_method("open_map"):
		_meta_hub.open_map()
	else:
		_start_game()

func _on_run_ended(won: bool) -> void:
	_resume_game()
	if level_runner:
		level_runner.stop_level()
	# Duck current bed on end screen; menu track resumes via _show_menu.
	if _music:
		_music.volume_db = -16.0
	_show_end_screen(won)

func _show_end_screen(won: bool) -> void:
	if _end_shown:
		return
	_end_shown = true

	menu.visible = false
	hud.visible = true
	end_screen.visible = true
	if end_screen.get_parent():
		end_screen.get_parent().move_child(end_screen, -1)

	# practice_mode is cleared in end_run — use last_run_* for UI / routing.
	var practice := GameManager.last_run_practice
	var sec: Dictionary = GameManager.SECTORS.get(GameManager.selected_sector, {})
	var sector_name := str(sec.get("name", "SECTOR"))

	var retry := end_screen.get_node_or_null("VBox/RetryButton") as Button
	var menu_btn := end_screen.get_node_or_null("VBox/MenuButton") as Button

	if won:
		if practice:
			end_title.text = "BOSS DEFEATED"
		elif wave_label and str(wave_label.text).begins_with("BOSS"):
			end_title.text = "BOSS DEFEATED"
		else:
			end_title.text = "%s CLEAR" % sector_name
		end_title.add_theme_color_override("font_color", Color(0.45, 1.0, 0.75))
		# Banner already showed LEVEL CLEARED during boss outro — soft VICTORY here.
		_flash_banner("VICTORY", 1.6)
		add_screen_shake(8.0, 0.25)
		# Completing a run: no Retry — back to the menu you launched from.
		if retry:
			retry.visible = false
		if menu_btn:
			menu_btn.visible = true
			menu_btn.text = "BOSS PRACTICE" if practice else "SECTOR MAP"
	else:
		if practice:
			end_title.text = "PRACTICE FAIL"
		elif GameManager.selected_sector == "overtime":
			end_title.text = "OVERTIME END"
		else:
			end_title.text = "SIGNAL LOST"
		end_title.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45))
		_flash_banner("DEFEATED", 1.5)
		Sfx.play("defeat")
		# Death: Retry restarts the same mode; Menu returns to its hub.
		if retry:
			retry.visible = true
			retry.text = "RETRY"
		if menu_btn:
			menu_btn.visible = true
			menu_btn.text = "BOSS PRACTICE" if practice else "SECTOR MAP"

	var best_note := ""
	if GameManager.score >= GameManager.best_score and GameManager.best_score > 0 and not practice:
		best_note = "\n★ NEW BEST ★"
	end_stats.text = "Score: %d%s\nKills: %d\nUpgrades: %d\nGold: %d\nBest: %d\nClears: %d" % [
		GameManager.score,
		best_note,
		GameManager.enemies_killed,
		GameManager.upgrades_taken,
		GameManager.gold,
		GameManager.best_score,
		GameManager.sectors_cleared,
	]
	if end_hint:
		end_hint.visible = false
		end_hint.text = ""
	_refresh_best_label()

func _on_menu_from_end() -> void:
	# Always land in the hub you launched from (map or boss practice), not bare title.
	var practice := GameManager.last_run_practice
	_show_menu()
	if _meta_hub == null:
		return
	if practice and _meta_hub.has_method("open_bosses"):
		_meta_hub.open_bosses()
	elif _meta_hub.has_method("open_map"):
		_meta_hub.open_map()

func _on_retry_from_end() -> void:
	# Restart whatever was just played (sector run or the same practice boss).
	if GameManager.last_run_practice:
		_start_boss_practice(GameManager.last_practice_boss)
	else:
		_start_game()

func _on_wave_changed(_index: int, _total: int, label: String) -> void:
	wave_label.text = label
	_flash_banner(label, 1.0)

func _on_step_started(_index: int, _total: int, label: String) -> void:
	wave_label.text = label

func _on_health_changed(current: float, maximum: float) -> void:
	health_label.text = "HP %d / %d" % [int(current), int(maximum)]
	if _hp_bar_fill and maximum > 0.0:
		var ratio := clampf(current / maximum, 0.0, 1.0)
		_hp_bar_fill.size.x = _hud_bar_w * ratio
		if ratio > 0.5:
			_hp_bar_fill.color = Color(0.35, 0.95, 0.7)
		elif ratio > 0.25:
			_hp_bar_fill.color = Color(1.0, 0.85, 0.3)
		else:
			_hp_bar_fill.color = Color(1.0, 0.35, 0.35)

func _flash_banner(text: String, duration: float = 1.0) -> void:
	if banner_label == null:
		return
	banner_label.text = text
	banner_label.modulate.a = 1.0
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_interval(duration * 0.6)
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, duration * 0.4)
