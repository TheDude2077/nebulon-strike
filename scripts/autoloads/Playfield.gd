extends Node

## Shared playfield geometry. World origin (0,0) = lane center.
## One knob controls the playable screen percentage: ARENA_WIDTH_PERCENT of
## the play viewport WIDTH. The height keeps the legacy full-height 540px
## span, and the helper Y lines (player home, spawn, portal, leak) follow,
## so every system stays consistent at any screen width.

## ── SINGLE KNOB: playable screen percentage (arena width) ──
const ARENA_WIDTH_PERCENT := 70.0
##        ↑ tune this: 47 ≈ legacy ±300-wide arena at 1280×720
##          (height is always the legacy 540px, already full screen)

## Fixed height (legacy, already full screen at 1280×720): top -220, bottom 320.
const TOP_BOUND := -220.0
const BOTTOM_BOUND := 320.0
## Default / menu / run-start Y (bottom of arena).
const PLAYER_Y := 290.0
const SPAWN_Y := -360.0
const LEAK_Y := 380.0
const PORTAL_Y := -280.0
const SCROLL_SPEED := 60.0

## Arena width scales with the knob: static vars recomputed on resize.
static var LEFT_BOUND := -300.0
static var RIGHT_BOUND := 300.0
## Enemy / pattern lane spread (83% of arena width — legacy ±250 vs ±300).
static var LANE_MIN := -250.0
static var LANE_MAX := 250.0

const LANE_EDGE_FACTOR := 250.0 / 300.0

var _last_view := Vector2.ZERO

func _ready() -> void:
	_recompute()

func _process(_delta: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	if vs != _last_view:
		_recompute()

func _recompute() -> void:
	var vs := get_viewport().get_visible_rect().size
	_last_view = vs
	var half_w := vs.x * ARENA_WIDTH_PERCENT / 100.0 * 0.5
	LEFT_BOUND = -half_w
	RIGHT_BOUND = half_w
	LANE_MIN = -half_w * LANE_EDGE_FACTOR
	LANE_MAX = half_w * LANE_EDGE_FACTOR