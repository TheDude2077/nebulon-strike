extends Area2D

## Physical upgrade gate. One pick per portal wave voids the rest.

const FxSpritesScr = preload("res://scripts/systems/FxSprites.gd")

@export var speed: float = 95.0
@export var upgrade_type: String = "damage"

var is_triggered: bool = false
var label_text: String = "OVERCHARGE"
## Optional linked siblings (usually all gates in the wave)
var pair_partner: Node = null
var _frame: Sprite2D
var _frame_glow: Sprite2D
var _theme: Color = Color(0.35, 0.85, 1.4)
var _gate_scale: float = 0.495

@onready var visual: Polygon2D = get_node_or_null("Visual")
@onready var inner: Polygon2D = get_node_or_null("Visual/Inner")
@onready var label: Label = $Label
@onready var glow_ring: Polygon2D = get_node_or_null("GlowRing")
@onready var outer: Polygon2D = get_node_or_null("Outer")

signal collected(upgrade_type: String)

## In-run portal balances — cannons (base ~5 dmg × 5/s).
## Damage/rate picks are equal +20% multipliers so relative power never
## drifts as shop + loadout multipliers stack (flat adds would shrink).
##   DMG +20%  ·  TEMPO +20%  ·  REACH +0.15 lifetime (cap 3)
##   HULL / DRIFT — survival & mobility
const UPGRADE_INFO := {
	"damage": {
		"label": "OVERCHARGE",
		"sub": "+20% DMG",
		"color": Color(0.35, 0.85, 1.4),
		"amount": 0.20,
	},
	"fire_rate": {
		"label": "RAPID FIRE",
		"sub": "+20% RATE",
		"color": Color(1.0, 0.75, 0.25),
		"amount": 0.20,
	},
	"range": {
		"label": "REACH",
		"sub": "+RANGE",  # label filled from Balance.REACH_PER_UPGRADE
		"color": Color(0.65, 0.55, 1.35),
		"amount": 0.0,  # unused — Weapon.increase_projectile_range reads Balance
	},
	"health": {
		"label": "HULL",
		"sub": "+30 HP",
		"color": Color(0.35, 1.1, 0.5),
		"amount": 30.0,
	},
	"speed": {
		"label": "DRIFT",
		"sub": "+45 SPD",
		"color": Color(0.7, 0.85, 1.3),
		"amount": 45.0,
	},
}

func _ready() -> void:
	add_to_group("powerup_gates")
	# Above black holes / debris (hazards z≤2) so portal frames never sit behind wells.
	z_index = 10
	monitoring = true
	monitorable = true
	collision_layer = 8
	collision_mask = 1
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_ensure_frame()
	apply_style()

func _ensure_frame() -> void:
	if _frame != null:
		return
	# Hide legacy polygon chrome when HD frame is present
	if visual:
		visual.visible = false
	if glow_ring:
		glow_ring.visible = false
	if outer:
		outer.visible = false
	_gate_scale = FxSpritesScr.display_scale("portal_gate")
	var tex: Texture2D = FxSpritesScr.get_texture("portal_gate")
	_frame_glow = Sprite2D.new()
	_frame_glow.name = "GateGlow"
	_frame_glow.texture = tex
	_frame_glow.scale = Vector2(_gate_scale * 1.08, _gate_scale * 1.08)
	_frame_glow.modulate = Color(1.2, 1.2, 1.3, 0.35)
	_frame_glow.z_index = 0
	add_child(_frame_glow)
	_frame = Sprite2D.new()
	_frame.name = "GateFrame"
	_frame.texture = tex
	_frame.scale = Vector2(_gate_scale, _gate_scale)
	_frame.z_index = 1
	add_child(_frame)
	if label:
		label.z_index = 4

func configure(type: String) -> void:
	upgrade_type = type
	apply_style()

func link_partner(other: Node) -> void:
	pair_partner = other

func apply_style() -> void:
	_ensure_frame()
	var info: Dictionary = UPGRADE_INFO.get(upgrade_type, UPGRADE_INFO["damage"])
	label_text = str(info["label"])
	_theme = info["color"]
	var col: Color = _theme
	if visual:
		visual.color = col
	if inner:
		inner.color = Color(col.r * 0.15, col.g * 0.15, col.b * 0.2, 0.95)
	if glow_ring:
		glow_ring.color = Color(col.r, col.g, col.b, 0.25)
	if _frame:
		# Recolor cyan base frame toward upgrade theme
		_frame.modulate = Color(
			clampf(0.55 + col.r * 0.7, 0.4, 1.5),
			clampf(0.55 + col.g * 0.7, 0.4, 1.5),
			clampf(0.55 + col.b * 0.7, 0.4, 1.5),
			1.0
		)
	if _frame_glow:
		_frame_glow.modulate = Color(col.r + 0.3, col.g + 0.2, col.b + 0.2, 0.4)
	if label:
		var sub := str(info["sub"])
		if upgrade_type == "range":
			sub = "+%.2f RANGE" % Balance.REACH_PER_UPGRADE
		label.text = "%s\n%s" % [info["label"], sub]
		label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.05))
		label.add_theme_color_override("font_outline_color", Color(col.r * 0.4, col.g * 0.4, col.b * 0.5))
		label.add_theme_constant_override("outline_size", 6)
		label.add_theme_font_size_override("font_size", 12)

