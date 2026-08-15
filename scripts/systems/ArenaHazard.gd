class_name ArenaHazard
extends Area2D

## Non-enemy arena hazards authored into waves via SectorKit.debris() /
## SectorKit.blackhole() / SectorKit.apex_laser(). They are not enemies: no HP,
## no kills, no wave registration — they shape movement instead of eating damage.
##
##   debris      — drifting wreckage; contact hurts, so you weave around it
##   blackhole   — pulls the player while inside its radius; forces repositioning
##                 (optional duration → temporary boss wells fade out)
##   apex_laser  — one-shot boss-style barrier beam: charge-telegraph tracking
##                 the player's x, then a locked vertical strike

const FxSpritesScr = preload("res://scripts/systems/FxSprites.gd")

const DEBRIS_DMG := 18.0
const DEBRIS_VARIANTS := ["debris_a", "debris_b"]
## Max simultaneous debris rocks on screen (field spawner skips when full).
const DEBRIS_MAX_ON_SCREEN := 4
## Disk art (512px): outer disk/alpha edge ≈ this many px from center at scale 1.
## S3 persistent radius 240 → scale ~1.05 (near-native, not 3× upsample).
const BLACKHOLE_TEX_RADIUS := 229.0

# Apex laser (Sector 4 finale waves) — mirrors Boss.gd's barrier beam feel.
const APEX_LASER_CHARGE := 3.0
const APEX_LASER_FIRE := 1.15
const APEX_LASER_HALF_W := 14.0
const APEX_LASER_LEN := 680.0
const APEX_LASER_DMG := 15.0
const APEX_LASER_TICK := 0.4

var hazard_type: String = "debris"
var _drift := Vector2(0.0, 90.0)
var _size := 1.0
var _radius := 130.0
var _strength := 360.0
## Drift velocity for wandering gravity rifts (mirror-bounces off the walls).
var _drift_vel := Vector2.ZERO
## Equilibrium pull never exceeds this fraction of the ship's own speed — a
## black hole slows any ship down but can never pin it, so even the slowest
## ship keeps ~45% of its speed to escape.
const PULL_CAP_FRAC := 0.55
## Per-hazard cap override (S9 gravity rifts pull much harder — cap cited so
## even a nearly-stationary ship still keeps ~15% of its speed to escape).
var _cap_frac := PULL_CAP_FRAC
## Mirrors Player.EXTERNAL_DECAY_RATE — equilibrium velocity = force / this.
const PULL_DECAY_RATE := 3.0
var _spin := 0.0
var _pulse := 0.0
var _hit_cd := 0.0
var _visual: Sprite2D
var _glow: Sprite2D
var _base_scale := 1.0
## Lifetime for temporary wells (0 = permanent until cleared).
var _life := 0.0
var _life_max := 0.0
## Debris-field spawner state: drops random rocks on a cadence until cleared.
var _rain_cd := 0.0
var _rain_interval := 1.8
## Apex-laser state: "charge" (track player) → "fire" (locked beam) → done.
var _laser_state := "idle"
var _laser_t := 0.0
var _laser_tick := 0.0
var _laser_x := 0.0
var _beam: Polygon2D
var _beam_glow: Polygon2D

