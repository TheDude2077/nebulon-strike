extends CharacterBody2D

const ShipSpritesScr = preload("res://scripts/systems/ShipSprites.gd")

## Tuning lives in Balance.gd — set from there at _ready so one file owns
## every default (Player.tscn no longer carries stat overrides).
var move_speed: float
var max_health: float

@onready var weapon: Node = $Weapon
@onready var visual: Node2D = $Visual
@onready var thruster_l: Polygon2D = get_node_or_null("Visual/ThrusterLeft")
@onready var thruster_r: Polygon2D = get_node_or_null("Visual/ThrusterRight")

var current_health: float
var is_dead: bool = false
var _hit_flash_time: float = 0.0
var _thruster_phase: float = 0.0
var _bank: float = 0.0
var _trail_l: CPUParticles2D
var _trail_r: CPUParticles2D
var _glow_pulse: float = 0.0
var _sprite: Sprite2D
var _glow_sprite: Sprite2D
var _ship_scale: float = 1.0
var _afterimage_cd: float = 0.0
var _afterimages: Array = []
## External pushes (black holes, debris bumps) — exponential decay back to
## full control (~0.33s time constant) so sustained pulls reach equilibrium.
var _external_vel: Vector2 = Vector2.ZERO
const EXTERNAL_DECAY_RATE := 3.0
## Fine-aim accel: a fresh press eases 0 -> full speed in ~ACCEL_TIME, so a
## quick tap nudges single pixels while holding always reaches max speed.
## Reversing a held direction snaps instantly — full-speed play never ramps.
var _move_vel: Vector2 = Vector2.ZERO
var _last_input_dir: Vector2 = Vector2.ZERO
const ACCEL_TIME := 0.1


## Active items — bought in the shop (level 0 = not owned). Key 1 / RMB
## shield, key 2 / LMB plasma arc (see project.godot input map).
var shield_cd: float = 0.0
var shield_active: float = 0.0
var overdrive_cd: float = 0.0
const SHIELD_DURATION := 2.0
const OVERDRIVE_COOLDOWN := 5.0
var _shield_sprite: Sprite2D

## Plasma Arc shop levels 1/2/3 → 15/20/25 damage.
func plasma_arc_damage() -> float:
	return 10.0 + 5.0 * float(GameManager.shop_level("plasma_arc"))

## Shield shop levels 1/2/3 → 14/12/10s cooldown (still 2s active).
func shield_cooldown() -> float:
	return 16.0 - 2.0 * float(GameManager.shop_level("shield"))

signal damaged(amount: float)
signal health_updated(current: float, maximum: float)

func _ready() -> void:
	move_speed = Balance.PLAYER_MOVE_SPEED
	max_health = Balance.BASE_MAX_HEALTH
	current_health = max_health
	add_to_group("player")
	z_index = 16  # above bosses (8) so the ship never hides behind Omega
	global_position = Vector2(0.0, Playfield.PLAYER_Y)
	_setup_ship_sprite()
	_setup_thruster_fx()
	_setup_shield_bubble()
	health_updated.emit(current_health, max_health)

func _setup_shield_bubble() -> void:
	# Same full-body energy bubble the shield tanks use — reuse the sprite.
	_shield_sprite = Sprite2D.new()
	_shield_sprite.name = "ShieldBubble"
	_shield_sprite.texture = ShipSpritesScr.get_shield_ring()
	_shield_sprite.z_index = 4
	_shield_sprite.centered = true
	_shield_sprite.visible = false
	add_child(_shield_sprite)

func _setup_ship_sprite() -> void:
	if visual:
		visual.visible = false  # polygons hidden — HD / soft sprite
	if _glow_sprite == null:
		_glow_sprite = Sprite2D.new()
		_glow_sprite.z_index = 0
		add_child(_glow_sprite)
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.z_index = 1
		add_child(_sprite)
	_apply_loadout_sprite()


