extends Control

## Between-run hub: sector map, shop, loadout, boss practice. Built entirely in code.

const UiChromeScr = preload("res://scripts/ui/UiChrome.gd")

signal play_requested
signal boss_practice_requested(boss_id: String)
signal closed_to_title

enum HubView { HIDDEN, MAP, SHOP, LOADOUT, BOSSES, STATS }

const BOSS_PRACTICE := [
	{"id": "overseer", "name": "OVERSEER", "sector": "THE APPROACH"},
	{"id": "warden", "name": "WARDEN", "sector": "DEEP GRID"},
	{"id": "harbinger", "name": "HARBINGER", "sector": "ASTEROID BELT"},
	{"id": "apex", "name": "APEX", "sector": "CORE BREACH"},
	{"id": "nexus", "name": "NEXUS", "sector": "SINGULARITY"},
	{"id": "tyrant", "name": "TYRANT", "sector": "BLACK HOLE"},
	{"id": "tempest", "name": "TEMPEST", "sector": "ION STORM"},
	{"id": "viscid", "name": "VISCID", "sector": "SLIME PIT"},
	{"id": "sentinel", "name": "SENTINEL", "sector": "ABYSS"},
	{"id": "omega", "name": "OMEGA", "sector": "OMEGA CORE"},
]

var _view: HubView = HubView.HIDDEN
var _root: Control
var _title: Label
var _subtitle: Label
var _gold_label: Label
var _content: VBoxContainer
var _back_btn: Button
var _scroll: ScrollContainer
## Keyboard map navigation: ordered sector ids + index of the current pick.
var _map_ids: Array = []
var _map_index: int = -1

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Must set anchors+offsets so this Control actually fills the viewport
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	if not GameManager.meta_changed.is_connected(_on_meta_changed):
		GameManager.meta_changed.connect(_on_meta_changed)

func _build() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.06, 0.88)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	# CenterContainer reliably places the panel in the middle of the screen
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_root = center

	# Same panel shell as title / pause menus.
	var shell_sz := UiChromeScr.panel_size()
	var shell_w := shell_sz.x
	var shell := Control.new()
	shell.custom_minimum_size = shell_sz
	center.add_child(shell)

	var panel := UiChromeScr.make_panel_sprite(shell_sz)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_child(panel)

	# --- Header band: section title only ---
	var header := CenterContainer.new()
	header.name = "HubHeader"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiChromeScr.place_in_title_band(header)
	shell.add_child(header)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color(0.4, 0.95, 1.1))
	_title.add_theme_color_override("font_outline_color", Color(0.5, 0.1, 0.7))
	_title.add_theme_constant_override("outline_size", 5)
	_title.text = "MAP"
	var title_pad := MarginContainer.new()
	title_pad.add_theme_constant_override("margin_top", 8)
	title_pad.add_child(_title)
	header.add_child(title_pad)

	# --- Body box: gold + scrollable content only ---
	var body := VBoxContainer.new()
	body.name = "HubBody"
	UiChromeScr.place_in_body(body)
	body.add_theme_constant_override("separation", 6)
	body.alignment = BoxContainer.ALIGNMENT_BEGIN
	shell.add_child(body)

	_gold_label = Label.new()
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gold_label.add_theme_font_size_override("font_size", 15)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.4))
	body.add_child(_gold_label)

	_subtitle = Label.new()
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 13)
	_subtitle.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9))
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.custom_minimum_size = Vector2(400, 0)
	_subtitle.visible = false
	body.add_child(_subtitle)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	body.add_child(_scroll)

	var body_inner_w := shell_w * (1.0 - 2.0 * UiChromeScr.PANEL_SIDE) - 12.0
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 6)
	_content.custom_minimum_size = Vector2(body_inner_w, 0)
	_scroll.add_child(_content)

	# --- Footer strip: compact BACK at the bottom of the panel art ---
	var footer := CenterContainer.new()
	footer.name = "HubFooter"
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiChromeScr.place_in_footer(footer)
	shell.add_child(footer)

	_back_btn = Button.new()
	_back_btn.text = "BACK"
	_back_btn.pressed.connect(_on_back)
	UiChromeScr.style_footer_button(_back_btn, false)
	footer.add_child(_back_btn)

