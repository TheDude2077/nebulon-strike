extends Node2D

## Playfield-scoped arena backdrop: fills the corridor between neon rails.
## Procedural stars / rails / color blooms only — no PNG background plates.
## Call set_sector_theme() on sector launch.

var stars_far: Array[Dictionary] = []
var stars_mid: Array[Dictionary] = []
var stars_near: Array[Dictionary] = []
var dust: Array[Dictionary] = []
var grid_offset: float = 0.0
var nebula_phase: float = 0.0
var rail_pulse: float = 0.0
var scroll_speed: float = 70.0
var active: bool = true

## Active theme (set via set_sector_theme).
var theme_id: String = "sector_1"
var theme_tint: Color = Color(1.0, 1.0, 1.0, 1.0)
var _space_col: Color = Color(0.008, 0.01, 0.035, 1.0)
var _rail_core: Color = Color(0.45, 1.3, 1.6)
var _rail_mid: Color = Color(0.2, 0.75, 1.2)
var _rail_outer: Color = Color(0.1, 0.4, 0.9)
var _grid_col: Color = Color(0.2, 0.75, 1.0)
var _star_col: Color = Color(0.65, 0.88, 1.15)
var _dust_col: Color = Color(0.5, 0.85, 1.0)
var _accent_col: Color = Color(1.2, 0.25, 0.95)
var _blob_a: Color = Color(0.45, 0.1, 0.7, 0.07)
var _blob_b: Color = Color(0.08, 0.4, 0.7, 0.06)
var _blob_c: Color = Color(0.2, 0.65, 1.0, 0.045)
var _scroll_mult: float = 1.0
var _star_speed_mult: float = 1.0

## Arena width the field fills (rails hug the playable edge + margin).
var _field_half_w: float = 320.0
var _field_top: float = -400.0
var _field_bottom: float = 400.0