## Swap hull texture to match GameManager.selected_loadout (player node is reused across runs).
func _apply_loadout_sprite() -> void:
	var loadout_id := "default"
	if GameManager:
		loadout_id = str(GameManager.selected_loadout)
	var kind := ShipSpritesScr.player_kind_for_loadout(loadout_id)
	_ship_scale = ShipSpritesScr.display_scale(kind)
	var tex: Texture2D = ShipSpritesScr.get_texture(kind)
	if _glow_sprite:
		_glow_sprite.texture = tex
		_glow_sprite.scale = Vector2(_ship_scale * 1.18, _ship_scale * 1.18)
		_glow_sprite.modulate = Color(0.55, 1.05, 1.45, 0.32)
	if _sprite:
		_sprite.texture = tex
		_sprite.scale = Vector2(_ship_scale, _ship_scale)
		_sprite.modulate = Color.WHITE

func _setup_thruster_fx() -> void:
	_trail_l = _make_thruster_particles(Vector2(-6, 16))
	_trail_r = _make_thruster_particles(Vector2(6, 16))
	add_child(_trail_l)
	add_child(_trail_r)

func _make_thruster_particles(offset: Vector2) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = offset
	p.emitting = true
	p.amount = GameManager.fx_amount(22)
	p.lifetime = 0.32
	p.preprocess = 0.12
	p.explosiveness = 0.04
	p.randomness = 0.45
	p.direction = Vector2(0, 1)
	p.spread = 14.0
	p.gravity = Vector2(0, 50)
	p.initial_velocity_min = 45.0
	p.initial_velocity_max = 110.0
	p.scale_amount_min = 1.3
	p.scale_amount_max = 3.2
	p.color = Color(0.35, 0.95, 1.5, 0.8)
	p.color_ramp = _thruster_gradient()
	return p

func _thruster_gradient() -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray([
		Color(0.6, 1.4, 2.0, 0.9),
		Color(0.3, 0.7, 1.2, 0.45),
		Color(0.4, 0.2, 0.9, 0.0),
	])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	return g

