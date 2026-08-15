extends CharacterBody2D

## Multi-kind enemy with HD/procedural sprites.
## Phase 3.1 shooters: gunner (aimed singles), burst_turret (pause + 3-shot fan).
## Splitter children are proximity mines that home and explode on contact.

const ShipSpritesScr = preload("res://scripts/systems/ShipSprites.gd")
const CombatFxScr = preload("res://scripts/systems/CombatFx.gd")
const EnemyKitsScr = preload("res://scripts/enemies/EnemyKits.gd")

@export var speed: float = 95.0
@export var health: float = 16.0
@export var damage_to_player: float = 18.0
@export var score_value: int = 10
@export var enemy_color: Color = Color(0.95, 0.28, 0.38)

var max_health: float = 16.0
var is_dead: bool = false
var has_leaked: bool = false
var kind: String = "drone"
var shield_hp: float = 0.0
var max_shield: float = 0.0
var splits_into: int = 0
var is_split_child: bool = false
## Proximity mine (splitter minis): home slowly, explode on player touch.
var is_mine: bool = false
var _kit
var _no_leak_damage: bool = false
var _pulse: float = 0.0
var _zig_t: float = 0.0
var _zig_amp: float = 0.0
var _zig_rate: float = 0.0
var _base_x: float = 0.0
var _hp_bg: Polygon2D
var _hp_fill: Polygon2D
var _sprite: Sprite2D
var _glow_sprite: Sprite2D
var _shield_sprite: Sprite2D
var _turret_sprite: Sprite2D

## Shooter state (gunner / burst_turret)
var _can_shoot: bool = false
var _shot_cd: float = 0.0
var _shot_interval: float = 2.0
var _shot_damage: float = 9.0
var _shot_speed: float = 170.0
var _burst_remaining: int = 0
var _burst_gap: float = 0.11
var _move_phase_t: float = 0.0
var _turret_paused: bool = false
var _cruise_speed: float = 95.0
## Local offset of rotatable turret on hull (nose is +Y / down toward player).
var _turret_offset: Vector2 = Vector2.ZERO
var _turret_barrel_len: float = 18.0
## Mine home speed (px/s) and contact radius.
var _mine_home_speed: float = 38.0
var _mine_explode_r: float = 26.0
## Spark crackle: bullet-dodge blip — slides away from an incoming player bolt.
var _blip_cd: float = 0.0
var _blip_x: float = 0.0
var _blip_until: float = 0.0
const SPARK_DODGE_RANGE := 120.0   # bolt within this distance triggers a dodge
const SPARK_DODGE_CD := 2.0        # blip cooldown — shoot again within it to land
const SPARK_DODGE_BLIP := 0.11     # slide duration (fast, reads as a blink)
## Tesla charge-and-lance state machine.
var _tesla_state: String = "cruise"
var _tesla_t: float = 0.0
var _lance_tick: float = 0.0
## Grower slime: HP == size. It swells FAST while gaining health up to its cap
## (authored hp × wave hp_mult, base 200); every hit shrinks it by the bolt's
## damage. Slimes take 2× damage — each bolt carves 10 instead of 5 — so the
## realistic S8 focus build (~58 raw DPS: 10 dmg × 5.8 rate, base+shop+destroyer)
## chews a full wall in ~2.5-3.5s; the ~29 HP/s heal only bites when you STOP
## firing to dodge. Die when fully shrunk.
var _grower_scale_k: float = 1.0  # current visual multiplier (FLOOR..MAX)
var _grower_label_t: float = 0.0  # throttles the ticking hp number
##
## Diver missile (S9): cruises down to a high hold, waits a random beat,
## then rotates toward the player and dashes in a straight line at the
## locked point (contact hurts; it flies off-screen afterward).
var _diver_state: String = "descend"  # descend | wait | aim | dash
var _diver_t: float = 0.0
var _diver_hold_y: float = -120.0    # where it pauses to aim (sector high)
var _diver_dir: Vector2 = Vector2.DOWN  # locked dash direction
var _diver_hit_cd: float = 0.0
const DIVER_WAIT_MAX := 1.6         # random wait at the hold (0.6–1.6s) before it commits
const DIVER_DIVE_SPEED := 460.0      # straight-line dash velocity once it commits
const DIVER_TELEGRAPH_AMP := 5.0     # vertical jitter while waiting (reads aimed)
const DIVER_TURN_SPEED := 8.0        # rad/s sprite turn toward the target (the telegraph)
const DIVER_LOCK_TIME := 0.45        # blink lock after the turn, then dash
const DIVER_EXIT_MARGIN := 60.0      # past the arena bounds → clean off-screen cleanup
##
## Kamikaze (S9): killable stinger — floats in like a normal enemy (~3s),
## then waits 1–3s and runs 3–5 locked charges at the player.
var _kamikaze_state: String = "enter"  # enter | wait | telegraph | charge
var _kamikaze_t: float = 0.0
var _kamikaze_aim: Vector2 = Vector2.ZERO
var _kamikaze_dir: Vector2 = Vector2.DOWN
var _kamikaze_home_x: float = 0.0
var _kamikaze_charges: int = 0
var _kamikaze_life: float = 0.0
const KAMIKAZE_HOVER_Y := -110.0     # retreat line between charges
const KAMIKAZE_CRUISE := 220.0       # drift pace back to high ground
const KAMIKAZE_TELEGRAPH := 0.45     # locked-lane warning blink
const KAMIKAZE_CHARGE_SPEED := 430.0 # fast committed dash (dodged, never outrun)
const KAMIKAZE_PASS_Y := 60.0        # charge always crosses 60px PAST the lock (either way)
const KAMIKAZE_HP := 25.0            # hull fallback (shots 5 × base bolt) — shoot it down
const KAMIKAZE_BLAST_R := 48.0       # final self-destruct radius — a bit bigger than its body
var _hitbox_opaque_cache: Dictionary = {}  # texture id -> opaque pixel bounds
# Floor cap when setup is called without authored hp. Must stay shots×BASE_DAMAGE
# (WaveCatalog grower shots 40 × Balance.BASE_DAMAGE 5 = 200).
const GROWER_MAX_HP := 200.0
const GROWER_SPAWN_FRAC := 0.125 # fresh slime spawns at 12.5% of its cap
const GROWER_GROW_TIME := 6.0     # spawn→full in 6s: base heal = 200×0.875/6 ≈ 29 HP/s
const GROWER_SCALE_FLOOR := 0.55  # near-dead slime (below spawn size)
const GROWER_SCALE_MAX := 1.9     # visual multiplier at full size (reverted from 3.8)
const GROWER_HIT_DMG_MIN := 10.0
const GROWER_HIT_DMG_MAX := 40.0
## Spawned above the arena (staggered column rows) → push the charge line
## deeper by the same amount so stacked rows never stop at the same spot.
var _spawn_y_offset: float = 0.0
var _lance_node: Node2D
var _lance_poly: Polygon2D
var _lance_glow: Polygon2D
## Lance reaches the bottom of the playfield from wherever the tower stands.
var _lance_len: float = 460.0
const LANCE_HALF_W := 11.0