## group + shape + layer config (mirrors PowerupGate: layer 8, mask = player).
func setup(type: String, params: Dictionary) -> void:
	hazard_type = type
	collision_layer = 8
	collision_mask = 1
	monitoring = true
	# Hazards sit under ships/portals so upgrade gates never render behind wells.
	z_index = 2
	add_to_group("hazards")
	if bool(params.get("persistent", false)):
		add_to_group("persistent_hazards")
	if hazard_type == "debris":
		z_index = 2
		add_to_group("debris")
		_drift = Vector2(float(params.get("x_drift", 0.0)), float(params.get("speed", 90.0)))
		_size = clampf(float(params.get("size", 1.0)), 0.6, 1.8)
		var variant := str(params.get("variant", ""))
		if variant == "" or not DEBRIS_VARIANTS.has(variant):
			variant = DEBRIS_VARIANTS[randi() % DEBRIS_VARIANTS.size()]
		_build_debris(variant, Color(
			float(params.get("border_r", 0.85)),
			float(params.get("border_g", 0.92)),
			float(params.get("border_b", 1.35))
		))
	elif hazard_type == "blackhole":
		# Far behind ships / death FX / portals (bg is -20) so kills stay readable.
		z_index = -2
		_radius = clampf(float(params.get("radius", 130.0)), 60.0, 320.0)
		_strength = clampf(float(params.get("strength", 360.0)), 100.0, 1400.0)
		_cap_frac = clampf(float(params.get("cap", PULL_CAP_FRAC)), 0.4, 1.0)
		_life_max = maxf(0.0, float(params.get("duration", 0.0)))
		_life = _life_max
		_build_blackhole()
	elif hazard_type == "gravity_rift":
		# Wandering pull zone — a black hole that drifts and mirrors off the
		# walls, so the player has to track it instead of parking outside it.
		z_index = -2
		_radius = clampf(float(params.get("radius", 150.0)), 60.0, 300.0)
		_strength = clampf(float(params.get("strength", 320.0)), 100.0, 1400.0)
		_cap_frac = clampf(float(params.get("cap", PULL_CAP_FRAC)), 0.4, 1.0)
		var spd := float(params.get("drift", 55.0))
		var ang := atan2(float(params.get("dy", 0.25)), float(params.get("dx", 1.0)))
		_drift_vel = Vector2(cos(ang), sin(ang)).normalized() * spd
		_build_blackhole()
	elif hazard_type == "debris_field":
		# Ambient spawner: no own shape/visual — drops debris rocks over time.
		_rain_interval = clampf(float(params.get("interval", 1.8)), 0.6, 5.0)
		_rain_cd = randf_range(0.4, _rain_interval)
	elif hazard_type == "apex_laser":
		z_index = 6
		_build_apex_laser()
		_laser_state = "charge"
		_laser_t = APEX_LASER_CHARGE
		_track_player_x()
		Sfx.play("laser_charge", 0.95)
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if not GameManager.is_running:
		return
	_pulse += delta
	if hazard_type == "debris":
		position += _drift * delta
		_spin += delta * 0.9
		if _visual:
			_visual.rotation = _spin
		if _glow:
			_glow.rotation = _spin
		if _hit_cd > 0.0:
			_hit_cd -= delta
		# Left the arena — recycle (no enemy registration to fix up)
		if position.y > Playfield.LEAK_Y + 60.0 or position.x < Playfield.LEFT_BOUND - 80.0 \
				or position.x > Playfield.RIGHT_BOUND + 80.0:
			queue_free()
	elif hazard_type == "blackhole":
		_pull_players(delta)
		# Static sprite — no scale wobble (reads as a solid well).
		if _life_max > 0.0:
			_life -= delta
			# Fade the last 0.6s so wells don't pop off.
			if _life <= 0.6 and _visual:
				_visual.modulate.a = clampf(_life / 0.6, 0.0, 1.0)
			if _life <= 0.0:
				queue_free()
	elif hazard_type == "gravity_rift":
		# Wandering pull zone: mirror-bounce off the arena walls and keep pulling.
		position += _drift_vel * delta
		var left := Playfield.LEFT_BOUND + _radius * 0.7
		var right := Playfield.RIGHT_BOUND - _radius * 0.7
		var top := Playfield.TOP_BOUND + _radius * 0.7
		var bot := minf(Playfield.BOTTOM_BOUND - _radius * 0.7, Playfield.PLAYER_Y - 60.0)
		if position.x <= left:
			position.x = left
			_drift_vel.x = absf(_drift_vel.x)
		elif position.x >= right:
			position.x = right
			_drift_vel.x = -absf(_drift_vel.x)
		if position.y <= top:
			position.y = top
			_drift_vel.y = absf(_drift_vel.y)
		elif position.y >= bot:
			position.y = bot
			_drift_vel.y = -absf(_drift_vel.y)
		_pull_players(delta)
	elif hazard_type == "debris_field":
		_rain_cd -= delta
		if _rain_cd <= 0.0:
			_drop_random_debris()
			_rain_cd = _rain_interval * randf_range(0.6, 1.4)
	elif hazard_type == "apex_laser":
		_update_apex_laser(delta)