func _physics_process(delta: float) -> void:
	if is_dead:
		if _trail_l:
			_trail_l.emitting = false
		if _trail_r:
			_trail_r.emitting = false
		return

	var input_vec := Vector2.ZERO
	if GameManager.is_running and not get_tree().paused:
		if Input.is_action_pressed("move_left"):
			input_vec.x -= 1.0
		if Input.is_action_pressed("move_right"):
			input_vec.x += 1.0
		if Input.is_action_pressed("move_up"):
			input_vec.y -= 1.0
		if Input.is_action_pressed("move_down"):
			input_vec.y += 1.0
		if Input.is_action_just_pressed("use_shield"):
			activate_shield()
		if Input.is_action_just_pressed("use_weapon"):
			fire_overdrive()
		if input_vec.length_squared() > 1.0:
			input_vec = input_vec.normalized()
		_external_vel *= exp(-EXTERNAL_DECAY_RATE * delta)
		var target := input_vec * move_speed
		var accel_rate := move_speed / ACCEL_TIME
		if input_vec == Vector2.ZERO:
			_move_vel = Vector2.ZERO
		elif _move_vel == target:
			_move_vel = target
		elif input_vec.dot(_last_input_dir) < 0.0:
			# Reversing a held direction: full speed instantly, never ramp.
			_move_vel = target
		else:
			_move_vel = _move_vel.move_toward(target, accel_rate * delta)
		_last_input_dir = input_vec
		velocity = _move_vel + _external_vel
	else:
		velocity = Vector2.ZERO
		_move_vel = Vector2.ZERO
		_last_input_dir = Vector2.ZERO
		_external_vel = Vector2.ZERO
		# Idle hover on menu
		input_vec.x = sin(Time.get_ticks_msec() * 0.001) * 0.15

	if GameManager.is_running and not get_tree().paused:
		move_and_slide()
	position.x = clampf(position.x, Playfield.LEFT_BOUND, Playfield.RIGHT_BOUND)
	position.y = clampf(position.y, Playfield.TOP_BOUND, Playfield.BOTTOM_BOUND)

	_thruster_phase += delta * 18.0
	_glow_pulse += delta * 4.0
	_update_actives(delta)

	# Fixed pose: no bank/yaw/roll — free flight; fire stays nose-up.
	_bank = 0.0
	var bob := sin(_glow_pulse) * 1.2
	if _sprite:
		_sprite.rotation = 0.0
		_sprite.skew = 0.0
		_sprite.position.y = bob
		_sprite.scale = Vector2(_ship_scale, _ship_scale)
	if _glow_sprite and _sprite:
		_glow_sprite.rotation = 0.0
		_glow_sprite.skew = 0.0
		_glow_sprite.position = _sprite.position
		_glow_sprite.scale = Vector2(_ship_scale * 1.18, _ship_scale * 1.18)
		_glow_sprite.modulate.a = 0.3 + 0.1 * sin(_glow_pulse * 2.0)

	var thrust := input_vec.length()
	var running := GameManager.is_running and not is_dead and not get_tree().paused
	if _trail_l:
		_trail_l.emitting = running
		_trail_l.initial_velocity_min = 50.0 + thrust * 40.0
		_trail_l.initial_velocity_max = 100.0 + thrust * 55.0
	if _trail_r:
		_trail_r.emitting = running
		_trail_r.initial_velocity_min = 50.0 + thrust * 40.0
		_trail_r.initial_velocity_max = 100.0 + thrust * 55.0

	if running and thrust > 0.55:
		_afterimage_cd -= delta
		if _afterimage_cd <= 0.0:
			_afterimage_cd = 0.045
			_spawn_afterimage()
	_update_afterimages(delta)

	if _hit_flash_time > 0.0:
		_hit_flash_time -= delta
		if _sprite:
			_sprite.modulate = Color(1.7, 0.5, 0.55)
		if _hit_flash_time <= 0.0 and _sprite:
			_sprite.modulate = Color.WHITE

func _spawn_afterimage() -> void:
	if _sprite == null or _sprite.texture == null:
		return
	var world := get_parent()
	if world == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = _sprite.texture
	ghost.global_position = global_position + _sprite.position
	ghost.scale = _sprite.scale * 0.98
	ghost.modulate = Color(0.35, 0.95, 1.4, 0.35)
	ghost.z_index = z_index - 1
	ghost.add_to_group("player_afterimages")
	world.add_child(ghost)
	_afterimages.append({"node": ghost, "life": 0.18})

func _update_afterimages(delta: float) -> void:
	var i := 0
	while i < _afterimages.size():
		var entry: Dictionary = _afterimages[i]
		entry["life"] = float(entry["life"]) - delta
		var n: Node = entry.get("node")
		if n == null or not is_instance_valid(n) or float(entry["life"]) <= 0.0:
			if n and is_instance_valid(n):
				n.queue_free()
			_afterimages.remove_at(i)
			continue
		if n is CanvasItem:
			(n as CanvasItem).modulate.a = clampf(float(entry["life"]) * 2.0, 0.0, 0.35)
		_afterimages[i] = entry
		i += 1

func _clear_afterimages() -> void:
	for entry in _afterimages:
		var n: Node = entry.get("node") if entry is Dictionary else null
		if n and is_instance_valid(n):
			n.queue_free()
	_afterimages.clear()

func apply_external_force(force: Vector2) -> void:
	## Push applied by arena hazards (black holes, debris). Decays each frame.
	_external_vel += force

# --- Active items ------------------------------------------------------------