func _on_meta_changed() -> void:
	if visible:
		_refresh()

func open_map() -> void:
	_view = HubView.MAP
	visible = true
	_refresh()

func open_shop() -> void:
	_view = HubView.SHOP
	visible = true
	_refresh()

func open_loadout() -> void:
	_view = HubView.LOADOUT
	visible = true
	_refresh()

func open_bosses() -> void:
	_view = HubView.BOSSES
	visible = true
	_refresh()

func open_stats() -> void:
	_view = HubView.STATS
	visible = true
	_refresh()

func close_hub() -> void:
	_view = HubView.HIDDEN
	visible = false

func _on_back() -> void:
	close_hub()
	closed_to_title.emit()

func _unhandled_input(event: InputEvent) -> void:
	if _view != HubView.MAP or not visible:
		return
	if event.is_action_pressed("ui_left"):
		_step_map(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_step_map(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_on_launch()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_A:
				_step_map(-1)
				get_viewport().set_input_as_handled()
			KEY_D:
				_step_map(1)
				get_viewport().set_input_as_handled()

## Move map selection by dir (+1 / -1). No wrap — stops at first/last unlocked.
func _step_map(dir: int) -> void:
	if _map_ids.is_empty():
		return
	var n := _map_ids.size()
	var i := _map_index + dir
	while i >= 0 and i < n:
		if GameManager.is_sector_unlocked(str(_map_ids[i])):
			_on_sector_pick(str(_map_ids[i]))
			return
		i += dir

func _refresh() -> void:
	# Gold is for shop / unlocks — hide on map, bosses, and highscores.
	var show_gold := _view in [HubView.SHOP, HubView.LOADOUT]
	_gold_label.visible = show_gold
	if show_gold:
		_gold_label.text = "GOLD  %d" % GameManager.gold
	_clear_content()
	match _view:
		HubView.MAP:
			_build_map()
		HubView.SHOP:
			_build_shop()
		HubView.LOADOUT:
			_build_loadout()
		HubView.BOSSES:
			_build_bosses()
		HubView.STATS:
			_build_stats()
		_:
			pass

func _clear_content() -> void:
	for c in _content.get_children():
		c.queue_free()

func _make_row_button(text: String, enabled: bool = true) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiChromeScr.style_row_button(btn, enabled)
	return btn

func _build_map() -> void:
	## Focused carousel: previous (dim) · current (large) · next (dim/teaser).
	## Full chain of dots was hard to read with 10+ sectors.
	_title.text = "SECTOR MAP"
	_subtitle.text = ""
	_subtitle.visible = false

	# Ensure selection is always a valid unlocked sector
	if not GameManager.is_sector_unlocked(GameManager.selected_sector):
		GameManager.select_sector("sector_1")

	var ids: Array = GameManager.get_sector_list()
	_map_ids = ids
	_map_index = ids.find(GameManager.selected_sector)
	if _map_index < 0:
		_map_index = 0

	var n := ids.size()
	var cur_i := _map_index
	var prev_i := cur_i - 1
	var next_i := cur_i + 1

	# Carousel: dim side cards + large center. Click sides / pips / A-D to move.
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(row)

	if prev_i >= 0:
		row.add_child(_make_sector_card(str(ids[prev_i]), false))
	else:
		row.add_child(_make_sector_card_spacer(false))

	var center_card := _make_sector_card(str(ids[cur_i]), true)
	row.add_child(center_card)
	center_card.pivot_offset = center_card.custom_minimum_size * 0.5
	var tw := center_card.create_tween().set_loops()
	tw.tween_property(center_card, "modulate", Color(1.08, 1.1, 1.15, 1.0), 0.7) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(center_card, "modulate", Color.WHITE, 0.7) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if next_i < n:
		row.add_child(_make_sector_card(str(ids[next_i]), false))
	else:
		row.add_child(_make_sector_card_spacer(false))

	# Progress pips — compact, clickable for unlocked sectors
	var dots := HBoxContainer.new()
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", 6)
	dots.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(dots)
	for i in n:
		var sid := str(ids[i])
		var unlocked: bool = GameManager.is_sector_unlocked(sid)
		var selected: bool = i == cur_i
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(8 if not selected else 14, 8)
		pip.mouse_filter = Control.MOUSE_FILTER_STOP
		if selected:
			var acc := _sector_accent(sid)
			pip.color = Color(acc.r, acc.g, acc.b, 0.95)
		elif unlocked:
			pip.color = Color(0.45, 0.55, 0.65, 0.7)
		else:
			pip.color = Color(0.2, 0.22, 0.28, 0.55)
		if unlocked:
			var pick_id := sid
			pip.gui_input.connect(func(ev: InputEvent):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
					_on_sector_pick(pick_id)
			)
		dots.add_child(pip)

	var play := Button.new()
	play.text = "START MISSION"
	play.pressed.connect(_on_launch)
	UiChromeScr.style_primary_button(play)
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(play)

	# Let A/D / arrows reach _unhandled_input instead of button focus
	if get_viewport():
		get_viewport().gui_release_focus()


func _make_sector_card_spacer(large: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(88 if not large else 168, 120 if not large else 150)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _make_sector_card(id: String, focused: bool) -> Button:
	var sec: Dictionary = GameManager.SECTORS.get(id, {})
	var unlocked: bool = GameManager.is_sector_unlocked(id)
	var accent := _sector_accent(id)
	var order := int(sec.get("order", 0)) + 1
	var num := "∞" if id == "overtime" else str(order)
	var name_s := str(sec.get("name", id))
	var boss_s := str(sec.get("boss", ""))

	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	# Side cards are the only mouse nav (no ◀▶ chrome) — keep them easy to hit.
	btn.custom_minimum_size = Vector2(168 if focused else 88, 150 if focused else 120)
	btn.clip_text = true
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if focused:
		if unlocked:
			btn.text = "%s\n%s\n%s" % [num, name_s, boss_s]
		else:
			btn.text = "???\nLOCKED"
		btn.add_theme_font_size_override("font_size", UiChromeScr.BTN_FONT)
	else:
		btn.text = num if unlocked else "?"
		btn.add_theme_font_size_override("font_size", UiChromeScr.BTN_FONT)
	btn.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.1))
	btn.add_theme_constant_override("outline_size", 3)

	var bg: Color
	var border: Color
	if not unlocked:
		bg = Color(0.05, 0.05, 0.07, 0.88)
		border = Color(0.28, 0.3, 0.34, 0.55)
		btn.add_theme_color_override("font_color", Color(0.4, 0.42, 0.48))
		btn.disabled = true
	elif focused:
		bg = Color(accent.r * 0.1, accent.g * 0.14, accent.b * 0.16, 0.96)
		border = Color(accent.r, accent.g, accent.b, 0.95)
		btn.add_theme_color_override("font_color", Color(0.9, 0.98, 1.1))
	else:
		bg = Color(0.05, 0.08, 0.12, 0.88)
		border = Color(accent.r, accent.g, accent.b, 0.45)
		btn.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9))
		btn.modulate = Color(0.85, 0.85, 0.9, 0.9)

	var rad := 10 if focused else 8
	btn.add_theme_stylebox_override("normal", _card_style(bg, border, 2 if focused else 1, rad))
	btn.add_theme_stylebox_override("hover", _card_style(bg.lightened(0.05), border.lightened(0.15), 2, rad))
	btn.add_theme_stylebox_override("pressed", _card_style(bg.darkened(0.08), border, 2, rad))
	btn.add_theme_stylebox_override("disabled", _card_style(bg, border, 1, rad))

	if unlocked:
		var sid := id
		btn.pressed.connect(func(): _on_sector_pick(sid))
	return btn