func _count_live_debris() -> int:
	var n := 0
	for node in get_tree().get_nodes_in_group("debris"):
		if is_instance_valid(node):
			n += 1
	return n


func _drop_random_debris() -> void:
	var world := get_parent()
	if world == null:
		return
	# Cap density — skip spawn when the field is already busy.
	if _count_live_debris() >= DEBRIS_MAX_ON_SCREEN:
		return
	# Self-load avoids class_name dependency when this script compiles cold.
	var rock: Node = (load("res://scripts/systems/ArenaHazard.gd") as GDScript).new()
	if rock == null:
		return
	var rx := randf_range(Playfield.LEFT_BOUND + 40.0, Playfield.RIGHT_BOUND - 40.0)
	var params := {
		"x": rx,
		"speed": randf_range(70.0, 150.0),
		"size": randf_range(0.7, 1.5),
		"x_drift": randf_range(-14.0, 14.0),
		"variant": DEBRIS_VARIANTS[randi() % DEBRIS_VARIANTS.size()],
	}
	if rock is Node2D:
		(rock as Node2D).position = Vector2(rx, Playfield.SPAWN_Y)
	world.add_child(rock)
	if rock.has_method("setup"):
		rock.setup("debris", params)
	if rock is Node2D:
		(rock as Node2D).global_position = Vector2(rx, Playfield.SPAWN_Y)

func _pull_players(delta: float) -> void:
	for body in get_overlapping_bodies():
		if not body.is_in_group("player"):
			continue
		if not is_instance_valid(body) or not body is Node2D:
			continue
		var p := body as Node2D
		var to_center := global_position - p.global_position
		var dist := to_center.length()
		if dist <= 1.0:
			continue
		# Stronger near the core, weak at the rim — drift in, fight out.
		var factor := clampf(1.0 - dist / _radius, 0.15, 1.0)
		var per_sec := _strength * (0.35 + 0.65 * factor)
		# Never overpower the ship: cap the equilibrium pull at a fraction of
		# the ship's own speed, so even the slowest ship always keeps enough
		# speed to escape (fast ships only escape modestly faster).
		var ship_speed := 260.0
		if "move_speed" in body:
			ship_speed = float(body.move_speed)
		per_sec = minf(per_sec, _cap_frac * ship_speed * PULL_DECAY_RATE)
		var pull := to_center.normalized() * per_sec * delta
		if body.has_method("apply_external_force"):
			body.apply_external_force(pull)

func _build_apex_laser() -> void:
	_beam = Polygon2D.new()
	_beam.name = "Beam"
	_beam.color = Color(1.3, 0.55, 0.2, 0.28)
	_beam.rotation = PI / 2.0  # local +X → straight down
	_beam.polygon = _laser_polygon(1.0)
	add_child(_beam)
	_beam_glow = Polygon2D.new()
	_beam_glow.name = "Glow"
	_beam_glow.color = Color(1.5, 0.4, 0.15, 0.18)
	_beam_glow.rotation = PI / 2.0
	_beam_glow.polygon = _laser_polygon(2.2)
	add_child(_beam_glow)

func _laser_polygon(hw_mult: float) -> PackedVector2Array:
	var hw := APEX_LASER_HALF_W * hw_mult
	return PackedVector2Array([
		Vector2(8, -hw), Vector2(APEX_LASER_LEN, -hw * 0.7),
		Vector2(APEX_LASER_LEN, hw * 0.7), Vector2(8, hw),
	])

func _track_player_x() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var tx := 0.0
	if player and is_instance_valid(player):
		tx = player.global_position.x
	_laser_x = clampf(tx, Playfield.LEFT_BOUND + 30.0, Playfield.RIGHT_BOUND - 30.0)
	position.x = _laser_x