func _update_actives(delta: float) -> void:
	if shield_active > 0.0:
		shield_active = maxf(0.0, shield_active - delta)
		if shield_active <= 0.0:
			_drop_shield_bubble()
	if shield_cd > 0.0:
		shield_cd = maxf(0.0, shield_cd - delta)
	if overdrive_cd > 0.0:
		overdrive_cd = maxf(0.0, overdrive_cd - delta)
	if _shield_sprite and _shield_sprite.visible:
		var sc: float = _ship_scale * 1.95
		var pulse := 1.0 + 0.05 * sin(_glow_pulse * 3.0)
		_shield_sprite.scale = Vector2(sc * pulse, sc * pulse)
		_shield_sprite.position = Vector2.ZERO
		if shield_active > 0.0:
			_shield_sprite.modulate = Color(0.55, 1.4, 1.9, 0.55 + 0.35 * sin(_glow_pulse * 6.0))

## Key 1 / RMB: bubble absorbs ALL damage for 2s, then a shop-scaled cooldown
## (14/12/10s at levels 1/2/3). Not owned (level 0) — the key does nothing.
func activate_shield() -> bool:
	if is_dead or shield_cd > 0.0 or shield_active > 0.0 or not GameManager.is_running:
		return false
	if GameManager.shop_level("shield") <= 0:
		return false
	shield_active = SHIELD_DURATION
	shield_cd = shield_cooldown()
	if _shield_sprite:
		_shield_sprite.visible = true
		_shield_sprite.modulate = Color(0.55, 1.4, 1.9, 0.9)
	Sfx.play("phase", 1.15)
	return true

func _drop_shield_bubble() -> void:
	if _shield_sprite and is_instance_valid(_shield_sprite):
		var tw := create_tween()
		tw.tween_property(_shield_sprite, "modulate:a", 0.0, 0.2)
		tw.tween_callback(func():
			if is_instance_valid(_shield_sprite):
				_shield_sprite.visible = false
		)

## Key 2 / LMB: piercing plasma arc up the column, 5s cooldown. Damage from
## the shop (15/20/25 at levels 1/2/3). Not owned (level 0) — the key does nothing.
func fire_overdrive() -> bool:
	if is_dead or overdrive_cd > 0.0 or not GameManager.is_running:
		return false
	if GameManager.shop_level("plasma_arc") <= 0:
		return false
	var w := weapon
	if w == null or not is_instance_valid(w):
		return false
	var proj_scene: PackedScene = w.get("projectile_scene") if "projectile_scene" in w else null
	if proj_scene == null:
		return false
	var world := get_parent()
	if world == null:
		return false
	overdrive_cd = OVERDRIVE_COOLDOWN
	# Start at the ship nose so the arc reads as coming FROM the sprite; the
	# 0.08s arm delay below still stops a hugging swarm eating it on frame 1.
	var origin := global_position + Vector2(0.0, -22.0)
	var muzzle := w.get_node_or_null("Muzzle") as Node2D
	if muzzle:
		origin = muzzle.global_position
	var proj: Node2D = proj_scene.instantiate()
	if world is Node2D:
		proj.position = (world as Node2D).to_local(origin)
	else:
		proj.position = origin
	world.add_child(proj)
	proj.global_position = origin
	# Shop-scaled arc damage — a strong clean sweep, never out of control.
	var dmg := plasma_arc_damage()
	# Half normal bolt speed: the arc lingers as it sweeps the column.
	var spd := float(w.get("projectile_speed")) * 0.5
	# Long enough to cross the whole arena and exit the top.
	var life := maxf(float(w.get("projectile_lifetime")), 2.2)
	if proj.has_method("launch"):
		proj.launch(Vector2.UP, spd, dmg, life, 0.08)
	if proj.has_method("make_plasma"):
		proj.make_plasma()
	Sfx.play("plasma", 1.0)
	return true