func _physics_process(delta: float) -> void:
	if is_triggered:
		return
	position.y += speed * delta
	var t := Time.get_ticks_msec() * 0.001
	if _frame:
		var s := 1.0 + 0.04 * sin(t * 4.5)
		_frame.scale = Vector2(_gate_scale * s, _gate_scale * s)
		_frame.rotation = sin(t * 1.8) * 0.03
	if _frame_glow:
		var gs := 1.08 + 0.06 * sin(t * 5.5)
		_frame_glow.scale = Vector2(_gate_scale * gs, _gate_scale * gs)
		_frame_glow.modulate.a = 0.3 + 0.2 * sin(t * 7.0)
	if glow_ring and glow_ring.visible:
		var s2 := 1.0 + 0.1 * sin(t * 5.0)
		glow_ring.scale = Vector2(s2, s2)
		glow_ring.modulate.a = 0.75 + 0.25 * sin(t * 7.0)
	if visual and visual.visible:
		visual.rotation = sin(t * 2.2) * 0.06
	if position.y > Playfield.LEAK_Y + 40.0:
		queue_free()

func _on_body_entered(body: Node) -> void:
	if is_triggered:
		return
	if not body.is_in_group("player"):
		return
	# Global lock — only one upgrade per portal wave
	if GameManager.portal_choice_taken:
		return
	GameManager.portal_choice_taken = true
	is_triggered = true
	# Cannot change monitoring inside body_entered — defer it
	set_deferred("monitoring", false)

	_void_partner()

	var info: Dictionary = UPGRADE_INFO.get(upgrade_type, UPGRADE_INFO["damage"])
	_apply_upgrade(body)
	collected.emit(upgrade_type)
	GameManager.register_upgrade()
	var main := get_tree().current_scene
	if main and main.has_method("spawn_float_text"):
		var col: Color = info.get("color", Color(0.5, 1.0, 1.0))
		main.spawn_float_text(global_position + Vector2(0, -30), str(info.get("label", "UPGRADE")), col)
	_collect_fx()
	call_deferred("queue_free")

func _void_partner() -> void:
	if pair_partner != null and is_instance_valid(pair_partner):
		if "is_triggered" in pair_partner:
			pair_partner.is_triggered = true
		if pair_partner is Area2D:
			pair_partner.set_deferred("monitoring", false)
		pair_partner.call_deferred("queue_free")
	# Void every other gate in the wave (supports 2–3+ portals)
	for g in get_tree().get_nodes_in_group("powerup_gates"):
		if g != self and is_instance_valid(g):
			if "is_triggered" in g:
				g.is_triggered = true
			if g is Area2D:
				g.set_deferred("monitoring", false)
			g.call_deferred("queue_free")

func _apply_upgrade(player: Node) -> void:
	var weapon: Node = player.get_node_or_null("Weapon")
	var info: Dictionary = UPGRADE_INFO.get(upgrade_type, UPGRADE_INFO["damage"])
	var amount: float = float(info.get("amount", 1.0))
	match upgrade_type:
		"damage":
			if weapon and weapon.has_method("increase_damage_percent"):
				weapon.increase_damage_percent(amount)
		"fire_rate":
			if weapon and weapon.has_method("increase_fire_rate_percent"):
				weapon.increase_fire_rate_percent(amount)
		"range":
			if weapon and weapon.has_method("increase_projectile_range"):
				weapon.increase_projectile_range()
		"health":
			if player.has_method("increase_max_health"):
				player.increase_max_health(amount)
			elif player.has_method("heal"):
				player.heal(amount)
		"speed":
			if player.has_method("increase_move_speed"):
				player.increase_move_speed(amount)

func _collect_fx() -> void:
	var main := get_tree().current_scene
	if main and main.has_method("add_screen_shake"):
		main.add_screen_shake(2.5, 0.1)
	# Portal SFX is played by LevelRunner on collect signal
	var world := get_parent()
	if world == null:
		return
	var p := CPUParticles2D.new()
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 22
	p.lifetime = 0.4
	p.spread = 180.0
	p.initial_velocity_min = 45.0
	p.initial_velocity_max = 160.0
	p.gravity = Vector2(0, 100)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.5
	var info: Dictionary = UPGRADE_INFO.get(upgrade_type, UPGRADE_INFO["damage"])
	p.color = info["color"]
	world.add_child(p)
	p.global_position = global_position
	p.finished.connect(p.queue_free)
