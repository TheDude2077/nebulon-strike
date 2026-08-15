extends Node2D

## Main cannons: small low-damage bolts, high fire rate.
## Bolt speed is fixed at 600 — no upgrade touches it.
## All tuning lives in Balance.gd — single place to retune.
@export var projectile_scene: PackedScene

@onready var fire_timer: Timer = $FireTimer
@onready var muzzle: Node2D = $Muzzle

var base_fire_rate: float
var base_damage: float
var projectile_speed: float
var base_lifetime: float
var max_lifetime: float
var max_projectile_speed: float
var fire_rate: float
var damage: float
var projectile_lifetime: float
var range_upgrades: int = 0
var can_fire: bool = true
var _base_projectile_speed: float

func _ready() -> void:
	base_fire_rate = Balance.BASE_FIRE_RATE
	base_damage = Balance.BASE_DAMAGE
	projectile_speed = Balance.BOLT_SPEED
	base_lifetime = Balance.BASE_REACH
	max_lifetime = Balance.MAX_REACH
	max_projectile_speed = Balance.MAX_BOLT_SPEED
	_base_projectile_speed = projectile_speed
	reset_to_base()
	if fire_timer:
		if not fire_timer.timeout.is_connected(_on_fire):
			fire_timer.timeout.connect(_on_fire)
		fire_timer.one_shot = false
		fire_timer.start()

func reset_to_base() -> void:
	fire_rate = base_fire_rate
	# Player damage is always a whole number (round half away from zero).
	damage = float(roundi(base_damage))
	projectile_lifetime = base_lifetime
	projectile_speed = _base_projectile_speed
	range_upgrades = 0
	_update_timer()

## Shop DPS upgrades are percentage multipliers (GameManager SHOP_CATALOG):
## base × (1 + per_level×level), then reset_to_base re-derives the current
## stats. Loadout multipliers stack on top — every source multiplies.
func apply_shop_multipliers(dmg_mult: float, rate_mult: float) -> void:
	base_damage = Balance.BASE_DAMAGE * dmg_mult
	base_fire_rate = Balance.BASE_FIRE_RATE * rate_mult
	reset_to_base()

## Portal picks are equal +20% multipliers (see PowerupGate) — proportional
## like loadouts, so relative power never drifts as shop bonuses stack.
func increase_damage_percent(pct: float) -> void:
	damage = maxf(3.0, float(roundi(damage * (1.0 + pct))))

func increase_fire_rate_percent(pct: float) -> void:
	fire_rate = maxf(2.5, fire_rate * (1.0 + pct))
	_update_timer()

## Loadout tradeoffs are proportional (DPS parity at every shop level),
## so a flat +3 dmg / +1.0 rate shop buy scales identically for all ships.
func apply_loadout_multipliers(dmg_mult: float, rate_mult: float) -> void:
	damage = maxf(3.0, float(roundi(damage * dmg_mult)))
	fire_rate = maxf(2.5, fire_rate * rate_mult)
	_update_timer()

func increase_projectile_range() -> void:
	# Longer reach: +0.15s lifetime per pick, hard-capped at 3 (Balance.gd).
	range_upgrades = mini(range_upgrades + 1, Balance.MAX_REACH_UPGRADES)
	projectile_lifetime = minf(base_lifetime + Balance.REACH_PER_UPGRADE * range_upgrades, max_lifetime)

func is_range_maxed() -> bool:
	return range_upgrades >= Balance.MAX_REACH_UPGRADES

func _update_timer() -> void:
	if fire_timer:
		fire_timer.wait_time = 1.0 / maxf(fire_rate, 0.2)

func _on_fire() -> void:
	if not can_fire or not GameManager.is_running:
		return
	var player := get_parent()
	if player and "is_dead" in player and player.is_dead:
		return
	_fire()

func _fire() -> void:
	if projectile_scene == null:
		return
	var world := _get_world()
	if world == null:
		return

	var proj := projectile_scene.instantiate() as Node2D
	var spawn_pos := muzzle.global_position
	# Pre-place then arm in launch() — never exist at (0,0) with monitoring on.
	if world is Node2D:
		proj.position = (world as Node2D).to_local(spawn_pos)
	else:
		proj.position = spawn_pos
	world.add_child(proj)
	proj.global_position = spawn_pos
	if proj.has_method("launch"):
		proj.launch(Vector2.UP, projectile_speed, damage, projectile_lifetime)

	_muzzle_flash()
	# Soft short blip + light pitch jitter; Sfx pools voices for rapid fire
	Sfx.play("shoot", randf_range(0.94, 1.12))

func _muzzle_flash() -> void:
	if muzzle == null:
		return
	# Soft neon blast + particles (sprite-friendly, no baked art required)
	var flash := Polygon2D.new()
	flash.color = Color(0.55, 1.5, 2.1, 0.95)
	flash.polygon = PackedVector2Array([-4, 0, 4, 0, 2, -12, 0, -16, -2, -12])
	flash.position = muzzle.position
	flash.z_index = 5
	add_child(flash)
	var glow := Polygon2D.new()
	glow.color = Color(0.4, 1.2, 1.8, 0.45)
	glow.polygon = PackedVector2Array([-8, 2, 8, 2, 4, -14, 0, -20, -4, -14])
	glow.position = muzzle.position
	glow.z_index = 4
	add_child(glow)
	var sparks := CPUParticles2D.new()
	sparks.position = muzzle.position
	sparks.emitting = true
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 8
	sparks.lifetime = 0.12
	sparks.direction = Vector2(0, -1)
	sparks.spread = 40.0
	sparks.initial_velocity_min = 40.0
	sparks.initial_velocity_max = 110.0
	sparks.scale_amount_min = 1.0
	sparks.scale_amount_max = 2.2
	sparks.color = Color(0.6, 1.5, 2.0, 0.9)
	sparks.z_index = 6
	add_child(sparks)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(flash, "modulate:a", 0.0, 0.08)
	tw.tween_property(glow, "modulate:a", 0.0, 0.1)
	tw.tween_property(flash, "scale", Vector2(1.4, 1.6), 0.08)
	tw.chain().tween_callback(func():
		if is_instance_valid(flash):
			flash.queue_free()
		if is_instance_valid(glow):
			glow.queue_free()
		if sparks != null and is_instance_valid(sparks):
			sparks.queue_free()
	)

func _get_world() -> Node:
	var scene := get_tree().current_scene
	if scene and scene.has_node("World"):
		return scene.get_node("World")
	return scene