func _update_apex_laser(delta: float) -> void:
	if _laser_state == "charge":
		# Telegraph tracks the player; flickers faster as it nears firing.
		_track_player_x()
		var pulse := 0.25 + 0.35 * absf(sin(_pulse * 14.0))
		_beam.modulate.a = pulse
		_beam_glow.modulate.a = 0.2 + 0.45 * absf(sin(_pulse * 18.0))
		_laser_t -= delta
		if _laser_t <= 0.0:
			_laser_state = "fire"
			_laser_t = APEX_LASER_FIRE
			_laser_tick = APEX_LASER_TICK
			_beam.color = Color(1.6, 0.55, 0.2, 0.9)
			_beam_glow.color = Color(1.5, 0.4, 0.15, 0.32)
			Sfx.stop("laser_charge")
			Sfx.play("apex_beam", 1.0)
			var main := get_tree().current_scene
			if main and main.has_method("add_screen_shake"):
				main.add_screen_shake(5.0, 0.18)
	elif _laser_state == "fire":
		var pulse := 0.8 + 0.2 * sin(_pulse * 22.0)
		_beam.modulate.a = pulse
		_beam_glow.modulate.a = 0.55 + 0.3 * sin(_pulse * 18.0)
		_laser_tick -= delta
		if _laser_tick <= 0.0:
			_laser_tick = APEX_LASER_TICK
			_hit_players_in_beam()
		_laser_t -= delta
		if _laser_t <= 0.0:
			Sfx.stop("laser_fire")
			Sfx.stop("apex_beam")
			queue_free()

func _hit_players_in_beam() -> void:
	var beam_bottom := global_position.y + APEX_LASER_LEN
	for body in get_tree().get_nodes_in_group("player"):
		if not is_instance_valid(body) or not body is Node2D:
			continue
		var p := body as Node2D
		var dx := absf(p.global_position.x - _laser_x)
		if dx <= APEX_LASER_HALF_W * 1.3 \
				and p.global_position.y >= global_position.y \
				and p.global_position.y <= beam_bottom:
			if body.has_method("take_damage"):
				body.take_damage(APEX_LASER_DMG)

func _on_body_entered(body: Node) -> void:
	if hazard_type != "debris":
		return
	if not body.is_in_group("player"):
		return
	if _hit_cd > 0.0:
		return
	_hit_cd = 0.8
	if body.has_method("take_damage"):
		body.take_damage(DEBRIS_DMG, true)
	# Bump the player clear of the rock so they don't grind against it.
	if body is Node2D and body.has_method("apply_external_force"):
		var body2d := body as Node2D
		var dir: Vector2 = (body2d.global_position - global_position).normalized()
		if dir.length_squared() < 0.1:
			dir = Vector2.DOWN
		body2d.apply_external_force(dir * 260.0)
	var main := get_tree().current_scene
	if main and main.has_method("add_screen_shake"):
		main.add_screen_shake(3.0, 0.1)

# --- Visuals (HD disk art via FxSprites; soft procedural fallback) ------------

func _build_debris(variant: String, border: Color) -> void:
	var tex: Texture2D = FxSpritesScr.get_texture(variant)
	var ds := FxSpritesScr.display_scale(variant) * _size

	_visual = Sprite2D.new()
	_visual.name = "Rock"
	_visual.centered = true
	_visual.z_index = 1
	_visual.texture = tex
	_visual.scale = Vector2(ds, ds)
	add_child(_visual)

	_glow = Sprite2D.new()
	_glow.name = "RockGlow"
	_glow.centered = true
	_glow.z_index = 0
	_glow.texture = tex
	_glow.scale = Vector2(ds * 1.18, ds * 1.18)
	_glow.modulate = Color(border.r, border.g, border.b, 0.28)
	add_child(_glow)

	var col := CollisionShape2D.new()
	col.name = "Shape"
	var shape := CircleShape2D.new()
	shape.radius = 22.0 * _size
	col.shape = shape
	add_child(col)

func _build_blackhole() -> void:
	var tex: Texture2D = FxSpritesScr.get_texture("blackhole")
	_visual = Sprite2D.new()
	_visual.name = "BlackHole"
	_visual.centered = true
	_visual.z_index = 1
	_visual.texture = tex
	# Scale so the photon-ring edge ≈ pull radius.
	_base_scale = _radius / BLACKHOLE_TEX_RADIUS
	_visual.scale = Vector2(_base_scale, _base_scale)
	add_child(_visual)

	var col := CollisionShape2D.new()
	col.name = "Shape"
	var shape := CircleShape2D.new()
	shape.radius = _radius
	col.shape = shape
	add_child(col)