@onready var hp_label: Label = $HPLabel
@onready var collision: CollisionShape2D = $CollisionShape2D

signal died

func _kind_def(k: String = "") -> Dictionary:
	var id := k if not k.is_empty() else kind
	return WaveCatalog.kind_info(id)

func _ready() -> void:
	add_to_group("enemies")
	z_index = 5
	max_health = health
	collision_layer = 2
	collision_mask = 0
	# Stay off the physics grid for one idle frame so spawn placement finishes
	# before any Area2D (player bolts) can query us at a stale transform.
	if collision:
		collision.disabled = true
	_pulse = randf() * TAU
	_zig_t = randf() * TAU
	_base_x = global_position.x
	_hide_legacy_polygons()
	_ensure_sprites()
	_build_hp_bar()
	_apply_kind_visuals()
	_update_hp_label()
	call_deferred("_arm_collision")

func _arm_collision() -> void:
	if is_dead or collision == null or not is_instance_valid(collision):
		return
	collision.disabled = false

func _hide_legacy_polygons() -> void:
	# Old polygon art stays in the scene but is disabled — sprites replace it
	for path in ["Visual", "Glow"]:
		var n := get_node_or_null(path)
		if n:
			n.visible = false

func _ensure_sprites() -> void:
	if _sprite == null:
		_glow_sprite = Sprite2D.new()
		_glow_sprite.name = "SpriteGlow"
		_glow_sprite.z_index = 0
		_glow_sprite.modulate = Color(1, 1, 1, 0.45)
		add_child(_glow_sprite)

		_sprite = Sprite2D.new()
		_sprite.name = "ShipSprite"
		_sprite.z_index = 1
		_sprite.centered = true
		add_child(_sprite)

		_turret_sprite = Sprite2D.new()
		_turret_sprite.name = "TurretSprite"
		_turret_sprite.z_index = 2
		_turret_sprite.centered = true
		_turret_sprite.visible = false
		add_child(_turret_sprite)

		_shield_sprite = Sprite2D.new()
		_shield_sprite.name = "ShieldSprite"
		_shield_sprite.z_index = 3
		_shield_sprite.centered = true
		_shield_sprite.visible = false
		_shield_sprite.texture = ShipSpritesScr.get_shield_ring()
		add_child(_shield_sprite)

func setup(hp: float, spd: float = -1.0, dmg: float = -1.0, col: Color = Color.TRANSPARENT) -> void:
	health = hp
	max_health = hp
	if spd > 0.0:
		speed = spd
	if dmg > 0.0:
		damage_to_player = dmg
	if col.a > 0.0:
		enemy_color = col
	_update_hp_label()

func setup_kind(new_kind: String, hp: float = -1.0, spd: float = -1.0) -> void:
	if not WaveCatalog.has_kind(new_kind):
		push_error("BasicEnemy.setup_kind: unknown kind '%s' — refusing spawn" % new_kind)
		queue_free()
		return
	kind = new_kind
	var def: Dictionary = WaveCatalog.kind_info(kind)
	score_value = int(def.get("score", 10))
	if hp > 0.0:
		health = hp
		max_health = hp
	if spd > 0.0:
		speed = spd

	shield_hp = 0.0
	max_shield = 0.0
	splits_into = 0
	is_mine = false
	_zig_amp = 0.0
	_zig_rate = 0.0
	_can_shoot = false
	_burst_remaining = 0
	_turret_paused = false
	_move_phase_t = 0.0
	_turret_offset = Vector2.ZERO
	_turret_barrel_len = 18.0
	_cruise_speed = speed if speed > 0.0 else 95.0
	_kit = EnemyKitsScr.make(kind)
	_kit.setup(self, hp, spd)

	_ensure_sprites()
	_apply_kind_visuals()
	_update_hp_label()

func _apply_kind_visuals() -> void:
	_ensure_sprites()
	var def: Dictionary = _kind_def()
	# Kind scale * HD display scale (sprites only — not the body).
	var sc: float = float(def.get("scale", 1.0)) * ShipSpritesScr.display_scale(kind)
	var tex: Texture2D = ShipSpritesScr.get_texture(kind)
	if _sprite:
		_sprite.texture = tex
		_sprite.scale = Vector2(sc, sc)
		_sprite.visible = true
		_sprite.modulate = Color.WHITE
	if _glow_sprite:
		_glow_sprite.texture = tex
		_glow_sprite.scale = Vector2(sc * 1.2, sc * 1.2)
		_glow_sprite.modulate = Color(1.15, 1.15, 1.35, 0.30)
		_glow_sprite.visible = true
	_apply_turret_visuals(sc)
	if _shield_sprite:
		# Full-body energy bubble — wraps the hull (not a flat ring on top).
		_shield_sprite.texture = ShipSpritesScr.get_shield_ring()
		_shield_sprite.visible = kind == "shield" and shield_hp > 0.0
		_shield_sprite.scale = Vector2(sc * 2.2, sc * 2.3)
		_shield_sprite.modulate = Color(0.55, 1.25, 1.65, 0.82)
		_shield_sprite.position = Vector2.ZERO
		_shield_sprite.z_index = 3
	if kind == "shield" and _sprite:
		_sprite.modulate = Color.WHITE
	if is_mine and _sprite:
		_sprite.modulate = Color(1.15, 0.9, 1.25)

	_fit_hitbox_to_sprite(sc)


func _apply_turret_visuals(hull_sc: float) -> void:
	if _turret_sprite == null:
		return
	var turret_kind: String = _kit.turret_kind() if _kit else ""
	if turret_kind.is_empty():
		_turret_sprite.visible = false
		return
	var ttex: Texture2D = ShipSpritesScr.get_texture(turret_kind)
	var tsc: float = ShipSpritesScr.display_scale(turret_kind) * 1.05
	_turret_sprite.texture = ttex
	# Slight hull-scale coupling so medium ships keep a readable turret.
	var sc_mul := clampf(hull_sc / 0.65, 0.85, 1.15)
	_turret_sprite.scale = Vector2(tsc * sc_mul, tsc * sc_mul)
	_turret_sprite.position = _turret_offset
	_turret_sprite.rotation = 0.0  # art points down (+Y)
	_turret_sprite.visible = true
	_turret_sprite.modulate = Color.WHITE
	if _glow_sprite:
		_glow_sprite.modulate = Color(1.25, 0.9, 0.55, 0.28)

## Match collision to solid sprite core (not soft glow / full 128² canvas).
func _fit_hitbox_to_sprite(display_sc: float) -> void:
	if collision == null:
		return
	var size := _measure_hitbox(display_sc)
	# Unique shape + deferred assign avoids "Can't change this state while flushing queries"
	# when minis spawn from a kill that happened inside body_entered.
	var rs := RectangleShape2D.new()
	rs.size = size
	collision.set_deferred("shape", rs)
	collision.set_deferred("position", Vector2.ZERO)