## Hits from mines / debris break the shield and pass full damage through.
func take_damage(amount: float, pierces_shield: bool = false) -> void:
	if is_dead or not GameManager.is_running:
		return
	# Boss death / victory outro — cinematic only, no chip damage.
	if GameManager.outro_active:
		return
	# Shield bubble absorbs everything for its 2s window.
	if shield_active > 0.0 and not pierces_shield:
		if _shield_sprite and is_instance_valid(_shield_sprite):
			_shield_sprite.modulate = Color(1.8, 2.0, 2.3, 1.0)
			var tw := create_tween()
			tw.tween_property(_shield_sprite, "modulate", Color(0.55, 1.4, 1.9, 0.85), 0.15)
		Sfx.play("hit", 1.45)
		return
	if shield_active > 0.0 and pierces_shield:
		_break_shield()
	current_health = maxf(0.0, current_health - amount)
	_hit_flash_time = 0.14
	damaged.emit(amount)
	health_updated.emit(current_health, max_health)
	GameManager.health_changed.emit(current_health, max_health)
	Sfx.play("hurt")
	var main := get_tree().current_scene
	if main and main.has_method("add_screen_shake"):
		main.add_screen_shake(4.0 + minf(amount * 0.15, 6.0), 0.12)
	if main and main.has_method("spawn_float_text"):
		main.spawn_float_text(global_position + Vector2(0, -24), "-%d" % int(ceil(amount)), Color(1.0, 0.4, 0.45))
	if current_health <= 0.0:
		die()

## Mine / debris hit: bubble shatters, shield ends early and goes on cooldown.
func _break_shield() -> void:
	shield_active = 0.0
	shield_cd = shield_cooldown()
	if _shield_sprite and is_instance_valid(_shield_sprite):
		var tw := create_tween()
		tw.tween_property(_shield_sprite, "modulate", Color(2.2, 2.0, 1.4, 1.0), 0.05)
		tw.chain().tween_property(_shield_sprite, "modulate:a", 0.0, 0.18)
		tw.tween_callback(func():
			if is_instance_valid(_shield_sprite):
				_shield_sprite.visible = false
		)
	Sfx.play("hit", 1.0)
	Sfx.play("hurt")

func heal(amount: float) -> void:
	current_health = minf(current_health + amount, max_health)
	health_updated.emit(current_health, max_health)
	GameManager.health_changed.emit(current_health, max_health)
	Sfx.play("heal")

func die() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	_clear_afterimages()
	Sfx.play("death")
	if _sprite:
		_sprite.modulate = Color(0.35, 0.35, 0.4)
	if _trail_l:
		_trail_l.emitting = false
	if _trail_r:
		_trail_r.emitting = false
	GameManager.end_run(false)

func apply_permanent_upgrades(extra_health: int) -> void:
	max_health += float(extra_health)
	current_health = max_health
	health_updated.emit(current_health, max_health)

func increase_move_speed(amount: float) -> void:
	# Floor so loadout penalties stay playable
	move_speed = maxf(140.0, move_speed + amount)

func increase_max_health(amount: float) -> void:
	max_health = maxf(40.0, max_health + amount)
	if amount >= 0.0:
		current_health = minf(current_health + amount, max_health)
	else:
		current_health = minf(current_health, max_health)
	health_updated.emit(current_health, max_health)
	GameManager.health_changed.emit(current_health, max_health)

func reset_for_run() -> void:
	is_dead = false
	current_health = max_health
	global_position = Vector2(0.0, Playfield.PLAYER_Y)
	_bank = 0.0
	shield_cd = 0.0
	shield_active = 0.0
	overdrive_cd = 0.0
	_clear_afterimages()
	if _shield_sprite:
		_shield_sprite.visible = false
		_shield_sprite.modulate = Color(0.55, 1.4, 1.9, 0.9)
	# Re-apply hull every run — loadout may have changed in the hub.
	_apply_loadout_sprite()
	if _sprite:
		_sprite.rotation = 0.0
		_sprite.skew = 0.0
	if _glow_sprite:
		_glow_sprite.rotation = 0.0
		_glow_sprite.skew = 0.0
	if weapon and weapon.has_method("reset_to_base"):
		weapon.reset_to_base()
	health_updated.emit(current_health, max_health)