## Per-sector look table — unique tint, rails, tempo.
const THEMES := {
	"sector_1": {
		# The Approach — calm blue approach corridor
		"tint": Color(1.0, 1.02, 1.08, 1.0),
		"space": Color(0.008, 0.012, 0.04, 1.0),
		"rail_core": Color(0.45, 1.3, 1.6),
		"rail_mid": Color(0.2, 0.75, 1.2),
		"rail_outer": Color(0.1, 0.4, 0.9),
		"grid": Color(0.2, 0.75, 1.0),
		"star": Color(0.65, 0.88, 1.15),
		"dust": Color(0.5, 0.85, 1.0),
		"accent": Color(0.4, 1.1, 1.4),
		"blob_a": Color(0.35, 0.15, 0.75, 0.07),
		"blob_b": Color(0.1, 0.45, 0.75, 0.06),
		"blob_c": Color(0.25, 0.7, 1.0, 0.05),
		"scroll": 1.0,
		"stars": 1.0,
	},
	"sector_2": {
		# Deep Grid — cooler violet
		"tint": Color(0.88, 0.82, 1.18, 1.0),
		"space": Color(0.015, 0.01, 0.045, 1.0),
		"rail_core": Color(0.7, 0.55, 1.5),
		"rail_mid": Color(0.45, 0.35, 1.1),
		"rail_outer": Color(0.25, 0.15, 0.7),
		"grid": Color(0.55, 0.4, 1.1),
		"star": Color(0.85, 0.75, 1.25),
		"dust": Color(0.7, 0.55, 1.1),
		"accent": Color(1.1, 0.45, 1.3),
		"blob_a": Color(0.55, 0.15, 0.85, 0.09),
		"blob_b": Color(0.25, 0.2, 0.75, 0.07),
		"blob_c": Color(0.5, 0.35, 1.0, 0.05),
		"scroll": 0.92,
		"stars": 0.9,
	},
	"sector_3": {
		# Void Edge — sparse cyan void, faster drift
		"tint": Color(0.72, 1.08, 1.15, 1.0),
		"space": Color(0.004, 0.02, 0.03, 1.0),
		"rail_core": Color(0.3, 1.45, 1.35),
		"rail_mid": Color(0.15, 0.9, 0.85),
		"rail_outer": Color(0.05, 0.45, 0.5),
		"grid": Color(0.15, 1.0, 0.9),
		"star": Color(0.55, 1.1, 1.05),
		"dust": Color(0.4, 1.0, 0.85),
		"accent": Color(0.35, 1.4, 1.0),
		"blob_a": Color(0.1, 0.55, 0.55, 0.06),
		"blob_b": Color(0.05, 0.7, 0.65, 0.05),
		"blob_c": Color(0.2, 0.95, 0.85, 0.04),
		"scroll": 1.18,
		"stars": 1.25,
	},
	"sector_4": {
		# Core Breach — warm red-orange pressure
		"tint": Color(1.2, 0.88, 0.72, 1.0),
		"space": Color(0.03, 0.01, 0.012, 1.0),
		"rail_core": Color(1.5, 0.65, 0.35),
		"rail_mid": Color(1.1, 0.4, 0.25),
		"rail_outer": Color(0.65, 0.15, 0.1),
		"grid": Color(1.1, 0.45, 0.25),
		"star": Color(1.15, 0.85, 0.55),
		"dust": Color(1.1, 0.55, 0.3),
		"accent": Color(1.5, 0.35, 0.2),
		"blob_a": Color(0.9, 0.2, 0.1, 0.09),
		"blob_b": Color(0.7, 0.25, 0.08, 0.07),
		"blob_c": Color(1.1, 0.5, 0.2, 0.05),
		"scroll": 1.12,
		"stars": 1.05,
	},
	"sector_5": {
		# Singularity — violet/magenta collapse
		"tint": Color(1.0, 0.68, 1.25, 1.0),
		"space": Color(0.02, 0.005, 0.04, 1.0),
		"rail_core": Color(1.35, 0.4, 1.55),
		"rail_mid": Color(0.9, 0.25, 1.15),
		"rail_outer": Color(0.45, 0.1, 0.7),
		"grid": Color(1.0, 0.35, 1.2),
		"star": Color(1.1, 0.7, 1.3),
		"dust": Color(1.0, 0.45, 1.15),
		"accent": Color(1.5, 0.3, 1.2),
		"blob_a": Color(0.7, 0.1, 0.85, 0.1),
		"blob_b": Color(0.4, 0.05, 0.7, 0.08),
		"blob_c": Color(0.95, 0.3, 1.1, 0.06),
		"scroll": 0.85,
		"stars": 0.95,
	},
	"sector_6": {
		# The Throne — cold white omega core, fast engine-room scroll
		"tint": Color(1.15, 1.18, 1.26, 1.0),
		"space": Color(0.012, 0.016, 0.036, 1.0),
		"rail_core": Color(1.5, 1.55, 1.85),
		"rail_mid": Color(0.95, 1.0, 1.4),
		"rail_outer": Color(0.45, 0.5, 0.9),
		"grid": Color(0.85, 0.95, 1.35),
		"star": Color(1.2, 1.25, 1.5),
		"dust": Color(1.0, 1.1, 1.45),
		"accent": Color(1.45, 1.5, 1.85),
		"blob_a": Color(0.5, 0.65, 1.15, 0.07),
		"blob_b": Color(0.3, 0.4, 0.95, 0.06),
		"blob_c": Color(0.8, 0.9, 1.45, 0.05),
		"scroll": 1.22,
		"stars": 1.1,
	},
	"sector_7": {
		# Ion Storm — electric blue crackle
		"tint": Color(0.9, 1.15, 1.45, 1.0),
		"space": Color(0.008, 0.018, 0.05, 1.0),
		"rail_core": Color(0.55, 0.95, 1.75),
		"rail_mid": Color(0.35, 0.7, 1.4),
		"rail_outer": Color(0.12, 0.3, 0.8),
		"grid": Color(0.45, 0.85, 1.55),
		"star": Color(0.85, 1.25, 1.7),
		"dust": Color(0.5, 0.9, 1.5),
		"accent": Color(0.65, 1.05, 1.9),
		"blob_a": Color(0.15, 0.45, 1.0, 0.08),
		"blob_b": Color(0.25, 0.6, 1.3, 0.06),
		"blob_c": Color(0.4, 0.85, 1.6, 0.05),
		"scroll": 1.06,
		"stars": 1.02,
	},
	"sector_8": {
		# The Slime Pit — toxic green goo, slow drippy scroll
		"tint": Color(0.82, 1.12, 0.88, 1.0),
		"space": Color(0.01, 0.028, 0.018, 1.0),
		"rail_core": Color(0.5, 1.45, 0.5),
		"rail_mid": Color(0.25, 0.9, 0.45),
		"rail_outer": Color(0.1, 0.45, 0.3),
		"grid": Color(0.25, 1.0, 0.55),
		"star": Color(0.7, 1.15, 0.8),
		"dust": Color(0.55, 1.05, 0.7),
		"accent": Color(0.5, 1.55, 0.6),
		"blob_a": Color(0.3, 0.7, 0.3, 0.08),
		"blob_b": Color(0.15, 0.6, 0.35, 0.07),
		"blob_c": Color(0.3, 0.85, 0.5, 0.05),
		"scroll": 0.9,
		"stars": 0.88,
	},
	"sector_9": {
		# Abyss — deep indigo deep-water, slow sink scroll
		"tint": Color(0.7, 0.78, 1.15, 1.0),
		"space": Color(0.012, 0.012, 0.045, 1.0),
		"rail_core": Color(0.85, 0.55, 1.6),
		"rail_mid": Color(0.45, 0.3, 1.1),
		"rail_outer": Color(0.18, 0.1, 0.55),
		"grid": Color(0.7, 0.5, 1.4),
		"star": Color(0.75, 0.7, 1.25),
		"dust": Color(0.6, 0.5, 1.2),
		"accent": Color(0.9, 0.6, 1.7),
		"blob_a": Color(0.35, 0.18, 0.7, 0.08),
		"blob_b": Color(0.2, 0.15, 0.65, 0.06),
		"blob_c": Color(0.45, 0.3, 0.9, 0.05),
		"scroll": 0.95,
		"stars": 0.8,
	},
	"sector_10": {
		# Omega Core — white-hot engine room, blazing scroll
		"tint": Color(1.2, 1.12, 0.95, 1.0),
		"space": Color(0.03, 0.02, 0.015, 1.0),
		"rail_core": Color(1.55, 1.35, 0.75),
		"rail_mid": Color(1.2, 0.9, 0.45),
		"rail_outer": Color(0.7, 0.4, 0.2),
		"grid": Color(1.3, 1.05, 0.55),
		"star": Color(1.35, 1.2, 0.85),
		"dust": Color(1.2, 0.95, 0.5),
		"accent": Color(1.55, 1.3, 0.6),
		"blob_a": Color(0.9, 0.55, 0.2, 0.09),
		"blob_b": Color(0.7, 0.35, 0.15, 0.07),
		"blob_c": Color(1.1, 0.85, 0.4, 0.05),
		"scroll": 1.28,
		"stars": 1.15,
	},
	"overtime": {
		# Endless drift — pink-violet haze, faster scroll
		"tint": Color(1.08, 0.78, 1.0, 1.0),
		"space": Color(0.02, 0.01, 0.03, 1.0),
		"rail_core": Color(1.3, 0.55, 1.2),
		"rail_mid": Color(0.95, 0.4, 0.9),
		"rail_outer": Color(0.5, 0.15, 0.55),
		"grid": Color(1.05, 0.45, 0.95),
		"star": Color(1.1, 0.8, 1.05),
		"dust": Color(1.0, 0.55, 0.9),
		"accent": Color(1.4, 0.5, 0.95),
		"blob_a": Color(0.75, 0.2, 0.55, 0.08),
		"blob_b": Color(0.5, 0.15, 0.6, 0.06),
		"blob_c": Color(1.0, 0.4, 0.8, 0.05),
		"scroll": 1.3,
		"stars": 1.15,
	},
}