func _measure_hitbox(display_sc: float) -> Vector2:
	# Tight fallbacks (scaled for current display sizes) — used if image scan fails.
	var fallback := {
		"drone": Vector2(18, 20),
		"fast": Vector2(20, 24),
		"zigzag": Vector2(20, 24),
		"shield": Vector2(28, 34),
		"splitter": Vector2(32, 32),
		"mini": Vector2(18, 18),
		"spark": Vector2(18, 22),
		"tesla": Vector2(30, 34),
		"gunner": Vector2(30, 34),
		"burst_turret": Vector2(34, 38),
		"diver": Vector2(22, 26),
		"kamikaze": Vector2(28, 28),  # larger saw disk
	}
	var size: Vector2 = fallback.get(kind, Vector2(22, 22))

	var tex: Texture2D = null
	if _sprite:
		tex = _sprite.texture
	if tex == null:
		return size

	var img: Image = null
	if tex is ImageTexture:
		img = (tex as ImageTexture).get_image()
	elif tex.has_method("get_image"):
		img = tex.get_image()
	if img == null or img.is_empty():
		return size

	# The pixel scan is per-texture — cache it so per-frame re-fits (grower)
	# never re-walk the bitmap.
	var opaque: Vector2 = Vector2.ZERO
	var key := tex.get_instance_id()
	if _hitbox_opaque_cache.has(key):
		opaque = _hitbox_opaque_cache[key]
	else:
		opaque = _scan_opaque(img)
		_hitbox_opaque_cache[key] = opaque
	if opaque.x <= 0.0:
		return size
	return _hitbox_from_opaque(opaque, display_sc)


## Bounds of high-alpha hull pixels (solid silhouette, ignores glow fringe).
func _scan_opaque(img: Image) -> Vector2:
	var w := img.get_width()
	var h := img.get_height()
	if w < 2 or h < 2:
		return Vector2.ZERO
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	var step := 2 if w >= 64 else 1
	for y in range(0, h, step):
		for x in range(0, w, step):
			if img.get_pixel(x, y).a > 0.55:
				if x < min_x:
					min_x = x
				if y < min_y:
					min_y = y
				if x > max_x:
					max_x = x
				if y > max_y:
					max_y = y
	if max_x < min_x:
		return Vector2.ZERO
	return Vector2(float(max_x - min_x + 1), float(max_y - min_y + 1))


func _hitbox_from_opaque(opaque: Vector2, display_sc: float) -> Vector2:
	var opaque_w := opaque.x * display_sc
	var opaque_h := opaque.y * display_sc
	# ~55–62% of solid silhouette — fair near-misses, no ghost hits. The
	# grower is a round blob whose whole body is the threat — hug it at 90%.
	var frac_w := 0.90 if kind == "grower" else 0.56
	var frac_h := 0.90 if kind == "grower" else 0.58
	match kind:
		"fast":
			frac_w = 0.52
			frac_h = 0.58
		"drone":
			frac_w = 0.55
			frac_h = 0.58
		"shield":
			frac_w = 0.58
			frac_h = 0.55
		"splitter":
			frac_w = 0.58
			frac_h = 0.58
		"mini":
			frac_w = 0.60
			frac_h = 0.62
		"gunner", "burst_turret":
			frac_w = 0.56
			frac_h = 0.58
		"diver", "kamikaze":
			frac_w = 0.52
			frac_h = 0.55
	var size := Vector2(opaque_w * frac_w, opaque_h * frac_h)
	# Fodder hits are capped small; the grower's cap matches its full swell.
	var cap := 140.0 if kind == "grower" else 42.0
	size.x = clampf(size.x, 10.0, cap)
	size.y = clampf(size.y, 10.0, cap)
	return size

func _build_hp_bar() -> void:
	if _hp_bg != null:
		return
	_hp_bg = Polygon2D.new()
	_hp_bg.z_index = 10
	_hp_bg.color = Color(0.05, 0.05, 0.08, 0.75)
	_hp_bg.polygon = PackedVector2Array([-14, -28, 14, -28, 14, -24, -14, -24])
	add_child(_hp_bg)
	_hp_fill = Polygon2D.new()
	_hp_fill.z_index = 11
	_hp_fill.color = Color(1.0, 0.35, 0.4, 0.95)
	_hp_fill.polygon = PackedVector2Array([-13, -27, 13, -27, 13, -25, -13, -25])
	add_child(_hp_fill)
	if hp_label:
		hp_label.z_index = 12

func _physics_process(delta: float) -> void:
	if is_dead or not GameManager.is_running:
		return

	if is_split_child and is_zero_approx(_base_x):
		_base_x = global_position.x
	if _kit:
		_kit.physics(self, delta)
	else:
		velocity = Vector2(0.0, speed)
		move_and_slide()

	_pulse += delta * 6.0
	if _sprite:
		var base_sc: float = float(_kind_def().get("scale", 1.0))
		base_sc *= ShipSpritesScr.display_scale(kind)
		if _kit:
			base_sc *= _kit.scale_mul(self)
		_sprite.scale = Vector2(base_sc, base_sc)
		if _kit == null or not _kit.owns_rotation():
			_sprite.rotation = _kit.spin(self, _pulse) if _kit else 0.0
		_sprite.skew = 0.0
	if _glow_sprite and _sprite:
		_glow_sprite.scale = _sprite.scale * 1.2
		_glow_sprite.rotation = _sprite.rotation
		_glow_sprite.skew = 0.0
		var glow_a := 0.28 + 0.12 * sin(_pulse * 2.0)
		if _kit:
			_glow_sprite.modulate = _kit.glow_color(self, glow_a)
		else:
			_glow_sprite.modulate.a = glow_a
	if _turret_sprite and _turret_sprite.visible:
		var tk: String = _kit.turret_kind() if _kit else ""
		if tk.is_empty():
			tk = "burst_turret_gun" if kind == "burst_turret" else "gunner_turret"
		var tsc: float = ShipSpritesScr.display_scale(tk) * 1.05
		# Hard metal mount — never scale-pulse the gun.
		_turret_sprite.scale = Vector2(tsc, tsc)
		_turret_sprite.position = _turret_offset
	if _shield_sprite and shield_hp > 0.0:
		var sh_sc: float = float(_kind_def().get("scale", 1.0))
		sh_sc *= ShipSpritesScr.display_scale(kind)
		# Gentle breathe — bubble stays around the whole ship
		var pulse := 1.0 + 0.04 * sin(_pulse * 3.0)
		_shield_sprite.scale = Vector2(sh_sc * 2.2 * pulse, sh_sc * 2.3 * pulse)
		_shield_sprite.position = Vector2.ZERO
		_shield_sprite.modulate = Color(0.55, 1.25, 1.65, 0.55 + 0.28 * sin(_pulse * 3.0))

	if not has_leaked and global_position.y >= Playfield.LEAK_Y:
		_leak()