func _card_style(bg: Color, border: Color, border_w: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _sector_accent(id: String) -> Color:
	## Match NeonBackground rail identity so the map feels like the run.
	match id:
		"sector_2":
			return Color(0.7, 0.55, 1.35)
		"sector_3":
			return Color(0.3, 1.35, 1.2)
		"sector_4":
			return Color(1.4, 0.6, 0.35)
		"sector_5":
			return Color(1.25, 0.4, 1.45)
		"sector_6":
			return Color(0.9, 0.95, 1.4)
		"sector_7":
			return Color(0.55, 0.95, 1.6)
		"sector_8":
			return Color(0.5, 1.4, 0.55)
		"sector_9":
			return Color(0.6, 0.55, 1.55)
		"sector_10":
			return Color(1.45, 1.2, 0.55)
		"overtime":
			return Color(1.25, 0.55, 1.1)
		_:
			return Color(0.4, 1.15, 1.45)

func _on_sector_pick(id: String) -> void:
	if not GameManager.is_sector_unlocked(id):
		Sfx.play("hurt", 1.4)
		return
	if GameManager.select_sector(id):
		Sfx.play("start", 1.15)
		# meta_changed → _refresh rebuilds map with new selection
	else:
		GameManager.selected_sector = id
		GameManager.save_game()
		GameManager.meta_changed.emit()
		Sfx.play("start", 1.15)

func _on_launch() -> void:
	if not GameManager.is_sector_unlocked(GameManager.selected_sector):
		GameManager.select_sector("sector_1")
	Sfx.play("start")
	close_hub()
	play_requested.emit()

func _build_shop() -> void:
	_title.text = "SHOP"
	_subtitle.text = ""
	_subtitle.visible = false
	for id in GameManager.get_shop_list():
		var cat: Dictionary = GameManager.SHOP_CATALOG[id]
		var lvl := GameManager.shop_level(id)
		var max_l := GameManager.shop_max_level(id)
		var cost := GameManager.shop_cost(id)
		# Name, level, next bonus, cost — no prose about how the shop works.
		var bonuses: Array = cat.get("bonuses", [])
		var n := bonuses.size()
		var cur_b := ""
		var nxt_b := ""
		if n > 0:
			if lvl <= 0:
				cur_b = str(bonuses[0])
			elif lvl >= n:
				cur_b = str(bonuses[n - 1])
			else:
				cur_b = str(bonuses[lvl - 1])
				nxt_b = str(bonuses[lvl])
		var line := "%s (%d/%d)" % [str(cat.get("name", id)), lvl, max_l]
		if not cur_b.is_empty():
			line += "\n%s" % cur_b
		if not nxt_b.is_empty():
			line += " → %s" % nxt_b
		if cost < 0:
			line += "\nMAX"
		else:
			line += "\n%dg" % cost
		var can := GameManager.can_buy_shop(id)
		var btn := _make_row_button(line, can or cost < 0)
		if cost < 0:
			btn.disabled = true
			btn.modulate = Color(0.55, 0.9, 0.65)
		elif not can:
			btn.disabled = true
		var sid := str(id)
		btn.pressed.connect(func(): _on_buy(sid))
		_content.add_child(btn)

func _on_buy(id: String) -> void:
	if GameManager.buy_shop(id):
		Sfx.play("portal", 1.1)
		_refresh()
	else:
		Sfx.play("hurt", 1.4)

func _build_loadout() -> void:
	_title.text = "LOADOUT"
	_subtitle.text = ""
	_subtitle.visible = false
	for id in GameManager.get_loadout_list():
		var kit: Dictionary = GameManager.LOADOUTS[id]
		var unlocked: bool = GameManager.is_loadout_unlocked(id)
		var equipped: bool = str(GameManager.selected_loadout) == str(id)
		var line := str(kit.get("name", id))
		if equipped:
			line = "▶ " + line
		var desc := str(kit.get("desc", "")).strip_edges()
		if not desc.is_empty():
			line += "\n" + desc
		if not unlocked:
			var need_clear := int(kit.get("unlock_clears", 0))
			var price := int(kit.get("unlock_gold", 0))
			line += "\n%dg" % price
			if need_clear > 0:
				line += " · %d clear%s" % [need_clear, "s" if need_clear != 1 else ""]
		var can_unlock: bool = GameManager.can_unlock_loadout(id)
		var btn := _make_row_button(line, unlocked or can_unlock)
		if not unlocked and not can_unlock:
			btn.disabled = true
			btn.modulate = Color(0.55, 0.55, 0.6)
		elif unlocked and equipped:
			btn.add_theme_color_override("font_color", Color(0.5, 1.0, 0.75))
		var lid := str(id)
		btn.pressed.connect(func(): _on_loadout_pick(lid))
		_content.add_child(btn)

func _on_loadout_pick(id: String) -> void:
	if GameManager.is_loadout_unlocked(id):
		if GameManager.equip_loadout(id):
			Sfx.play("start", 1.2)
			_refresh()
	elif GameManager.unlock_loadout(id):
		GameManager.equip_loadout(id)
		Sfx.play("portal", 1.05)
		_refresh()
	else:
		Sfx.play("hurt", 1.4)

func _build_bosses() -> void:
	_title.text = "BOSS PRACTICE"
	_subtitle.text = ""
	_subtitle.visible = false
	for i in BOSS_PRACTICE.size():
		var entry: Dictionary = BOSS_PRACTICE[i]
		var order := i + 1
		var bid := str(entry.get("id", "overseer"))
		if _boss_practice_unlocked(order):
			var line := "%s  ·  %s" % [
				str(entry.get("name", "")),
				str(entry.get("sector", "")),
			]
			var btn := _make_row_button(line, true)
			btn.pressed.connect(func(): _on_boss_practice(bid))
			_content.add_child(btn)
		else:
			var btn := _make_row_button("???", false)
			btn.disabled = true
			btn.modulate = Color(0.55, 0.55, 0.6)
			_content.add_child(btn)

## Boss N (order 1-based) is practiceable only once its own sector is cleared —
## even OVERSEUR waits for a first clear, so the practice list is a trophy case.
func _boss_practice_unlocked(order: int) -> bool:
	return ("sector_%d" % order) in GameManager.cleared_sectors

func _on_boss_practice(boss_id: String) -> void:
	Sfx.play("start")
	close_hub()
	boss_practice_requested.emit(boss_id)

func _build_stats() -> void:
	## Career records + multi-pilot board + sector checklist.
	## Dropped settings (map / loadout / difficulty) and wallet gold — those live elsewhere.
	_title.text = "HIGHSCORES"
	var pilot := GameManager.profile_name if GameManager.profile_name != "" else "PILOT"
	_subtitle.text = pilot
	_subtitle.visible = true

	_add_stats_section("CAREER")
	_add_stat_row("BEST SCORE", _fmt_score(GameManager.best_score), true)
	var story_total := _story_sector_count()
	_add_stat_row("SECTORS", "%d / %d" % [GameManager.sectors_cleared, story_total])
	_add_stat_row("FURTHEST", _furthest_sector_label())
	var ships := GameManager.unlocked_loadouts.size()
	var ship_total := GameManager.LOADOUTS.size()
	_add_stat_row("SHIPS", "%d / %d" % [ships, ship_total])

	_add_stats_spacer(6)
	_add_stats_section("ALL PILOTS")
	_add_pilot_leaderboard()

	_add_stats_spacer(6)
	_add_stats_section("SECTORS CLEARED")
	_add_sector_checklist()


func _story_sector_count() -> int:
	var n := 0
	for id in GameManager.SECTORS:
		if str(id).begins_with("sector_"):
			n += 1
	return n


func _furthest_sector_label() -> String:
	var best_order := -1
	var best_name := "—"
	for sid in GameManager.cleared_sectors:
		var sec: Dictionary = GameManager.SECTORS.get(str(sid), {})
		var order := int(sec.get("order", -1))
		if order > best_order:
			best_order = order
			best_name = str(sec.get("name", str(sid))).to_upper()
	return best_name


func _fmt_score(n: int) -> String:
	## Thin thousands separator for readability (12450 → 12 450).
	if n < 0:
		n = 0
	var s := str(n)
	var out := ""
	var i := s.length()
	while i > 3:
		out = " " + s.substr(i - 3, 3) + out
		i -= 3
	out = s.substr(0, i) + out
	return out


func _add_stats_spacer(px: int = 8) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, px)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(spacer)