func _ready() -> void:
	randomize()
	z_index = -20
	# Field follows the arena bounds (rails sit ~20px outside the playable edge).
	_field_half_w = Playfield.RIGHT_BOUND + 20.0
	_field_top = Playfield.TOP_BOUND - 180.0
	_field_bottom = Playfield.BOTTOM_BOUND + 80.0
	# Stars only inside / near the corridor
	var xspan := _field_half_w - 8.0
	var n_far := 70
	var n_mid := 45
	var n_near := 36
	var n_dust := 28
	for i in n_far:
		stars_far.append({
			"pos": Vector2(randf_range(-xspan, xspan), randf_range(_field_top, _field_bottom)),
			"speed": randf_range(6.0, 18.0),
			"size": randf_range(0.5, 1.2),
			"bright": randf_range(0.25, 0.6),
			"tw": randf() * TAU,
		})
	for i in n_mid:
		stars_mid.append({
			"pos": Vector2(randf_range(-xspan, xspan), randf_range(_field_top, _field_bottom)),
			"speed": randf_range(24.0, 50.0),
			"size": randf_range(0.9, 1.8),
			"bright": randf_range(0.4, 0.85),
			"tw": randf() * TAU,
		})
	for i in n_near:
		stars_near.append({
			"pos": Vector2(randf_range(-xspan * 0.95, xspan * 0.95), randf_range(_field_top, _field_bottom)),
			"speed": randf_range(65.0, 130.0),
			"size": randf_range(1.4, 2.8),
			"bright": randf_range(0.55, 1.0),
			"tw": randf() * TAU,
			"streak": randf() > 0.8,
		})
	for i in n_dust:
		dust.append({
			"pos": Vector2(randf_range(-xspan * 0.7, xspan * 0.7), randf_range(_field_top, _field_bottom)),
			"speed": randf_range(90.0, 180.0),
			"size": randf_range(0.7, 2.0),
			"a": randf_range(0.08, 0.2),
		})
	set_sector_theme("sector_1")
	queue_redraw()