# --- Phase 3.1 shooting -------------------------------------------------------

func _in_fire_band() -> bool:
	# Only shoot once fully on-screen and not about to leak.
	return global_position.y > Playfield.TOP_BOUND + 28.0 \
			and global_position.y < Playfield.LEAK_Y - 90.0


func _update_gunner_shots(delta: float) -> void:
	_shot_cd -= delta
	if _shot_cd > 0.0 or not _in_fire_band():
		return
	_fire_aimed_shot(0.0)
	_shot_cd = _shot_interval


func _update_burst_turret(delta: float) -> void:
	# Mid-burst: hold still and empty dual-barrel salvos (2 bolts at once).
	if _burst_remaining > 0:
		_turret_paused = true
		velocity = Vector2.ZERO
		move_and_slide()
		_shot_cd -= delta
		if _shot_cd <= 0.0 and _in_fire_band():
			_fire_dual_aimed()
			_burst_remaining -= 1
			_shot_cd = _burst_gap if _burst_remaining > 0 else 0.0
			if _burst_remaining <= 0:
				_turret_paused = false
				_move_phase_t = randf_range(1.15, 1.65)
		return

	# Cruise phase
	_turret_paused = false
	_move_phase_t -= delta
	velocity = Vector2(0.0, _cruise_speed)
	move_and_slide()
	if _move_phase_t <= 0.0 and _in_fire_band():
		_burst_remaining = 2  # two dual-barrel salvos per pause
		_shot_cd = 0.12  # short telegraph before first pair
		_turret_paused = true


# --- Phase 4.1 ion storm: spark crackle + tesla lance ------------------------

## Grower slime: slow straight descent while it swells. HP is its size — it
## gains health continuously up to its cap (~29 HP/s on a 200 cap), and every
## hit shrinks it by the bolt's damage (×2 for slimes, so bolts carve 10).
## The heal keeps a half-killed blob regrowing in ~3.5s if you look away, but
## 2× damage means a fully focused wall dies in a few seconds — commit to it
## while the turrets keep shooting. Ignore it and it becomes a 200-HP soft
## wall; keep the highest-value blob trimmed.
func _update_grower(delta: float) -> void:
	if health < max_health:
		health = minf(max_health, health + max_health * (1.0 - GROWER_SPAWN_FRAC) / GROWER_GROW_TIME * delta)
	var k := clampf(health / max_health, 0.0, 1.0)
	_grower_scale_k = lerpf(GROWER_SCALE_FLOOR, GROWER_SCALE_MAX, k)
	damage_to_player = lerpf(GROWER_HIT_DMG_MIN, GROWER_HIT_DMG_MAX, k)
	# Hitbox follows the swelling body (opaque scan is cached per texture).
	_fit_hitbox_to_sprite(ShipSpritesScr.display_scale("grower") * _grower_scale_k)
	# The hp number ticks up as the blob swells (throttled — cheap).
	_grower_label_t += delta
	if _grower_label_t >= 0.2:
		_grower_label_t = 0.0
		_update_hp_label()
	velocity = Vector2(0.0, speed)
	move_and_slide()

## S9 dive missile: cruises down to a high hold, waits a random beat (with
## a subtle aim bob), rotates its sprite toward the player (the telegraph),
## then dashes in a straight line at the locked point and off the arena.
## It is unkillable — bullets pass right through it — so the dodge is the
## whole game; the hold contact hurts, and so does the dash.
func _update_diver(delta: float) -> void:
	match _diver_state:
		"descend":
			velocity = Vector2(0.0, speed)
			move_and_slide()
			if global_position.y >= _diver_hold_y:
				_diver_state = "wait"
				_diver_t = randf_range(0.6, DIVER_WAIT_MAX)
				velocity = Vector2.ZERO
		"wait":
			# Random pause at the hold; the aim bob reads as a targeting
			# needle while the lock line resolves.
			velocity = Vector2.ZERO
			_diver_t -= delta
			global_position.y = _diver_hold_y + sin(_diver_t * 3.5) * DIVER_TELEGRAPH_AMP
			if _diver_t <= 0.0:
				_diver_state = "aim"
				_diver_t = DIVER_LOCK_TIME
				var p := get_tree().get_first_node_in_group("player") as Node2D
				var aim := Vector2(global_position.x, Playfield.PLAYER_Y)
				if p and is_instance_valid(p) and not GameManager.outro_active:
					aim = p.global_position
				_diver_dir = (aim - global_position).normalized()
				if _diver_dir.length_squared() < 0.0001:
					_diver_dir = Vector2.DOWN
				Sfx.play("phase", 0.8)
		"aim":
			# Turn toward the locked point + blink — the telegraph. Fire once
			# the lock resolves.
			velocity = Vector2.ZERO
			_diver_t -= delta
			var target_rot := Vector2.DOWN.angle_to(_diver_dir)
			if _sprite:
				_sprite.rotation = lerp_angle(_sprite.rotation, target_rot,
					1.0 - pow(0.0001, delta))
				_sprite.modulate = Color(2.6, 1.9, 2.9) if int(_diver_t * 14.0) % 2 == 0 else Color.WHITE
			if _diver_t <= 0.0:
				_diver_state = "dash"
				if _sprite:
					_sprite.rotation = target_rot
					_sprite.modulate = Color.WHITE
				Sfx.play("shoot", 0.75)
		"dash":
			# Locked straight line — no further tracking. Fly through the
			# target and keep going until it exits the arena.
			velocity = _diver_dir * DIVER_DIVE_SPEED
			global_position += velocity * delta
			if _diver_hit_cd <= 0.0:
				var p := get_tree().get_first_node_in_group("player") as Node2D
				var p_dead := true
				if p and is_instance_valid(p):
					p_dead = bool(p.get("is_dead")) if "is_dead" in p else false
				if p and is_instance_valid(p) and not p_dead \
						and global_position.distance_to(p.global_position) < 34.0:
					_diver_hit_cd = 0.5
					if p.has_method("take_damage") and not GameManager.outro_active:
						p.take_damage(damage_to_player, true)
					Sfx.play("hurt", 0.9)
			if absf(global_position.x) > Playfield.RIGHT_BOUND + DIVER_EXIT_MARGIN \
					or global_position.y > Playfield.BOTTOM_BOUND + DIVER_EXIT_MARGIN \
					or global_position.y < Playfield.TOP_BOUND - DIVER_EXIT_MARGIN:
				_die(true)  # flew off the arena — clean miss, tidy up
				return
	if _diver_hit_cd > 0.0:
		_diver_hit_cd -= delta
	elif _diver_state in ["descend", "wait", "aim"] and not GameManager.outro_active:
		# Descend / wait / aim phases: the stationary missile is still a solid
		# hazard — touching it while it waits still hurts (no second wind).
		var p := get_tree().get_first_node_in_group("player") as Node2D
		if p and is_instance_valid(p) and "is_dead" in p and not bool(p.is_dead) \
				and global_position.distance_to(p.global_position) < 30.0:
			_diver_hit_cd = 0.5
			if p.has_method("take_damage"):
				p.take_damage(damage_to_player, true)
			Sfx.play("hurt", 0.9)