func _add_stats_section(title: String) -> void:
	var lbl := Label.new()
	lbl.text = title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0, 0.85))
	lbl.add_theme_color_override("font_outline_color", Color(0.15, 0.05, 0.3, 0.6))
	lbl.add_theme_constant_override("outline_size", 2)
	_content.add_child(lbl)


func _add_stat_row(label: String, value: String, highlight: bool = false) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var left := Label.new()
	left.text = label
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	left.custom_minimum_size = Vector2(130, 0)
	left.add_theme_font_size_override("font_size", 14)
	left.add_theme_color_override("font_color", Color(0.65, 0.75, 0.88))

	var right := Label.new()
	right.text = value
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_font_size_override("font_size", 15 if highlight else 14)
	if highlight:
		right.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
		right.add_theme_color_override("font_outline_color", Color(0.35, 0.2, 0.05, 0.7))
		right.add_theme_constant_override("outline_size", 2)
	else:
		right.add_theme_color_override("font_color", Color(0.9, 0.95, 1.05))

	row.add_child(left)
	row.add_child(right)
	_content.add_child(row)


func _add_pilot_leaderboard() -> void:
	var summaries: Array = GameManager.get_slot_summaries()
	# Rank used pilots by best_score desc; empty slots trail in slot order.
	var ranked: Array = summaries.duplicate()
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var au := bool(a.get("used", false))
		var bu := bool(b.get("used", false))
		if au != bu:
			return au  # used first
		if not au:
			return int(a.get("index", 0)) < int(b.get("index", 0))
		var ascore := int(a.get("best_score", 0))
		var bscore := int(b.get("best_score", 0))
		if ascore != bscore:
			return ascore > bscore
		return int(a.get("sectors_cleared", 0)) > int(b.get("sectors_cleared", 0))
	)

	var place := 0
	for entry in ranked:
		var used := bool(entry.get("used", false))
		var pname := str(entry.get("name", "PLAYER?"))
		var is_active := used and int(entry.get("index", -1)) == GameManager.active_slot

		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var rank_l := Label.new()
		rank_l.custom_minimum_size = Vector2(22, 0)
		rank_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rank_l.add_theme_font_size_override("font_size", 13)

		var name_l := Label.new()
		name_l.text = pname
		name_l.custom_minimum_size = Vector2(90, 0)
		name_l.add_theme_font_size_override("font_size", 13)

		var score_l := Label.new()
		score_l.custom_minimum_size = Vector2(70, 0)
		score_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		score_l.add_theme_font_size_override("font_size", 13)

		var clear_l := Label.new()
		clear_l.custom_minimum_size = Vector2(36, 0)
		clear_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		clear_l.add_theme_font_size_override("font_size", 12)

		var color := Color(0.75, 0.82, 0.92)
		if used:
			place += 1
			rank_l.text = str(place)
			score_l.text = _fmt_score(int(entry.get("best_score", 0)))
			clear_l.text = "S%d" % int(entry.get("sectors_cleared", 0))
			if is_active:
				color = Color(0.55, 1.0, 0.85)
				name_l.text = pname + " ●"
			elif place == 1 and int(entry.get("best_score", 0)) > 0:
				color = Color(1.0, 0.88, 0.4)
		else:
			rank_l.text = "—"
			score_l.text = "—"
			clear_l.text = ""
			color = Color(0.4, 0.45, 0.52)

		rank_l.add_theme_color_override("font_color", color)
		name_l.add_theme_color_override("font_color", color)
		score_l.add_theme_color_override("font_color", color)
		clear_l.add_theme_color_override("font_color", Color(color.r, color.g, color.b, 0.75))

		row.add_child(rank_l)
		row.add_child(name_l)
		row.add_child(score_l)
		row.add_child(clear_l)
		_content.add_child(row)


func _add_sector_checklist() -> void:
	## Two compact columns: checkmark + short sector name.
	var ids: Array = GameManager.get_sector_list()
	var story: Array = []
	for id in ids:
		if str(id).begins_with("sector_"):
			story.append(str(id))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 3)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(grid)

	for sid in story:
		var sec: Dictionary = GameManager.SECTORS.get(sid, {})
		var cleared: bool = sid in GameManager.cleared_sectors
		var nm := str(sec.get("name", sid)).to_upper()
		# Truncate long names so the two-column grid stays tidy.
		if nm.length() > 14:
			nm = nm.substr(0, 13) + "…"
		var mark := "✓" if cleared else "·"
		var lbl := Label.new()
		lbl.text = "%s  %s" % [mark, nm]
		lbl.add_theme_font_size_override("font_size", 12)
		if cleared:
			lbl.add_theme_color_override("font_color", Color(0.55, 0.95, 0.75))
		else:
			lbl.add_theme_color_override("font_color", Color(0.4, 0.45, 0.52))
		grid.add_child(lbl)