## Call from Main when a sector / practice boss starts.
func set_sector_theme(sector_id: String) -> void:
	var id := sector_id
	if not THEMES.has(id):
		id = "sector_1"
	theme_id = id
	var t: Dictionary = THEMES[id]
	theme_tint = t.get("tint", Color.WHITE)
	_space_col = t.get("space", Color(0.008, 0.01, 0.035, 1.0))
	_rail_core = t.get("rail_core", Color(0.45, 1.3, 1.6))
	_rail_mid = t.get("rail_mid", Color(0.2, 0.75, 1.2))
	_rail_outer = t.get("rail_outer", Color(0.1, 0.4, 0.9))
	_grid_col = t.get("grid", Color(0.2, 0.75, 1.0))
	_star_col = t.get("star", Color(0.65, 0.88, 1.15))
	_dust_col = t.get("dust", Color(0.5, 0.85, 1.0))
	_accent_col = t.get("accent", Color(1.2, 0.25, 0.95))
	_blob_a = t.get("blob_a", Color(0.45, 0.1, 0.7, 0.07))
	_blob_b = t.get("blob_b", Color(0.08, 0.4, 0.7, 0.06))
	_blob_c = t.get("blob_c", Color(0.2, 0.65, 1.0, 0.045))
	_scroll_mult = float(t.get("scroll", 1.0))
	_star_speed_mult = float(t.get("stars", 1.0))
	queue_redraw()


func _process(delta: float) -> void:
	if not active:
		return
	var mult := (1.0 if GameManager.is_running else 0.32) * _scroll_mult
	grid_offset = fmod(grid_offset + scroll_speed * mult * delta, 40.0)
	nebula_phase += delta * 0.28
	rail_pulse += delta * 2.4

	var xspan := _field_half_w - 8.0
	var sm := mult * _star_speed_mult
	_scroll_layer(stars_far, sm, delta, _field_bottom + 20.0, xspan)
	_scroll_layer(stars_mid, sm, delta, _field_bottom + 20.0, xspan)
	_scroll_layer(stars_near, sm, delta, _field_bottom + 20.0, xspan * 0.95)
	for d in dust:
		d["pos"].y += d["speed"] * sm * delta
		if d["pos"].y > _field_bottom:
			d["pos"].y = _field_top
			d["pos"].x = randf_range(-xspan * 0.7, xspan * 0.7)
	queue_redraw()


func _scroll_layer(layer: Array, mult: float, delta: float, wrap: float, x_span: float) -> void:
	for s in layer:
		s["pos"].y += s["speed"] * mult * delta
		s["tw"] = float(s["tw"]) + delta * 3.0
		if s["pos"].y > wrap:
			s["pos"].y = _field_top
			s["pos"].x = randf_range(-x_span, x_span)