## S9 kamikaze: spinning circular saw. Enters from above like a normal enemy,
## cruises to the hover line, then wait → telegraph → charge (3–5 dashes).
## Sprite spins continuously. Contact hurts only during the charge dash; if it
## survives every charge it self-destructs with a blast slightly bigger than
## itself (same damage as a ram). Amber/steel — not the pink mini mine.
func _update_kamikaze(delta: float) -> void:
	_kamikaze_life += delta
	var p := get_tree().get_first_node_in_group("player") as Node2D
	var p_dead := false
	if p and is_instance_valid(p):
		p_dead = bool(p.get("is_dead")) if "is_dead" in p else false
	match _kamikaze_state:
		"enter":
			# Float in like any field enemy — straight descent until it
			# reaches the hover line, then the hunt starts (no bounce-back:
			# wait picks up right where the descent ends).
			velocity = Vector2(0.0, _cruise_speed)
			if global_position.y >= KAMIKAZE_HOVER_Y:
				_kamikaze_state = "wait"
				_kamikaze_t = randf_range(1.0, 3.0)  # first-charge countdown
		"wait":
			# Retreat toward high ground with a gentle bob; the timer is the
			# charge countdown (first one 1–3s after the intro, then 0.8–1.6s).
			var home := Vector2(_kamikaze_home_x, KAMIKAZE_HOVER_Y + sin(_kamikaze_life * 2.1) * 10.0)
			var to_home := home - global_position
			velocity = (to_home.normalized() if to_home.length_squared() > 1.0 else Vector2.ZERO) * KAMIKAZE_CRUISE
			_kamikaze_t -= delta
			if _kamikaze_t <= 0.0:
				_kamikaze_state = "telegraph"
				_kamikaze_t = KAMIKAZE_TELEGRAPH
				var aim := Vector2(global_position.x, Playfield.PLAYER_Y)
				if p and is_instance_valid(p) and not p_dead:
					aim = p.global_position
				_kamikaze_aim = aim
				if _sprite:
					_sprite.modulate = Color(2.4, 2.0, 0.7)  # amber arming flash
				Sfx.play("phase", 0.8)
		"telegraph":
			# Hard blink on the locked aim, then commit.
			velocity = Vector2.ZERO
			_kamikaze_t -= delta
			if _sprite:
				_sprite.modulate = Color(2.4, 2.0, 0.7) if int(_kamikaze_t * 14.0) % 2 == 0 else Color.WHITE
			if _kamikaze_t <= 0.0:
				_kamikaze_state = "charge"
				# Flight time sized so the dash crosses KAMIKAZE_PASS_Y past the
				# lock point in its commit direction — it never stops in the
				# player's row (up or down).
				var descending := _kamikaze_aim.y - global_position.y >= 0.0
				var pass_y := _kamikaze_aim.y + (KAMIKAZE_PASS_Y if descending else -KAMIKAZE_PASS_Y)
				_kamikaze_t = maxf(absf(pass_y - global_position.y) / KAMIKAZE_CHARGE_SPEED, 0.3)
				_kamikaze_dir = (_kamikaze_aim - global_position).normalized()
				if descending:
					if _kamikaze_dir.y < 0.05:
						_kamikaze_dir.y = 0.05  # commit downward-ish
				else:
					if _kamikaze_dir.y > -0.05:
						_kamikaze_dir.y = -0.05  # player above — commit upward-ish
				_kamikaze_dir = _kamikaze_dir.normalized()
				Sfx.play("shoot", 0.75)
		"charge":
			velocity = _kamikaze_dir * KAMIKAZE_CHARGE_SPEED
			_kamikaze_t -= delta
			var done := _kamikaze_t <= 0.0
			if not done and _kamikaze_dir.y > 0.0 \
					and global_position.y >= _kamikaze_aim.y + KAMIKAZE_PASS_Y:
				done = true  # crossed below the lock point — pull up
			if not done and _kamikaze_dir.y < 0.0 \
					and global_position.y <= _kamikaze_aim.y - KAMIKAZE_PASS_Y:
				done = true  # crossed above the lock point — pull back
			if done:
				if _sprite:
					_sprite.modulate = Color.WHITE
				_kamikaze_charges -= 1
				if _kamikaze_charges <= 0:
					_kamikaze_blowup()  # final charge — self-destruct blast
					return
				_kamikaze_state = "wait"
				_kamikaze_t = randf_range(0.8, 1.6)
	move_and_slide()
	global_position.x = clampf(global_position.x, Playfield.LEFT_BOUND + 12.0, Playfield.RIGHT_BOUND - 12.0)
	# In "enter" the stinger is still floating in from above — no top clamp,
	# or the -360/-260 spawn instantly snaps to the top edge instead of
	# entering the screen like a normal enemy.
	if _kamikaze_state != "enter":
		global_position.y = clampf(global_position.y, Playfield.TOP_BOUND + 30.0, Playfield.BOTTOM_BOUND + 40.0)
	# Contact hazard ONLY while charging — the dodge moment. Between charges
	# the stinger is "recovering": no point-blank punishment for a dodge.
	if _kamikaze_state == "charge" and p and is_instance_valid(p) and not p_dead \
			and not GameManager.outro_active \
			and global_position.distance_to(p.global_position) < 30.0:
		# _explode_mine already applies the ram — do not take_damage first
		# or a charge is a double-hit (48 instead of 24, both shield-piercing).
		_explode_mine(p)
		return

## Final-charge self-destruct: the kamikaze survived every charge — it
## detonates with a blast slightly bigger than its body that deals the
## same damage as a direct ram hit. Kill it before then, or be outside
## the radius when the last charge completes.
func _kamikaze_blowup() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	if collision:
		collision.set_deferred("disabled", true)
	var p := get_tree().get_first_node_in_group("player") as Node2D
	var p_dead := true
	if p and is_instance_valid(p):
		p_dead = bool(p.get("is_dead")) if "is_dead" in p else false
	if p and is_instance_valid(p) and not p_dead and not GameManager.outro_active \
			and global_position.distance_to(p.global_position) < KAMIKAZE_BLAST_R:
		if p.has_method("take_damage"):
			p.take_damage(damage_to_player, true)
	GameManager.register_kill(score_value)
	Sfx.play("kill", randf_range(0.75, 0.95))
	_kamikaze_blast_fx()
	var main := get_tree().current_scene
	if main and main.has_method("add_screen_shake"):
		main.add_screen_shake(2.2, 0.12)
	_finish_death()

func _kamikaze_blast_fx() -> void:
	var world := get_parent()
	if world == null:
		return
	for i in 2:
		var p := CPUParticles2D.new()
		p.emitting = true
		p.one_shot = true
		p.explosiveness = 1.0
		p.amount = 26 if i == 0 else 12
		p.lifetime = 0.4
		p.direction = Vector2(0, -1)
		p.spread = 360.0
		p.initial_velocity_min = 60.0
		p.initial_velocity_max = 210.0
		p.gravity = Vector2(0, 60)
		p.scale_amount_min = 2.0
		p.scale_amount_max = 5.5
		p.color = Color(1.7, 0.6, 1.45, 0.95) if i == 0 else Color(1.5, 0.85, 0.35)
		p.z_index = 30
		world.add_child(p)
		p.global_position = global_position
		p.finished.connect(p.queue_free)

## Crackle dart: slow sine weave. Its identity is dodging: right before a
## player bolt would connect, it blips sideways away from that bolt. The blip
## is on a ~3s cooldown, so the kill rhythm is shoot -> blip -> shoot again
## within 3s -> dead.
func _update_spark(delta: float) -> void:
	_blip_until -= delta
	if _blip_until > 0.0:
		# Fast lateral slide — reads as a crackle blink, never a frame snap.
		global_position.x = move_toward(global_position.x, _blip_x, 950.0 * delta)
	else:
		_zig_t += delta * _zig_rate
		var target_x := _base_x + sin(_zig_t) * _zig_amp
		target_x = clampf(target_x, Playfield.LEFT_BOUND + 12.0, Playfield.RIGHT_BOUND - 12.0)
		global_position.x = move_toward(global_position.x, target_x, absf(speed) * 0.9 * delta)
	global_position.y += speed * delta
	_blip_cd -= delta
	_scan_incoming_bolt()

## Player bolts fly straight up; if one is close and heading at us, dodge.
func _scan_incoming_bolt() -> void:
	if _blip_cd > 0.0 or _blip_until > 0.0:
		return
	var bolt := CombatFxScr.incoming_bolt_at(self, SPARK_DODGE_RANGE)
	if bolt:
		_dodge_bolt(bolt)

## Blip away from the incoming bolt's lane; the bolt sails through where we
## were. Dodges once per cooldown, so a follow-up shot inside the CD lands.
func _dodge_bolt(bolt: Node2D) -> void:
	_blip_cd = SPARK_DODGE_CD
	_blip_x = CombatFxScr.dodge_x_from_bolt(self, bolt, 150.0, 210.0, 12.0, 120.0)
	_blip_until = SPARK_DODGE_BLIP
	Sfx.play("hit", 0.6)


## Tesla: cruise → stop → 0.9s charge (telegraph line) → lightning lance 0.35s.
func _update_tesla(delta: float) -> void:
	match _tesla_state:
		"cruise":
			velocity = Vector2(0.0, _cruise_speed)
			move_and_slide()
			# The camera shows ~140px above the arena top (viewport 720 @ zoom
			# 0.95 centered at y=20), so SPAWN_Y is visible from frame one.
			# Charge as soon as the hull is ~60px on screen (~1.2s of cruise)
			# — the lance is full-screen anyway, the pre-charge wait should
			# stay short.
			if global_position.y > Playfield.TOP_BOUND - 80.0 + _spawn_y_offset:
				_tesla_state = "charge"
				_tesla_t = 0.9
				# Full screen: always reach the bottom edge, wherever we stand.
				_lance_len = Playfield.BOTTOM_BOUND - global_position.y + 40.0
				_lance_setup()
				_lance_show(true)
				# Charge-up is quick here — no charge sound, the fire blast
				# carries the audio cue.
		"charge":
			velocity = Vector2.ZERO
			_tesla_t -= delta
			_update_lance_visual(true)
			if _tesla_t <= 0.0:
				_tesla_state = "fire"
				_tesla_t = 0.35
				_lance_tick = 0.0
				_lance_show(false)
				Sfx.play("laser_fire", 0.8)
		"fire":
			velocity = Vector2.ZERO
			_tesla_t -= delta
			_update_lance_visual(false)
			_lance_tick -= delta
			if _lance_tick <= 0.0:
				_lance_tick = 0.12
				_lance_hit_player()
			if _tesla_t <= 0.0:
				_lance_end()
				_tesla_state = "recover"
				_tesla_t = randf_range(1.0, 1.4)
		"recover":
			velocity = Vector2(0.0, _cruise_speed * 0.5)
			move_and_slide()
			_tesla_t -= delta
			if _tesla_t <= 0.0:
				_tesla_state = "cruise"


func _lance_setup() -> void:
	if _lance_node != null:
		return
	_lance_node = Node2D.new()
	_lance_node.name = "TeslaLance"
	_lance_node.z_index = 6
	add_child(_lance_node)
	_lance_glow = Polygon2D.new()
	_lance_glow.color = Color(0.35, 0.85, 1.7, 0.22)
	_lance_node.add_child(_lance_glow)
	_lance_poly = Polygon2D.new()
	_lance_poly.color = Color(0.7, 1.35, 2.0, 0.9)
	_lance_node.add_child(_lance_poly)


## Jagged outline down the lane (+Y); jitter makes it flicker like a live arc.
func _lance_outline(jitter: float) -> PackedVector2Array:
	var n := 9
	var out := PackedVector2Array()
	for i in n:
		var t := float(i) / float(n - 1)
		var y := t * _lance_len
		var w := LANCE_HALF_W * (1.0 + 0.45 * sin(_pulse * 42.0 + float(i) * 2.1) * jitter)
		out.append(Vector2(-w, y))
	for i in range(n - 1, -1, -1):
		var t := float(i) / float(n - 1)
		var y := t * _lance_len
		var w := LANCE_HALF_W * (1.0 + 0.45 * sin(_pulse * 42.0 + float(i) * 2.1) * jitter)
		out.append(Vector2(w, y))
	return out


func _update_lance_visual(charging: bool) -> void:
	if _lance_node == null:
		return
	if charging:
		# Telegraph: thin, dim, flickering — shows the lane being lined up.
		_lance_glow.polygon = _lance_outline(1.0)
		_lance_glow.color = Color(0.35, 0.85, 1.7, 0.14 + 0.1 * absf(sin(_pulse * 22.0)))
		_lance_poly.polygon = _lance_outline(0.7)
		_lance_poly.color = Color(0.7, 1.35, 2.0, 0.16 + 0.14 * absf(sin(_pulse * 26.0)))
	else:
		_lance_glow.polygon = _lance_outline(1.0)
		_lance_glow.color = Color(0.35, 0.85, 1.7, 0.3)
		_lance_poly.polygon = _lance_outline(1.0)
		_lance_poly.color = Color(0.85, 1.5, 2.1, 0.95)


func _lance_show(charging: bool) -> void:
	if _lance_node == null:
		return
	_lance_node.visible = true
	_update_lance_visual(charging)