func _draw() -> void:
	var wi := _field_half_w
	var top := _field_top
	var bot := _field_bottom
	var h := bot - top

	# Full deep-space under everything (what peeks past the rails)
	draw_rect(Rect2(-500, -580, 1000, 1160), _space_col)

	# Soft tinted blooms
	var nx := sin(nebula_phase) * 30.0
	var ny := cos(nebula_phase * 0.7) * 20.0
	_draw_soft_blob(Vector2(-40 + nx * 0.4, -100 + ny), 140.0, _blob_a)
	_draw_soft_blob(Vector2(50 - nx * 0.3, 40 - ny * 0.4), 120.0, _blob_b)
	_draw_soft_blob(Vector2(10, -20), 80.0, _blob_c)

	_draw_stars(stars_far, 0.55, false)
	_draw_stars(stars_mid, 0.82, false)
	_draw_stars(stars_near, 1.0, true)

	for d in dust:
		draw_circle(d["pos"], d["size"], Color(_dust_col.r, _dust_col.g, _dust_col.b, d["a"]))

	# Perspective floor grid inside arena
	var y := top + 20.0 + grid_offset
	var y_step := 36.0
	while y < bot - 20.0:
		var t := clampf((y + 200.0) / 500.0, 0.0, 1.0)
		var half := lerpf(90.0, wi * 0.92, t)
		var alpha := 0.018 + 0.04 * t * (0.5 + 0.5 * sin(y * 0.03 + rail_pulse))
		draw_line(Vector2(-half, y), Vector2(half, y), Color(_grid_col.r, _grid_col.g, _grid_col.b, alpha), 1.0)
		y += y_step
	for sx in [-1.0, 1.0]:
		draw_line(
			Vector2(sx * 50, -340),
			Vector2(sx * (wi - 20.0), 440),
			Color(_grid_col.r * 0.7, _grid_col.g * 0.7, _grid_col.b * 0.85, 0.06),
			1.5
		)

	# Neon lane rails (theme-colored)
	var pulse := 0.55 + 0.45 * (0.5 + 0.5 * sin(rail_pulse))
	var rail_core := Color(_rail_core.r, _rail_core.g, _rail_core.b, 0.85 * pulse)
	var rail_mid := Color(_rail_mid.r, _rail_mid.g, _rail_mid.b, 0.35)
	var rail_outer := Color(_rail_outer.r, _rail_outer.g, _rail_outer.b, 0.16)
	for side_i in 2:
		var side: float = -1.0 if side_i == 0 else 1.0
		var x: float = side * wi
		draw_line(Vector2(x + side * 10.0, top + 20.0), Vector2(x + side * 10.0, bot - 20.0), rail_outer, 18.0)
		draw_line(Vector2(x + side * 4.0, top + 20.0), Vector2(x + side * 4.0, bot - 20.0), rail_mid, 8.0)
		draw_line(Vector2(x, top + 20.0), Vector2(x, bot - 20.0), rail_core, 2.5)
		var pip_y: float = fmod(top + 20.0 + rail_pulse * 90.0 * side + grid_offset * 2.0, h) + top
		for k in 4:
			var py: float = pip_y + float(k) * 200.0
			if py > top + 20.0 and py < bot - 20.0:
				draw_circle(Vector2(x, py), 3.5, Color(_rail_core.r, _rail_core.g, _rail_core.b, 0.55))
				draw_circle(Vector2(x, py), 8.0, Color(_rail_mid.r, _rail_mid.g, _rail_mid.b, 0.12))

	var accent := Color(_accent_col.r, _accent_col.g, _accent_col.b, 0.45)
	draw_line(Vector2(-wi, -180), Vector2(-wi + 28, -180), accent, 2.0)
	draw_line(Vector2(-wi, -180), Vector2(-wi, -155), accent, 2.0)
	draw_line(Vector2(wi, -180), Vector2(wi - 28, -180), accent, 2.0)
	draw_line(Vector2(wi, -180), Vector2(wi, -155), accent, 2.0)

	var cy := top + 20.0 + fmod(grid_offset * 1.8, 30.0)
	while cy < bot - 40.0:
		draw_line(Vector2(0, cy), Vector2(0, cy + 11), Color(_grid_col.r, _grid_col.g, _grid_col.b, 0.14), 1.8)
		cy += 30.0

	# Soft edge fade just outside rails (frames the field; outside stays dark)
	var edge := Color(_space_col.r, _space_col.g, _space_col.b, 0.55)
	draw_rect(Rect2(-500, -580, 500 - wi, 1160), edge)
	draw_rect(Rect2(wi, -580, 500 - wi, 1160), edge)
	draw_rect(Rect2(-wi - 40, -580, 40, 1160), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(wi, -580, 40, 1160), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(-500, -580, 1000, 80), Color(0, 0, 0, 0.28))
	draw_rect(Rect2(-500, bot - 40, 1000, 140), Color(0, 0, 0, 0.32))


func _draw_soft_blob(center: Vector2, radius: float, color: Color) -> void:
	for i in 5:
		var t := float(i) / 4.0
		var r := radius * (1.0 - t * 0.55)
		var a := color.a * (1.0 - t) * (1.0 - t)
		draw_circle(center, r, Color(color.r, color.g, color.b, a))


func _draw_stars(layer: Array, alpha_mul: float, allow_streak: bool) -> void:
	for s in layer:
		var tw := 0.7 + 0.3 * sin(float(s["tw"]))
		var a: float = float(s["bright"]) * alpha_mul * tw
		var c := Color(_star_col.r, _star_col.g, _star_col.b, a)
		draw_circle(s["pos"], s["size"], c)
		if float(s["size"]) > 1.7:
			draw_circle(s["pos"], float(s["size"]) * 2.3, Color(c.r, c.g, c.b, a * 0.16))
		if allow_streak and bool(s.get("streak", false)):
			draw_line(
				s["pos"] - Vector2(0, 6),
				s["pos"] + Vector2(0, 10),
				Color(_star_col.r, _star_col.g, _star_col.b, a * 0.32),
				1.0
			)