func _lance_hit_player() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null or not is_instance_valid(p):
		return
	var dead := "is_dead" in p and bool(p.is_dead)
	if dead:
		return
	var rel := p.global_position - global_position
	if rel.y > 0.0 and rel.y < _lance_len and absf(rel.x) < LANCE_HALF_W + 4.0:
		if p.has_method("take_damage"):
			p.take_damage(_shot_damage)


func _lance_end() -> void:
	if _lance_node:
		_lance_node.visible = false
	Sfx.stop("laser_charge")
	Sfx.stop("laser_fire")


func _aim_dir(spread_deg: float = 0.0) -> Vector2:
	var dir := Vector2.DOWN
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and is_instance_valid(p):
		var dead := false
		if "is_dead" in p:
			dead = bool(p.is_dead)
		if not dead:
			var to_p := p.global_position - global_position
			if to_p.length_squared() > 4.0:
				dir = to_p.normalized()
				# Soft clamp: never fire hard upward (reads as unfair sniper)
				if dir.y < 0.15:
					dir.y = 0.15
					dir = dir.normalized()
	if absf(spread_deg) > 0.01:
		dir = dir.rotated(deg_to_rad(spread_deg))
	return dir


func _aim_turret_visual() -> void:
	if _turret_sprite == null or not _turret_sprite.visible:
		return
	var dir := _aim_dir(0.0)
	# Turret art points down (+Y); Godot 0 rad = +X, so subtract PI/2.
	_turret_sprite.rotation = dir.angle() - PI * 0.5


func _fire_aimed_shot(spread_deg: float = 0.0) -> void:
	if is_dead or not is_instance_valid(self):
		return
	var world := get_parent()
	if world == null:
		return
	var dir := _aim_dir(spread_deg)
	_aim_turret_visual()
	var mount := global_position + _turret_offset
	var origin := mount + dir * _turret_barrel_len
	_spawn_fodder_bolt(world, origin, dir)
	_muzzle_flash(origin, dir)
	Sfx.play("shoot", randf_range(0.55, 0.72))


## Dual barrels fire together (burst_turret art has two muzzles).
func _fire_dual_aimed() -> void:
	if is_dead or not is_instance_valid(self):
		return
	var world := get_parent()
	if world == null:
		return
	var dir := _aim_dir(0.0)
	_aim_turret_visual()
	var mount := global_position + _turret_offset
	# Perpendicular offset matches dual-barrel spacing on the sprite.
	var perp := Vector2(-dir.y, dir.x)
	var barrel_sep := 7.0
	for side: float in [-1.0, 1.0]:
		var origin: Vector2 = mount + dir * _turret_barrel_len + perp * side * barrel_sep
		_spawn_fodder_bolt(world, origin, dir)
		_muzzle_flash(origin, dir)
	Sfx.play("shoot", randf_range(0.5, 0.65))


func _spawn_fodder_bolt(world: Node, origin: Vector2, dir: Vector2) -> void:
	CombatFxScr.spawn_enemy_bolt(world, origin, dir, _shot_speed, _shot_damage, "fodder", 3.2)


func _update_mine(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	var dir := Vector2.DOWN
	if p and is_instance_valid(p):
		var dead := false
		if "is_dead" in p:
			dead = bool(p.is_dead)
		if not dead:
			var to_p := p.global_position - global_position
			var dist := to_p.length()
			if dist < _mine_explode_r:
				_explode_mine(p)
				return
			if dist > 2.0:
				dir = to_p / dist
	# Slow home — slight downward bias so they still advance the lane
	var home := dir * _mine_home_speed + Vector2(0.0, _mine_home_speed * 0.22)
	velocity = home
	move_and_slide()
	global_position.x = clampf(global_position.x, Playfield.LEFT_BOUND + 10.0, Playfield.RIGHT_BOUND - 10.0)


func _explode_mine(player: Node) -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	if collision:
		collision.set_deferred("disabled", true)
	if player and player.has_method("take_damage") and not GameManager.outro_active:
		player.take_damage(damage_to_player, true)
	GameManager.register_kill(score_value)
	Sfx.play("kill", randf_range(0.75, 0.95))
	_mine_burst_fx()
	_finish_death()


## Boss-kill chain reaction: bang + FX, no player damage, no score double-dip.
func detonate_cinematic() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	if collision:
		collision.set_deferred("disabled", true)
	Sfx.play("kill", randf_range(0.7, 1.15))
	if is_mine:
		_mine_burst_fx()
	else:
		_death_burst()
	_finish_death()


func _mine_burst_fx() -> void:
	var world := get_parent()
	if world == null:
		return
	var p := CPUParticles2D.new()
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 22
	p.lifetime = 0.35
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 50.0
	p.initial_velocity_max = 160.0
	p.scale_amount_min = 1.8
	p.scale_amount_max = 4.0
	p.color = Color(1.5, 0.45, 1.2, 0.95)
	p.z_index = 30
	world.add_child(p)
	p.global_position = global_position
	p.finished.connect(p.queue_free)


func _muzzle_flash(origin: Vector2, dir: Vector2) -> void:
	var world := get_parent()
	if world == null:
		return
	var p := CPUParticles2D.new()
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 10
	p.lifetime = 0.12
	p.direction = dir
	p.spread = 28.0
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 110.0
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.8
	p.color = Color(1.6, 0.85, 0.35, 0.95)
	p.z_index = 25
	world.add_child(p)
	p.global_position = origin
	p.finished.connect(p.queue_free)
	# Brief muzzle tint — skip burst: dual salvos stacked tweens and left it yellow.
	if _sprite and is_instance_valid(_sprite) and kind != "burst_turret":
		_sprite.modulate = Color(1.8, 1.4, 0.8)
		var tw := create_tween()
		tw.tween_property(_sprite, "modulate", Color.WHITE, 0.1)

func take_damage(amount: float) -> void:
	if is_dead:
		return
	if kind == "diver":
		# Unkillable dive missile: bullets clink off, nothing sticks.
		if _sprite:
			_sprite.modulate = Color(2.6, 2.2, 2.6)
			var twk := create_tween()
			twk.tween_property(_sprite, "modulate", Color.WHITE, 0.06)
		return
	if shield_hp > 0.0:
		var absorbed := minf(shield_hp, amount)
		shield_hp -= absorbed
		amount -= absorbed
		_update_hp_label()
		Sfx.play("hit", 1.35)
		if _shield_sprite:
			_shield_sprite.modulate = Color(1.6, 1.9, 2.2, 1.0)
			var tws := create_tween()
			tws.tween_property(_shield_sprite, "modulate", Color(0.55, 1.2, 1.6, 0.85), 0.1)
		if shield_hp <= 0.0:
			shield_hp = 0.0
			_on_shield_broken()
		if amount <= 0.0:
			return

	# Slime jelly: every bolt carves a visible chunk (2x damage) — HP is size,
	# so the shrink and the hp drop are the same event. S8-only in practice
	# (growers spawn only there; viscid slimes use Boss.take_damage).
	if kind == "grower":
		amount *= 2.0

	health -= amount
	_update_hp_label()
	Sfx.play("hit", randf_range(0.95, 1.15))
	if _sprite:
		_sprite.modulate = Color(2.2, 1.5, 1.5)
		var tw := create_tween()
		# Shield-broken hull stays slightly dimmer cyan-blue
		var rest := Color(0.75, 0.85, 1.0) if kind == "shield" and max_shield > 0.0 and shield_hp <= 0.0 else Color.WHITE
		tw.tween_property(_sprite, "modulate", rest, 0.09)
	if health <= 0.0:
		_die(false)

func _on_shield_broken() -> void:
	## Barrier pops — body art has no shield; ring fades and hull dims.
	Sfx.play("phase", 1.4)
	if _shield_sprite and is_instance_valid(_shield_sprite):
		var tw := create_tween()
		tw.tween_property(_shield_sprite, "modulate:a", 0.0, 0.18)
		tw.parallel().tween_property(_shield_sprite, "scale", _shield_sprite.scale * 1.35, 0.18)
		tw.tween_callback(func():
			if is_instance_valid(_shield_sprite):
				_shield_sprite.visible = false
		)
	if _sprite:
		var twb := create_tween()
		_sprite.modulate = Color(1.4, 1.6, 2.0)
		twb.tween_property(_sprite, "modulate", Color(0.75, 0.85, 1.0), 0.2)
	var main := get_tree().current_scene
	if main and main.has_method("spawn_float_text"):
		main.spawn_float_text(global_position + Vector2(0, -20), "SHIELD DOWN", Color(0.5, 1.2, 1.5))

func _leak() -> void:
	has_leaked = true
	Sfx.play("leak", randf_range(0.9, 1.15))
	# Dive-style enemies (diver / kamikaze): a dodged dive is a clean miss —
	# no back-door leak damage for something that was telegraphed to read.
	if _no_leak_damage:
		_die(true)
		return
	var leak_dmg := maxf(1.0, health + shield_hp)
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("take_damage"):
		player.take_damage(leak_dmg)
	_die(true)

func _die(from_leak: bool) -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	# Disable collision immediately so physics flush doesn't re-hit a dying body
	if collision:
		collision.set_deferred("disabled", true)
	if not from_leak:
		GameManager.register_kill(score_value)
		_death_burst()
		Sfx.play("kill", randf_range(0.9, 1.1))
		if splits_into > 0 and not is_split_child:
			# Must not add_child / rewrite CollisionShape during body_entered physics flush.
			# Also register minis BEFORE emitting died so the wave counter never hits 0 early.
			call_deferred("_spawn_splits_then_finish")
			return
	else:
		_leak_fx()
	_finish_death()

func _spawn_splits_then_finish() -> void:
	_spawn_splits()
	_finish_death()

func _finish_death() -> void:
	if not is_instance_valid(self):
		return
	died.emit()
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.35, 0.2), 0.1)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.12)
	tw.tween_callback(queue_free)

func _spawn_splits() -> void:
	if not is_instance_valid(self):
		return
	var world := get_parent()
	if world == null:
		return
	var scene := load("res://scenes/enemies/BasicEnemy.tscn") as PackedScene
	if scene == null:
		return
	var mini_hp := maxf(6.0, max_health * 0.4)
	# Mines home slowly — do not inherit tank/descend burst speed.
	var mini_spd := clampf(speed * 0.55, 28.0, 42.0)
	var origin := global_position
	var split_count := splits_into
	for i in split_count:
		var child: Node = scene.instantiate()
		if child == null:
			continue
		var side := -1.0 if i == 0 else 1.0
		var spawn_pos := origin + Vector2(side * 28.0, -8.0)
		# Pre-place so physics never sees the mini at world origin (ghost bolt hits).
		if child is Node2D:
			(child as Node2D).position = spawn_pos
		world.add_child(child)
		if child is Node2D:
			(child as Node2D).global_position = spawn_pos
		if child.has_method("setup_kind"):
			child.setup_kind("mini", mini_hp, mini_spd)
		if "is_split_child" in child:
			child.is_split_child = true
		if "_base_x" in child:
			child.set("_base_x", (child as Node2D).global_position.x)
		var main := get_tree().current_scene
		if main and main.has_node("LevelRunner"):
			var lr = main.get_node("LevelRunner")
			if lr.has_method("register_spawned_enemy"):
				lr.register_spawned_enemy(child)

func _leak_fx() -> void:
	var world := get_parent()
	if world == null:
		return
	var p := CPUParticles2D.new()
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 10
	p.lifetime = 0.3
	p.direction = Vector2(0, 1)
	p.spread = 50.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 90.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	p.color = Color(1.0, 0.3, 0.35, 0.8)
	p.z_index = 30
	world.add_child(p)
	p.global_position = global_position
	p.finished.connect(p.queue_free)

func _death_burst() -> void:
	var world := get_parent()
	if world == null:
		return
	for i in 2:
		var p := CPUParticles2D.new()
		p.emitting = true
		p.one_shot = true
		p.explosiveness = 0.95
		p.amount = 14 if i == 0 else 8
		p.lifetime = 0.4
		p.direction = Vector2(0, -1)
		p.spread = 180.0
		p.initial_velocity_min = 40.0
		p.initial_velocity_max = 180.0
		p.gravity = Vector2(0, 200)
		p.scale_amount_min = 1.5
		p.scale_amount_max = 4.5
		p.color = enemy_color if i == 0 else Color(1.4, 0.9, 0.4)
		# Above black holes / ships so kills on a well still read clearly.
		p.z_index = 30
		world.add_child(p)
		p.global_position = global_position
		p.finished.connect(p.queue_free)
	var main := get_tree().current_scene
	if main and main.has_method("add_screen_shake"):
		main.add_screen_shake(1.8, 0.09)

func _update_hp_label() -> void:
	if kind == "diver":
		# Unkillable — no health to show.
		if hp_label:
			hp_label.visible = false
		if _hp_bg:
			_hp_bg.visible = false
		if _hp_fill:
			_hp_fill.visible = false
		return
	if hp_label:
		if shield_hp > 0.0:
			hp_label.text = "%d+%d" % [int(ceil(health)), int(ceil(shield_hp))]
		else:
			hp_label.text = str(maxi(0, int(ceil(health))))
	if _hp_fill and max_health > 0.0:
		var ratio := clampf(health / max_health, 0.0, 1.0)
		var half := 13.0 * ratio
		_hp_fill.polygon = PackedVector2Array([-13, -27, -13 + half * 2.0, -27, -13 + half * 2.0, -25, -13, -25])
		if shield_hp > 0.0:
			_hp_fill.color = Color(0.4, 0.9, 1.3)
		elif ratio > 0.5:
			_hp_fill.color = Color(1.0, 0.4, 0.45)
		elif ratio > 0.25:
			_hp_fill.color = Color(1.2, 0.75, 0.25)
		else:
			_hp_fill.color = Color(1.3, 0.25, 0.2)
