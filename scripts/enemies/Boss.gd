extends CharacterBody2D

## Bosses: Overseer, Warden, Harbinger, Apex, Nexus, Tyrant — free-arena movement + patterned fire.
## Player can fly full 2D; harder bosses use clock/radial shots and (Apex) a barrier laser.
## Nexus: large mine-layer with dual aiming gunner turrets (no laser / clock rings).
## Tyrant: gravity flagship — pull pulse + temporary black-hole wells + void rings.

const ShipSpritesScr = preload("res://scripts/systems/ShipSprites.gd")
const BossKitsScr = preload("res://scripts/enemies/BossKits.gd")

@export var speed: float = 55.0
@export var health: float = 380.0
@export var damage_to_player: float = 28.0
@export var score_value: int = 200
@export var shot_damage: float = 11.0
@export var shot_speed: float = 175.0

var max_health: float = 380.0
var _kit
var is_dead: bool = false
## True after multi-bang death FX finishes (LevelRunner waits on this / free).
var death_fx_done: bool = false
var has_leaked: bool = false
var _phase: int = 1
var _strafe_dir: float = 1.0
var _time: float = 0.0
var _fire_cd: float = 0.0
var _intro_left: float = 1.1
var _can_fight: bool = false
var _display_name: String = "OVERSEER"
var _boss_id: String = "overseer"
var _hp_bg: Polygon2D
var _hp_fill: Polygon2D
var _aura_pulse: float = 0.0
var _dash_cd: float = 0.0
var _dash_vel: Vector2 = Vector2.ZERO
var _orbit_angle: float = 0.0
var _theme_color: Color = Color(0.92, 0.16, 0.3)
var _hold_y: float = -70.0
var _sprite: Sprite2D
var _glow_sprite: Sprite2D
var _ship_scale: float = 1.15
var _entered: bool = false

# Warden sequential clock sweep (fires hour-marks one-by-one around the circle)
var _sweep_active: bool = false
var _sweep_left: int = 0
var _sweep_cd: float = 0.0
var _sweep_angle: float = 0.0
var _sweep_step: float = 0.0
var _sweep_spd: float = 160.0
var _sweep_dmg: float = 10.0

# Apex barrier laser: long charge telegraph → solid beam while Apex chases
var _laser_cd: float = 4.0
var _laser_charge_left: float = 0.0
var _laser_left: float = 0.0
var _laser_angle: float = 0.0
var _laser_node: Node2D
var _laser_poly: Polygon2D
var _laser_glow: Polygon2D
var _laser_tick: float = 0.0
var _laser_charging: bool = false
## Sticky: while true the hull keeps backing up toward the top (player hides
## behind/above it). Clears only when the player is clearly back in front —
## hysteresis so the hull never bounces between the hold band and the retreat.
var _laser_retreating: bool = false
const LASER_LENGTH := 520.0
# Wide enough that the hull's 35px clamp margin can't leave a wall-side blind
# spot: hull stops at ±265, beam half-width 30 reaches ±295 into the player's
# hitbox (30x26) hugging the ±300 wall.
const LASER_HALF_W := 30.0
const LASER_DMG := 18.0
const LASER_CHARGE := 1.5  # short telegraph — matches laser_charge.wav + sector apex telegraph
const LASER_DURATION_MIN := 1.8
const LASER_DURATION_MAX := 2.2
## Lateral chase while the beam is live. SLOW: a running player outruns it —
## reverse and the beam keeps gliding to the stale lane, which is the dodge
## window. The beam rides the hull (always centered on it).
const APEX_LASER_CHASE := 110.0
## Backing up when the player slips behind (above) the hull during the attack.
const APEX_LASER_RETREAT := 190.0

# Nexus dual gunner turrets + mine layer
# Turrets are children of the hull sprite: fixed local mount, rotation only (no bob/pulse).
var _turret_sprites: Array[Sprite2D] = []
var _turret_shot_cd: float = 0.8
var _mine_cd: float = 1.5
# Local offsets on the hull Sprite2D (texture pixels, centered) — baked gun centers.
const NEXUS_TURRET_OFFSETS: Array[Vector2] = [Vector2(-67, -6), Vector2(67, -6)]
# Local scale (multiplied by hull display scale) — constant; never pulsed.
const NEXUS_TURRET_SCALE := 0.62
const NEXUS_BARREL_LEN := 18.0
const NEXUS_MINE_HP := 30.0
const NEXUS_MINE_SPD := 34.0

# Tyrant gravity kit
var _pulse_cd: float = 1.4
var _tyrant_cycle: int = 0  # 0=pulse, 1=well, 2=void ring
var _harbinger_cycle: int = 0  # 0=clock ring, 1=aimed volley, 2=dash strike
var _apex_cycle: int = 0  # 0=clock ring, 1=twin counter-rotating rings
var _strike_pending: bool = false  # harbinger dash is about to commit
## The one live cast well — never more than one at a time.
var _tyrant_well: Node = null
## After a cast the flagship flees the well zone so a pinned player can't
## keep farming it from inside the pull.
var _tyrant_flee_t: float = 0.0
var _tyrant_flee_dir: float = 1.0
const TYRANT_PULSE_FORCE := 380.0
const TYRANT_WELL_RADIUS := 160.0
## Flee burst: ~200 px/s for 1.3s clears the well's area even from its edge.
const TYRANT_FLEE_SPEED := 200.0
const TYRANT_FLEE_TIME := 1.3
## Well tuned HARD: strength sits at the 1400 clamp with a 0.75 pull cap
## (sector hazards cap at 0.55, via ArenaHazard.PULL_CAP_FRAC). Core
## equilibrium pull ≈ 195 px/s on a base 260 px/s ship and ~233 px/s on a
## 310 px/s one — a fast ship still crawls out of the 4s well while slow
## ships stay pinned for most of its life.
const TYRANT_WELL_STRENGTH := 1400.0
const TYRANT_WELL_LIFE := 4.0
const TYRANT_WELL_CAP := 0.75

# Tempest ion kit: fan / beam / ram rotation + electric bolt zigzag
var _tempest_cycle: int = 0  # 0=ring, 1=electric fan, 2=ram (picked at random)
## Ram state: 0 idle, 1 telegraph, 2 dive+side dash, 3 dash back to origin.
var _ram_phase: int = 0
var _ram_t: float = 0.0
var _ram_vel: Vector2 = Vector2.ZERO
var _ram_aim: Vector2 = Vector2.ZERO
var _ram_origin: Vector2 = Vector2.ZERO
var _ram_speed: float = TEMPEST_RAM_SPEED
var _ram_side: float = 1.0
var _ram_dived: bool = false
## Ram contact: hit cooldown + body radius so the dash body-checks the player.
var _ram_hit_cd: float = 0.0
const RAM_CONTACT_RADIUS := 52.0
const TEMPEST_RAM_SPEED := 385.0
const TEMPEST_FAN_SPREAD := 0.42  # half-angle of the cone fan (radians)

# Viscid slime kit (S8 finale): split chain 1 → 2 → 4. Parents go dormant
# and only the root re-fuses into the death sequence, so LevelRunner's boss
# wait-loop (is_dead) keeps tracking a single node for the whole fight.
var _slime_size: String = "big"  # big | medium | small
var _slime_dormant: bool = false
var _slime_split_started: bool = false
var _slime_pending: int = 0  # live chain members under this node
var _slime_parent: Node = null  # chain parent (null on the root)
var _slime_cycle: int = 0  # big rotation: 0=ring, 1=aimed
var _slime_pace: float = 1.0  # random timing multiplier — nothing ticks in sync
var _slime_orbit_a: float = 0.0  # ellipse wander angle
var _slime_orbit_cx: float = 0.0  # ellipse center x — every child owns its own arc
var _slime_orbit_ax: float = 80.0  # horizontal ellipse radius
var _slime_orbit_ay: float = 24.0  # vertical ellipse radius
var _slime_orbit_spd: float = 0.7  # ellipse angular speed
var _slime_blip_until: float = 0.0  # bolt-dodge slide timer
var _slime_blip_x: float = 0.0  # dodge slide target
var _slime_blip_cd: float = 0.0  # dodge cooldown — a second shot inside it lands
## Children carry fractions of the ROOT budget (child_hp = max × frac/parent).
## Smalls are deliberately squishy (≈90 HP): clear-the-adds flow.
const SLIME_HP_FRAC := {"big": 0.5, "medium": 0.22, "small": 0.09}
const SLIME_DODGE_RANGE := 120.0  # bolt proximity that triggers the dodge slide
const SLIME_DODGE_CD := 1.6  # seconds between dodges — shoot, it slides, shoot again
const SLIME_BLIP_SPD := 650.0  # chunky lateral slide, slower than spark's 950
const SLIME_HOLD_Y := {"big": -60.0, "medium": 0.0, "small": 45.0}
const SLIME_SCALE := {"big": 1.0, "medium": 0.62, "small": 0.42}  # reverted from 2x enlargement (c278f84)
const SLIME_SCORE := {"big": 320, "medium": 180, "small": 100}

# Sentinel (S9): dive-missile carrier — spawns ONE diver roughly every 2s
# (faster each phase: 2.0 / 1.4 / 1.0s) while drifting side to side away from
# the player; aimed bursts + clock rings mix in on a slower cadence on top.
# Also fields TWO escort kamikazes from combat start, respawning a stinger
# shortly after one dies or self-destructs.
var _sentinel_missile_cd: float = 0.0
var _sentinel_attack_cd: float = 2.2
const SENTINEL_MISSILE_HP := 30.0
const SENTINEL_MISSILE_Y := -160.0
const SENTINEL_MISSILE_CD := {1: 2.0, 2: 1.4, 3: 1.0}  # one diver per tick, per phase
const SENTINEL_DRIFT := 85.0   # base lateral drift px/s (grows per phase)
var _sentinel_skm: Array = []  # escort kamikaze refs the boss keeps alive
var _sentinel_skm_cd: float = 0.0
var _sentinel_skm_seeded := false
const SENTINEL_SKM_COUNT := 2
const SENTINEL_SKM_RESPAWN := 1.4   # seconds before a lost stinger is replaced
const SENTINEL_SKM_Y := -260.0      # above the arena — escorts enter like wave units
const SENTINEL_SKM_SPREAD := 130.0  # escort slots sit either side of the lane

# Omega (S10): layered parts fight. Start = cannons + lasers. After 2 kills
# hangars open. After 4 kills the hull uses the last-phase barrage (still
# immune). After all 6 parts die the core is hittable. Tiny lateral rock.
var _omega_parts: Dictionary = {}
var _omega_turrets: Dictionary = {}
var _omega_beams: Dictionary = {}
var _omega_adds: Array = []
var _omega_cannon_cd: float = 0.8
var _omega_cannon_burst_left: int = 0
var _omega_cannon_gap: float = 0.0
var _omega_laser_state: String = "idle"
var _omega_laser_cd: float = 2.2
var _omega_laser_t: float = 0.0
var _omega_laser_tick: float = 0.0
var _omega_mine_cd: float = 2.0
var _omega_core_cd: float = 1.2
var _omega_clock_cd: float = 0.8
var _omega_strafe_x: float = 0.0
const OMEGA_DRIFT := 18.0
const OMEGA_STRAFE_AMP := 36.0
const OMEGA_ENTRY_SPEED := 26.0
const OMEGA_SPAWN_Y := -310.0
const OMEGA_MINE_CAP := 5
const OMEGA_MINE_HP := 30.0
const OMEGA_MINE_SPD := 34.0
const OMEGA_MINE_PAUSE := 3.2
const OMEGA_LASER_HALF_W := 7.0
const OMEGA_LASER_LEN := 560.0
const OMEGA_LASER_DMG := 14.0
const OMEGA_LASER_CHARGE := 1.5
const OMEGA_LASER_FIRE := 1.7
const OMEGA_LASER_TICK := 0.40
const OMEGA_LASER_REST := 5.0
const OMEGA_LASER_PLAYER_PAD := 15.0  # half of the 30px player hull
const OMEGA_HULL_FIRE := 1.35
const OMEGA_CLOCK_INTERVAL := 4.0
const OMEGA_HULL_CLOCK := 8
const OMEGA_TURRET_SCALE := 0.50
const OMEGA_LASER_SCALE := 0.48
const OMEGA_HANGAR_SCALE := 0.50
const OMEGA_BARREL_LEN := 22.0
const OMEGA_CANNON_PAIR := 2
const OMEGA_CANNON_BURST := 5
const OMEGA_CANNON_GAP := 0.16
const OMEGA_CANNON_PAUSE := 2.5
const OMEGA_CANNON_SPD := 95.0
const OMEGA_CANNON_LIFE := 6.5
const OMEGA_PART_HP := {
	"cannon_l": 400.0, "cannon_r": 400.0,
	"laser_l": 300.0, "laser_r": 300.0,
	"hangar_l": 250.0, "hangar_r": 250.0,
}
# Local px on the 512×288 hull (centered, +Y = toward player / nose).
# Edit these two lines to nudge cannons / lasers / hangars:
const OMEGA_OFFSETS := {
	"cannon_l": Vector2(-195, 45), "cannon_r": Vector2(195, 45),
	"hangar_l": Vector2(-150, 10), "hangar_r": Vector2(150, 15),
	"laser_l": Vector2(-110, -20), "laser_r": Vector2(110, -20),
}
const OMEGA_HIT := {
	"cannon_l": Vector2(44, 44), "cannon_r": Vector2(44, 44),
	"laser_l": Vector2(62, 52), "laser_r": Vector2(62, 52),
	"hangar_l": Vector2(56, 48), "hangar_r": Vector2(56, 48),
}
const OMEGA_PHASE_NAME := {
	1: "WEAPONS", 2: "HANGARS", 3: "BARRAGE", 4: "CORE",
}
const BossPartScr = preload("res://scripts/enemies/BossPart.gd")

@onready var visual: Polygon2D = get_node_or_null("Visual")
@onready var aura: Polygon2D = get_node_or_null("Aura")
@onready var hp_label: Label = $HPLabel
@onready var name_label: Label = $NameLabel

signal died
signal phase_changed(phase: int)

const SPAWN_Y := -190.0
const ENTRY_SPEED := 95.0
const CombatFxScr = preload("res://scripts/systems/CombatFx.gd")
const BASIC_ENEMY_SCENE := preload("res://scenes/enemies/BasicEnemy.tscn")

const PROFILES := {
	"overseer": {
		"name": "OVERSEER",
		"color": Color(0.92, 0.16, 0.3),
		"hold": -70.0,
		"fire": {1: 1.45, 2: 1.1, 3: 0.9},
		"shots": {1: 1, 2: 2, 3: 3},
		"shot_dmg": 12.0,
		"shot_spd": 185.0,
		"score": 220,
	},
	"warden": {
		"name": "WARDEN",
		"color": Color(0.55, 0.22, 0.95),
		"hold": -40.0,
		# Interval between pattern picks (sweep itself spans ~1.2s when chosen)
		"fire": {1: 1.65, 2: 1.35, 3: 1.1},
		"shots": {1: 3, 2: 4, 3: 5},  # aimed volley bolt count
		"shot_dmg": 10.0,
		"shot_spd": 160.0,
		"score": 280,
	},
	"harbinger": {
		"name": "HARBINGER",
		"color": Color(0.15, 0.85, 0.65),
		"hold": -30.0,
		"fire": {1: 1.75, 2: 1.4, 3: 1.15},
		"shots": {1: 6, 2: 7, 3: 8},
		"shot_dmg": 11.0,
		"shot_spd": 185.0,
		"score": 340,
	},
	"apex": {
		"name": "APEX",
		"color": Color(1.0, 0.42, 0.18),
		"hold": -20.0,
		"fire": {1: 1.35, 2: 1.1, 3: 0.9},
		"shots": {1: 7, 2: 8, 3: 9},
		"shot_dmg": 12.0,
		"shot_spd": 190.0,
		"score": 400,
	},
	"nexus": {
		"name": "NEXUS",
		"color": Color(0.75, 0.35, 1.1),
		"hold": -28.0,
		# fire = mine-drop interval (phase 3 much faster); turrets use gunner cadence
		"fire": {1: 2.35, 2: 1.9, 3: 1.1},
		"shots": {1: 1, 2: 2, 3: 2},  # mines per drop: 1 -> 2 -> faster 2
		"shot_dmg": 10.0,
		"shot_spd": 175.0,
		"score": 480,
	},
	"tyrant": {
		"name": "TYRANT",
		"color": Color(0.72, 0.45, 1.15),
		"hold": -30.0,
		# fire = main combat cycle (pulse / well / void ring rotation)
		"fire": {1: 1.7, 2: 1.4, 3: 1.15},
		"shots": {1: 10, 2: 12, 3: 14},  # void-ring bolt count
		"shot_dmg": 12.0,
		"shot_spd": 190.0,
		"score": 560,
	},
	"tempest": {
		"name": "TEMPEST",
		"color": Color(0.4, 0.8, 1.45),
		"hold": -45.0,
		# fire = interval between attacks: cadence slows per phase (1.95/2.05/2.2s)
		# while volleys grow — heavy deliberate bursts, not a frantic pulse.
		"fire": {1: 1.95, 2: 2.05, 3: 2.2},
		"shots": {1: 3, 2: 5, 3: 7},  # cone-fan bolt count
		"shot_dmg": 11.0,
		"shot_spd": 155.0,
		"score": 640,
	},
	"viscid": {
		"name": "VISCID",
		"color": Color(0.45, 1.15, 0.4),
		"hold": -60.0,
		# fire = big queen's ring/aimed rotation cadence; mediums/smalls use
		# their own dash timers (SLIME kit). Volleys grow per phase.
		"fire": {1: 1.6, 2: 1.35, 3: 1.1},
		"shots": {1: 3, 2: 4, 3: 5},
		"shot_dmg": 11.0,
		"shot_spd": 160.0,
		"score": 320,
	},
	"sentinel": {
		"name": "SENTINEL",
		"color": Color(0.5, 0.4, 1.5),
		# Hovers HIGH on the field, drifts away from the player.
		"hold": -150.0,
		# Warden-style mix cadence — each tick picks dive missiles, an aimed
		# burst, OR a clock ring. Fast; the mix keeps the field moving.
		"fire": {1: 1.55, 2: 1.3, 3: 1.1},
		"shots": {1: 1, 2: 2, 3: 3},  # missiles per volley (+1 aimed bolts, +5 ring)
		"shot_dmg": 12.0,
		"shot_spd": 185.0,
		"score": 680,
	},
	"omega": {
		"name": "OMEGA",
		"color": Color(1.15, 1.05, 0.7),
		# Wide mothership is the ceiling; tiny rock, no chase.
		"hold": -158.0,
		"fire": {1: 2.5, 2: 2.5, 3: 1.35, 4: 1.35},
		"shots": {1: 2, 2: 2, 3: 8, 4: 8},
		"shot_dmg": 13.0,
		"shot_spd": 180.0,
		"score": 900,
	},
}

func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	z_index = 8
	max_health = health
	collision_layer = 2
	collision_mask = 0
	_intro_left = 1.1
	_can_fight = false
	_fire_cd = 0.35
	_hide_legacy()
	_ensure_sprites()
	_build_hp_bar()
	_build_laser()
	_update_labels()

func _hide_legacy() -> void:
	if visual:
		visual.visible = false
	if aura:
		aura.visible = false
	var v := get_node_or_null("Visual")
	if v:
		v.visible = false

func _ensure_sprites() -> void:
	if _sprite != null:
		return
	_glow_sprite = Sprite2D.new()
	_glow_sprite.name = "BossGlow"
	_glow_sprite.z_index = 0
	_glow_sprite.modulate = Color(1.2, 1.1, 1.3, 0.4)
	add_child(_glow_sprite)

	_sprite = Sprite2D.new()
	_sprite.name = "BossSprite"
	_sprite.z_index = 1
	_sprite.centered = true
	add_child(_sprite)

func _build_laser() -> void:
	if _laser_node != null:
		return
	_laser_node = Node2D.new()
	_laser_node.name = "BarrierLaser"
	_laser_node.visible = false
	_laser_node.z_index = 6
	add_child(_laser_node)

	_laser_glow = Polygon2D.new()
	_laser_glow.color = Color(1.4, 0.35, 0.15, 0.35)
	_laser_node.add_child(_laser_glow)

	_laser_poly = Polygon2D.new()
	_laser_poly.color = Color(1.6, 0.55, 0.2, 0.85)
	_laser_node.add_child(_laser_poly)

func setup(hp: float) -> void:
	health = hp
	max_health = hp
	_phase = 1
	_intro_left = 1.1
	_can_fight = false
	_entered = false
	_fire_cd = 0.35
	_dash_cd = 1.5
	_dash_vel = Vector2.ZERO
	_orbit_angle = 0.0
	_sweep_active = false
	_sweep_left = 0
	_laser_cd = 3.5
	_laser_left = 0.0
	_laser_charge_left = 0.0
	_laser_charging = false
	_laser_retreating = false
	_turret_shot_cd = 0.9
	_mine_cd = 1.6
	_pulse_cd = 1.4
	_tyrant_flee_t = 0.0
	_tyrant_flee_dir = 1.0
	_tyrant_cycle = 0
	_harbinger_cycle = 0
	_apex_cycle = 0
	_strike_pending = false
	_tempest_cycle = 0
	_ram_phase = 0
	_ram_t = 0.0
	_ram_vel = Vector2.ZERO
	_end_laser()
	if _boss_id == "omega":
		_omega_reset_combat()
		global_position.y = OMEGA_SPAWN_Y
		_intro_left = 7.0
	_update_labels()

func set_boss_name(n: String) -> void:
	if n != "":
		_display_name = n.to_upper()
		var key := n.to_lower()
		if PROFILES.has(key):
			configure_boss(key)
	_update_labels()

func configure_boss(id: String) -> void:
	if not PROFILES.has(id):
		push_error("Boss.configure_boss: unknown boss '%s'" % id)
		id = "overseer"
	_boss_id = id
	_kit = BossKitsScr.make(id)
	_kit.setup(self)
	var p: Dictionary = PROFILES[id]
	_display_name = str(p.get("name", id.to_upper()))
	_theme_color = p.get("color", _theme_color)
	_hold_y = float(p.get("hold", -70.0))
	shot_damage = float(p.get("shot_dmg", 11.0))
	shot_speed = float(p.get("shot_spd", 175.0))
	score_value = int(p.get("score", 200))
	_apply_theme()
	_setup_nexus_turrets()
	_setup_omega_parts()
	_fit_boss_hitbox()
	_update_labels()

func _apply_theme() -> void:
	_ensure_sprites()
	var slime_k: float = float(SLIME_SCALE.get(_slime_size, 1.0)) if _boss_id == "viscid" else 1.0
	_ship_scale = ShipSpritesScr.display_scale(_boss_id) * slime_k
	var tex: Texture2D = ShipSpritesScr.get_texture(_boss_id)
	if _sprite:
		_sprite.texture = tex
		_sprite.scale = Vector2(_ship_scale, _ship_scale)
		_sprite.visible = true
		_sprite.modulate = Color.WHITE
	if _glow_sprite:
		_glow_sprite.texture = tex
		_glow_sprite.scale = Vector2(_ship_scale * 1.22, _ship_scale * 1.22)
		_glow_sprite.modulate = Color(_theme_color.r + 0.3, _theme_color.g + 0.2, _theme_color.b + 0.2, 0.35)
	if name_label:
		name_label.add_theme_color_override("font_color", Color(
			minf(_theme_color.r + 0.25, 1.2),
			minf(_theme_color.g + 0.2, 1.0),
			minf(_theme_color.b + 0.15, 1.0)
		))
	# Viscid slimes: per-size hold, contact threat, score and chrome.
	if _boss_id == "viscid":
		_hold_y = SLIME_HOLD_Y.get(_slime_size, -60.0)
		score_value = int(SLIME_SCORE.get(_slime_size, 320))
		if _slime_size == "big":
			_relayout_hp_bar(56.0, -142.0)
		elif _slime_size == "medium":
			_relayout_hp_bar(40.0, -62.0)
		else:
			_relayout_hp_bar(32.0, -42.0)
		# Smalls keep their (smaller) hp bar — only the name tag hides.
		if _slime_size == "small" and name_label:
			name_label.visible = false
	# Wider HP chrome for the large Nexus / Tyrant / Omega hulls
	if _boss_id == "omega":
		_relayout_hp_bar(92.0, -150.0)
		if _glow_sprite:
			_glow_sprite.visible = false
	elif _boss_id == "nexus" or _boss_id == "tyrant":
		_relayout_hp_bar(52.0, -88.0)
	elif _boss_id != "viscid":
		_relayout_hp_bar(40.0, -66.0)


func _relayout_hp_bar(half_w: float, y: float) -> void:
	if _hp_bg:
		_hp_bg.polygon = PackedVector2Array([
			-half_w, y, half_w, y, half_w, y + 8.0, -half_w, y + 8.0
		])
	if _hp_fill:
		_hp_fill.polygon = PackedVector2Array([
			-(half_w - 2.0), y + 2.0, half_w - 2.0, y + 2.0,
			half_w - 2.0, y + 6.0, -(half_w - 2.0), y + 6.0
		])
	if name_label:
		name_label.offset_top = y - 22.0
		name_label.offset_bottom = y - 2.0
	if hp_label:
		hp_label.offset_top = y + 10.0
		hp_label.offset_bottom = y + 30.0


func _setup_nexus_turrets() -> void:
	# Tear down any previous mounts (reconfigure / practice restarts).
	for t in _turret_sprites:
		if is_instance_valid(t):
			t.queue_free()
	_turret_sprites.clear()
	if _boss_id != "nexus":
		return
	_ensure_sprites()
	if _sprite == null:
		return
	# Same orange circular guns painted on nexus.png — overlay rotates on top.
	var ttex: Texture2D = ShipSpritesScr.get_texture("nexus_turret")
	for i in NEXUS_TURRET_OFFSETS.size():
		var spr := Sprite2D.new()
		spr.name = "NexusTurret%d" % i
		spr.texture = ttex
		spr.centered = true
		spr.z_index = 2  # above hull paint
		# Parent to hull so mounts stay glued through bob / scale / move.
		# Fixed local position + scale only — aim changes rotation, nothing else.
		spr.scale = Vector2(NEXUS_TURRET_SCALE, NEXUS_TURRET_SCALE)
		spr.position = NEXUS_TURRET_OFFSETS[i]
		spr.rotation = 0.0  # art points down (+Y)
		_sprite.add_child(spr)
		_turret_sprites.append(spr)


func _fit_boss_hitbox() -> void:
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col == null:
		return
	var size := Vector2(64, 54)
	match _boss_id:
		"nexus":
			size = Vector2(148, 78)  # wide mothership — match hull silhouette
		"tyrant":
			size = Vector2(134, 74)  # largest flagship
		"tempest":
			size = Vector2(88, 62)  # ion-storm cruiser
		"viscid":
			# Hitbox matches the (normal-size) hull silhouette.
			size = Vector2(84, 70) if _slime_size == "big" else (
				Vector2(54, 44) if _slime_size == "medium" else Vector2(36, 30)
			)
		"sentinel":
			size = Vector2(92, 66)  # high-wing dive-missile carrier
		"omega":
			size = Vector2(150, 88)  # core body only — wings are parts
		"apex":
			size = Vector2(70, 58)
		"warden", "harbinger":
			size = Vector2(66, 56)
		_:
			size = Vector2(64, 54)
	var rs := RectangleShape2D.new()
	rs.size = size
	col.set_deferred("shape", rs)
	col.set_deferred("position", Vector2.ZERO)

func _build_hp_bar() -> void:
	if _hp_bg != null:
		return
	_hp_bg = Polygon2D.new()
	_hp_bg.z_index = 12
	_hp_bg.color = Color(0.04, 0.02, 0.05, 0.8)
	_hp_bg.polygon = PackedVector2Array([-40, -66, 40, -66, 40, -58, -40, -58])
	add_child(_hp_bg)
	_hp_fill = Polygon2D.new()
	_hp_fill.z_index = 13
	_hp_fill.color = Color(1.2, 0.35, 0.25, 0.95)
	_hp_fill.polygon = PackedVector2Array([-38, -64, 38, -64, 38, -60, -38, -60])
	add_child(_hp_fill)
	if hp_label:
		hp_label.z_index = 14
	if name_label:
		name_label.z_index = 14

func _profile() -> Dictionary:
	return PROFILES.get(_boss_id, PROFILES["overseer"])

func _fire_interval() -> float:
	var fires: Dictionary = _profile().get("fire", {1: 1.4})
	return float(fires.get(_phase, 1.2))

func _shot_count() -> int:
	var shots: Dictionary = _profile().get("shots", {1: 1})
	return int(shots.get(_phase, 1))

func _physics_process(delta: float) -> void:
	if is_dead or not GameManager.is_running or _slime_dormant:
		return
	_time += delta
	_aura_pulse += delta * (3.0 + float(_phase) * 0.8)

	if not _entered:
		# Intro: ease down to hold Y once, then free movement owns position.
		var entry := OMEGA_ENTRY_SPEED if _boss_id == "omega" else ENTRY_SPEED
		global_position.y = move_toward(global_position.y, _hold_y, entry * delta)
		if global_position.y >= _hold_y - 4.0:
			global_position.y = _hold_y
			_entered = true
			if _boss_id == "omega":
				_omega_set_hull_solid(false)
	else:
		if _kit:
			_kit.move(self, delta)
		else:
			_move_overseer(delta)

	_clamp_arena()
	_animate_visual()
	_update_sweep(delta)
	if _kit:
		_kit.after_move(self, delta)

	if not _can_fight:
		_intro_left -= delta
		if _intro_left <= 0.0 and _entered:
			_can_fight = true
			_fire_cd = 0.5
			_turret_shot_cd = 0.55
			_pulse_cd = 0.9
			_tyrant_cycle = 0
			if _boss_id == "omega":
				_omega_enter_phase(1)
		return

	# Don't start a new volley while Warden is sweeping / laser boss is firing
	if not _sweep_active and not _laser_charging and _laser_left <= 0.0:
		if _kit and _kit.owns_combat_clock():
			_kit.tick(self, delta)
		else:
			_fire_cd -= delta
			if _fire_cd <= 0.0 and _kit:
				_kit.tick(self, delta)

func _clamp_arena() -> void:
	var margin: float = _kit.arena_margin() if _kit else 35.0
	var mx: float = Playfield.RIGHT_BOUND - margin
	var mn: float = Playfield.LEFT_BOUND + margin
	var my_top := Playfield.TOP_BOUND + 20.0
	if _boss_id == "apex":
		my_top = Playfield.TOP_BOUND - 20.0  # retreat can lift the barrier origin above the top edge
	var my_bot: float = _kit.arena_bottom(self) if _kit else 80.0
	global_position.x = clampf(global_position.x, mn, mx)
	# Omega crawls in from above the arena — do not snap it onto the field.
	if _boss_id == "omega" and not _entered:
		return
	if _boss_id == "omega":
		my_top = Playfield.TOP_BOUND - 80.0
	global_position.y = clampf(global_position.y, my_top, my_bot)

func _move_overseer(delta: float) -> void:
	var amp := 100.0 if _phase == 1 else (120.0 if _phase == 2 else 140.0)
	var rate := 1.0 if _phase == 1 else (1.35 if _phase == 2 else 1.7)
	global_position.x += _strafe_dir * amp * rate * delta * 0.34
	if global_position.x > Playfield.RIGHT_BOUND - 40.0:
		_strafe_dir = -1.0
	elif global_position.x < Playfield.LEFT_BOUND + 40.0:
		_strafe_dir = 1.0
	# Gentle vertical bob — no fighting with hold-Y ease
	global_position.y = _hold_y + sin(_time * 1.2) * (10.0 + float(_phase) * 3.0)

func _move_warden(delta: float) -> void:
	# Smooth ellipse orbit around hold center — phase only changes angular speed.
	var ang_speed := 0.75 + float(_phase - 1) * 0.3
	_orbit_angle += delta * ang_speed
	var amp_x := 110.0
	var amp_y := 42.0 + float(_phase) * 6.0
	global_position.x = sin(_orbit_angle) * amp_x
	global_position.y = _hold_y + cos(_orbit_angle) * amp_y

func _move_harbinger(delta: float) -> void:
	_dash_cd -= delta
	if _dash_vel.length_squared() > 25.0:
		global_position += _dash_vel * delta
		_dash_vel = _dash_vel.move_toward(Vector2.ZERO, 300.0 * delta)
	elif _dash_cd <= 0.0:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		var target := Vector2(
			randf_range(Playfield.LEFT_BOUND + 50.0, Playfield.RIGHT_BOUND - 50.0),
			_hold_y + randf_range(-30.0, 40.0)
		)
		if player and is_instance_valid(player):
			# Dash toward a point near the player (not on top of them)
			var offset := Vector2(randf_range(-80, 80), randf_range(-100, -20))
			target = player.global_position + offset
			target.y = clampf(target.y, Playfield.TOP_BOUND + 30.0, 60.0)
		var dir := (target - global_position)
		if dir.length_squared() < 4.0:
			dir = Vector2(1.0 if randf() > 0.5 else -1.0, 0.0)
		_dash_vel = dir.normalized() * (200.0 + float(_phase) * 45.0)
		_dash_cd = 1.35 - float(_phase) * 0.12
		if _strike_pending:
			# Dash strike: aimed fan fires the moment the dash commits.
			_strike_pending = false
			_fire_strike_fan()

func _move_apex(delta: float) -> void:
	# Charge or live beam: chase the player laterally at a FIXED speed — the
	# beam rides the hull and never eases near the player; the hull backs up
	# if the player slips behind (above) it.
	if _laser_charging or _laser_left > 0.0:
		_laser_chase_player(delta)
		return
	_orbit_angle += delta * (0.55 + float(_phase) * 0.15)
	var base := Vector2(sin(_orbit_angle) * 90.0, _hold_y + cos(_orbit_angle * 0.7) * 35.0)
	_dash_cd -= delta
	if _dash_vel.length_squared() > 20.0:
		global_position += _dash_vel * delta
		_dash_vel = _dash_vel.move_toward(Vector2.ZERO, 260.0 * delta)
	else:
		global_position = global_position.lerp(base, clampf(delta * 2.2, 0.0, 1.0))
		if _dash_cd <= 0.0:
			var player := get_tree().get_first_node_in_group("player") as Node2D
			var tx := 0.0
			if player and is_instance_valid(player):
				tx = player.global_position.x
			var dir_x := signf(tx - global_position.x)
			if absf(dir_x) < 0.1:
				dir_x = 1.0 if randf() > 0.5 else -1.0
			_dash_vel = Vector2(dir_x * (180.0 + float(_phase) * 40.0), randf_range(-18.0, 18.0))
			_dash_cd = 1.8 - float(_phase) * 0.15

## Fixed-speed chase while the barrier beam is live. The beam rides the hull
## (always centered on it) and is wide enough to cover the walls even where
## the hull clamps short of them. The chase never slows as it nears the
## player — a reversing player outruns it and the beam keeps gliding to the
## stale lane, which is the dodge window. If the player slips behind (above)
## the hull, the hull backs up so the beam sweeps up onto the hiding spot.
func _laser_chase_player(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var tx := global_position.x
	if player and is_instance_valid(player):
		tx = player.global_position.x
		# Sticky retreat: back up while the player hides behind (above) the
		# hull, but only descend back to the hold band once the player is
		# clearly in front again — no bouncing at the boundary.
		if player.global_position.y < global_position.y - 40.0:
			_laser_retreating = true
		elif player.global_position.y > global_position.y + 60.0:
			_laser_retreating = false
		if _laser_retreating:
			# Lift the beam origin above the arena's top edge: the player clamps
			# at TOP_BOUND, so a hull above it puts the whole playfield in the beam.
			global_position.y = move_toward(global_position.y, Playfield.TOP_BOUND - 20.0, APEX_LASER_RETREAT * delta)
		else:
			global_position.y = move_toward(global_position.y, _hold_y + sin(_time * 1.2) * 6.0, APEX_LASER_RETREAT * delta)
	var spd := APEX_LASER_CHASE + float(_phase) * 12.0
	global_position.x = move_toward(global_position.x, tx, spd * delta)


func _move_nexus(delta: float) -> void:
	# Heavy mine-layer: wide slow strafe + gentle bob (no dashes).
	var amp := 70.0 + float(_phase) * 8.0
	var rate := 0.55 + float(_phase) * 0.08
	global_position.x += _strafe_dir * amp * rate * delta * 0.32
	var edge := 75.0
	if global_position.x > Playfield.RIGHT_BOUND - edge:
		_strafe_dir = -1.0
	elif global_position.x < Playfield.LEFT_BOUND + edge:
		_strafe_dir = 1.0
	global_position.y = _hold_y + sin(_time * 0.85) * (8.0 + float(_phase) * 2.0)


func _move_tyrant(delta: float) -> void:
	# Gravity flagship: steady heavy strafe, slightly faster than Nexus.
	# Right after a well cast it flees the well zone on a fast burst.
	if _tyrant_flee_t > 0.0:
		_tyrant_flee_t -= delta
		global_position.x += _tyrant_flee_dir * TYRANT_FLEE_SPEED * delta
		global_position.y = _hold_y + sin(_time * 0.9) * (8.0 + float(_phase) * 2.0)
		return
	var amp := 85.0 + float(_phase) * 8.0
	var rate := 0.6 + float(_phase) * 0.08
	global_position.x += _strafe_dir * amp * rate * delta * 0.32
	var edge := 70.0
	if global_position.x > Playfield.RIGHT_BOUND - edge:
		_strafe_dir = -1.0
	elif global_position.x < Playfield.LEFT_BOUND + edge:
		_strafe_dir = 1.0
	global_position.y = _hold_y + sin(_time * 0.9) * (8.0 + float(_phase) * 2.0)


func _update_tyrant_combat(delta: float) -> void:
	# Random signature gravity tool — never the same one twice in a row.
	_turret_shot_cd -= delta
	_pulse_cd -= delta
	if _turret_shot_cd <= 0.0:
		var prev := _tyrant_cycle
		while _tyrant_cycle == prev:
			_tyrant_cycle = randi() % 3
		match _tyrant_cycle:
			0:
				_fire_tyrant_pulse()
				if _phase >= 3:
					_fire_aimed_volley(2)
			1:
				_spawn_tyrant_well()
				if _phase >= 2:
					_fire_aimed_volley(2 + _phase)
			_:
				_fire_tyrant_void_ring()
				if _phase >= 2:
					_fire_aimed_volley(2)
		_turret_shot_cd = _fire_interval()


func _fire_tyrant_pulse() -> void:
	# Arena-wide suck toward the hull core — fight the pull, then resume flying.
	var force := TYRANT_PULSE_FORCE * (1.0 + 0.12 * float(_phase - 1))
	for body in get_tree().get_nodes_in_group("player"):
		if not is_instance_valid(body) or not body is Node2D:
			continue
		if not body.has_method("apply_external_force"):
			continue
		var p := body as Node2D
		var to_core := global_position - p.global_position
		if to_core.length_squared() < 4.0:
			continue
		# Stronger when closer; still readable at range.
		var dist_factor := clampf(1.0 - to_core.length() / 520.0, 0.35, 1.0)
		body.apply_external_force(to_core.normalized() * force * dist_factor)
	Sfx.play("phase", 0.55 + float(_phase) * 0.06)
	var main := get_tree().current_scene
	if main and main.has_method("add_screen_shake"):
		main.add_screen_shake(4.0 + float(_phase), 0.14)
	if _sprite:
		_sprite.modulate = Color(1.6, 1.2, 2.0)
		var tw := create_tween()
		tw.tween_property(_sprite, "modulate", Color.WHITE, 0.22)


func _spawn_tyrant_well() -> void:
	# Cast black hole: exactly one at a time, dropped right on the player.
	# Pull is constant across phases — a 310 px/s ship barely escapes, slow
	# ships get pinned until the 3s life runs out.
	if _tyrant_well and is_instance_valid(_tyrant_well):
		_tyrant_well.queue_free()
	var world := get_parent()
	if world == null:
		return
	var rock: Node = (load("res://scripts/systems/ArenaHazard.gd") as GDScript).new()
	if rock == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var px := 0.0
	var py := Playfield.PLAYER_Y
	if player and is_instance_valid(player):
		px = player.global_position.x
		py = player.global_position.y
	px = clampf(px, Playfield.LEFT_BOUND, Playfield.RIGHT_BOUND)
	py = clampf(py, Playfield.TOP_BOUND, Playfield.BOTTOM_BOUND)
	var params := {
		"radius": TYRANT_WELL_RADIUS,
		"strength": TYRANT_WELL_STRENGTH,
		"duration": TYRANT_WELL_LIFE,
		"cap": TYRANT_WELL_CAP,
	}
	if rock is Node2D:
		(rock as Node2D).position = Vector2(px, py)
	world.add_child(rock)
	_tyrant_well = rock
	if rock.has_method("setup"):
		rock.setup("blackhole", params)
	if rock is Node2D:
		(rock as Node2D).global_position = Vector2(px, py)
	# Flag the escape: burst away from the well zone (toward the far side).
	_tyrant_flee_t = TYRANT_FLEE_TIME
	_tyrant_flee_dir = 1.0 if px <= global_position.x else -1.0
	Sfx.play("phase", 0.62 + float(_phase) * 0.05)


func _fire_tyrant_void_ring() -> void:
	# Slow dense void ring — tinted by theme; readable escape windows between bolts.
	var spin := _time * 0.35 + float(_phase) * 0.12
	_fire_clock(_shot_count(), spin, shot_speed * 0.88, shot_damage)
	Sfx.play("shoot", 0.6 + float(_phase) * 0.05)


# --- Tempest: electric ring / cone fan / dash rotation ------------------------

func _move_tempest(delta: float) -> void:
	if _ram_phase == 0:
		var amp := 80.0 + float(_phase) * 8.0
		var rate := 0.58 + float(_phase) * 0.08
		global_position.x += _strafe_dir * amp * rate * delta * 0.32
		var edge := 70.0
		if global_position.x > Playfield.RIGHT_BOUND - edge:
			_strafe_dir = -1.0
		elif global_position.x < Playfield.LEFT_BOUND + edge:
			_strafe_dir = 1.0
		# Blend toward the bob target instead of assigning it: after a beam dive
		# the boss is down at the player's lane and must ARC back up, never snap.
		var bob_target := _hold_y + sin(_time * 0.9) * (8.0 + float(_phase) * 2.0)
		global_position.y = move_toward(global_position.y, bob_target, 70.0 * delta)
		return
	match _ram_phase:
		1:  # telegraph — aim at the player, pick a side, hold still
			_ram_t -= delta
			if _ram_t <= 0.0:
				_ram_phase = 2
				_ram_t = 2.5
				_ram_hit_cd = 0.0
				_ram_origin = global_position
				_ram_speed = TEMPEST_RAM_SPEED + float(_phase) * 32.0
				_ram_dived = false
				_ram_side = 1.0 if randf() < 0.5 else -1.0
				var player := get_tree().get_first_node_in_group("player") as Node2D
				var aim := Vector2(global_position.x, _hold_y)
				if player and is_instance_valid(player):
					aim = player.global_position
				# Always dive DOWN through the player's row, never up.
				aim.y = clampf(aim.y, global_position.y + 30.0, Playfield.BOTTOM_BOUND - 40.0)
				_ram_aim = aim
				_ram_vel = (_ram_aim - global_position).normalized() * _ram_speed
				Sfx.play("phase", 0.7)
				# No screen shake during the ram — the dash itself must read as
				# a clean position move, never a "jump".
			return
		2:  # dive through the player, then dash out the chosen side border
			global_position += _ram_vel * delta
			_ram_t -= delta
			_ram_hit_cd -= delta
			if not _ram_dived and global_position.y >= _ram_aim.y - 26.0:
				# Level out: the rest of the dash runs straight to the border.
				_ram_dived = true
				_ram_vel = Vector2(_ram_side * _ram_speed, 0.0)
			# Body-check like debris: damage + knock the player clear of the dive.
			var ram_player := get_tree().get_first_node_in_group("player") as Node2D
			if ram_player and is_instance_valid(ram_player) and _ram_hit_cd <= 0.0:
				if CombatFxScr.try_ram_player(self, RAM_CONTACT_RADIUS, damage_to_player, 260.0):
					_ram_hit_cd = 0.8
					Sfx.play("hurt", 0.9)
			# Dash ends at the border, never on the player: the swoop only
			# finishes when the hull reaches the chosen edge.
			var border_x := Playfield.RIGHT_BOUND - 50.0 if _ram_side > 0.0 else Playfield.LEFT_BOUND + 50.0
			var hit_border := (_ram_side > 0.0 and global_position.x >= border_x) \
					or (_ram_side < 0.0 and global_position.x <= border_x)
			if _ram_t <= 0.0 or (_ram_dived and hit_border):
				_ram_phase = 3
			return
		_:  # 3: dash back along the same line at the same speed
			var to_origin := _ram_origin - global_position
			var step := _ram_speed * delta
			if to_origin.length() <= step:
				# Land exactly on the origin in this frame — no snap jump.
				global_position = _ram_origin
				_ram_phase = 0
			else:
				global_position += to_origin.normalized() * step
			return


func _update_tempest_combat(delta: float) -> void:
	if _ram_phase != 0:
		return
	_fire_cd -= delta
	if _fire_cd > 0.0:
		return
	# Random pick from the OTHER two attacks — never the same twice in a row.
	var prev := _tempest_cycle
	while _tempest_cycle == prev:
		_tempest_cycle = randi() % 3
	match _tempest_cycle:
		0:
			_fire_tempest_ring()
			_fire_cd = _fire_interval() * 0.8
		1:
			_fire_tempest_fan()
			_fire_cd = _fire_interval() * 0.75
		2:
			_start_tempest_ram()
			_fire_cd = _fire_interval() * 0.85


func _fire_tempest_ring() -> void:
	# Spinning electric clock ring; bolt count grows modestly per phase
	# (8/12/16) — the slower cadence carries the difficulty, not bigger rings.
	var n := 8 + 4 * (_phase - 1)
	var spin := _time * 0.45 + float(_phase) * 0.12
	for i in n:
		var a := TAU * float(i) / float(n) + spin
		var dir := Vector2(cos(a), sin(a))
		_spawn_electric_bolt(global_position + dir * 26.0, dir, shot_speed * 0.92, shot_damage)
	Sfx.play("shoot", 0.6 + float(_phase) * 0.06)


func _fire_tempest_fan() -> void:
	# 3–5 electric bolts in a fan; each zig-zags with amplitude growing over
	# distance so the spread expands like a cone (safe near, wide far).
	var n := _shot_count()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var aim := Vector2(global_position.x, Playfield.PLAYER_Y)
	if player and is_instance_valid(player):
		aim = player.global_position
	var base_dir := (aim - global_position).normalized()
	var perp := Vector2(-base_dir.y, base_dir.x)
	var origin := global_position + base_dir * 30.0
	var spd := shot_speed * (1.0 + 0.03 * float(_phase - 1))
	for i in n:
		var t := 0.0 if n <= 1 else (float(i) / float(n - 1) - 0.5)
		var dir := base_dir.rotated(t * TEMPEST_FAN_SPREAD)
		var bolt_origin := origin + perp * t * 26.0
		_spawn_electric_bolt(bolt_origin, dir, spd, shot_damage)
	Sfx.play("shoot", 0.6 + float(_phase) * 0.06)


func _spawn_electric_bolt(origin: Vector2, dir: Vector2, spd: float, dmg: float) -> void:
	var proj := CombatFxScr.spawn_enemy_bolt(get_parent(), origin, dir, spd, dmg, "electric", 3.4)
	if proj != null and proj.has_method("set_zigzag"):
		# Zigzag grows modestly with phase — bolts stay readable, never frantic.
		proj.call("set_zigzag", 8.5 + float(_phase) * 0.6, 15.0 + float(_phase) * 2.0)


# --- Viscid slime kit (S8 finale): split chain 1 → 2 → 4 ------------------
# Big queen: ring / aimed rotation (never the same twice). Medium: dash at the
# player then an aimed volley on landing. Small: aimed volleys + quick hops.

func _update_viscid_combat(delta: float) -> void:
	if _slime_size == "big":
		_fire_cd -= delta
		if _fire_cd <= 0.0:
			var prev := _slime_cycle
			while _slime_cycle == prev:
				_slime_cycle = randi() % 2
			match _slime_cycle:
				0:
					_fire_slime_ring()
				1:
					_fire_aimed_volley(4)
			_fire_cd = _fire_interval()
		return
	_turret_shot_cd -= delta
	if _turret_shot_cd <= 0.0:
		# Children are wander-and-volley shooters: mediums fire 3-shot bursts,
		# smalls 2-shot, each on its own cadence — 0.62 keeps the swarm dodgeable
		# now that the volleys lead the target and fan wider (was 0.44).
		_fire_aimed_volley(3 if _slime_size == "medium" else 2)
		_turret_shot_cd = _fire_interval() * 0.62 * _slime_pace


func _fire_slime_ring() -> void:
	# Expanding clock ring — no aim, forces a spatial dodge.
	_fire_clock(12 + _phase * 2, randf() * TAU, shot_speed * 0.82, shot_damage)
	Sfx.play("shoot", 0.5 + float(_phase) * 0.05)


## Player bolts fly straight up; if one is close and heading at us, slide out
## of its lane (spark-style, slower so chunky slimes read as chunky).
func _slime_scan_incoming_bolt() -> void:
	if _slime_blip_cd > 0.0 or _slime_blip_until > 0.0:
		return
	var bolt := CombatFxScr.incoming_bolt_at(self, SLIME_DODGE_RANGE)
	if bolt:
		_slime_dodge_bolt(bolt)


func _slime_dodge_bolt(bolt: Node2D) -> void:
	_slime_blip_cd = SLIME_DODGE_CD
	_slime_blip_x = CombatFxScr.dodge_x_from_bolt(self, bolt, 90.0, 140.0, 14.0, 110.0)
	_slime_blip_until = 0.18


func _move_viscid(delta: float) -> void:
	if _slime_size == "big":
		# Slow wide strafe + bob — ring/aimed pressure is the threat.
		var amp := 90.0 + float(_phase) * 10.0
		var rate := 0.55 + float(_phase) * 0.06
		global_position.x += _strafe_dir * amp * rate * delta * 0.32
		var edge := 70.0
		if global_position.x > Playfield.RIGHT_BOUND - edge:
			_strafe_dir = -1.0
		elif global_position.x < Playfield.LEFT_BOUND + edge:
			_strafe_dir = 1.0
		global_position.y = _hold_y + sin(_time * 0.9) * (10.0 + float(_phase) * 3.0)
		return

	# Children (medium + small) share one model: each slime wanders its own
	# ellipse arc around the arena (overseer/warden vibe — organic drift, never
	# chases the player, never retreats anywhere). The only burst is a sideways
	# slide that ducks an incoming bolt. Their threat is the aimed volleys.
	_slime_blip_until -= delta
	_slime_blip_cd -= delta
	_slime_orbit_a += delta * _slime_orbit_spd
	var orbit_x := _slime_orbit_cx + sin(_slime_orbit_a) * _slime_orbit_ax
	global_position.y = _hold_y + cos(_slime_orbit_a) * _slime_orbit_ay
	if _slime_blip_until > 0.0:
		global_position.x = move_toward(global_position.x, _slime_blip_x, SLIME_BLIP_SPD * delta)
	else:
		global_position.x = move_toward(global_position.x, orbit_x, 160.0 * delta)
	_slime_scan_incoming_bolt()


# --- Viscid split chain ----------------------------------------------------

## Big/medium slime hit 0 HP: dissolve into two of the next size and go
## dormant. The root re-fuses into the death sequence when the chain empties.
func _begin_slime_split() -> void:
	_slime_split_started = true
	_can_fight = false
	_end_laser()
	_sweep_active = false
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col:
		col.disabled = true
	collision_layer = 0
	for t in _turret_sprites:
		if is_instance_valid(t):
			t.visible = false
	# Goo burst — the hull visibly dissolves into its children.
	for i in 3:
		_spawn_bang_burst(global_position + Vector2(randf_range(-30.0, 30.0), randf_range(-16.0, 16.0)), 0.5)
	Sfx.play("phase", 1.0)
	# Deferred: we're inside a physics callback (take_damage <- body_entered),
	# and the child's _ready flips collision monitoring — spawning inline there
	# throws "Can't change this state while flushing queries".
	_spawn_slime_pair.call_deferred("medium" if _slime_size == "big" else "small")
	_slime_dormant = true
	visible = false


## Spawn the next generation: two slimes carrying HP derived from this node's
## budget fraction (root budget stays the chain's source of truth). Each
## child moves independently — its own ellipse arc, fire cadence and dodge
## rhythm, so no pair ever moves or shoots in lockstep.
func _spawn_slime_pair(child_size: String) -> void:
	var world := get_parent()
	if world == null:
		return
	var scene := load("res://scenes/enemies/Boss.tscn") as PackedScene
	if scene == null:
		return
	_slime_pending = 2
	var parent_frac := float(SLIME_HP_FRAC.get(_slime_size, 0.5))
	var child_frac := float(SLIME_HP_FRAC.get(child_size, 0.3))
	var child_hp := max_health * (child_frac / parent_frac)
	for i in 2:
		var child: Node = scene.instantiate()
		# Medium bodies are ~54px wide — spawn them clearly apart so the
		# pair never reads as one fused blob. Smalls get a tighter fan.
		var side := -1.0 if i == 0 else 1.0
		var sep := 85.0 if child_size == "medium" else 55.0
		var spawn_pos := global_position + Vector2(side * sep, 12.0)
		# Pre-place — the origin ghost-hit trap applies to slimes too.
		if child is Node2D:
			(child as Node2D).position = spawn_pos
		world.add_child(child)
		if child is Node2D:
			(child as Node2D).global_position = spawn_pos
		child.set("_slime_size", child_size)
		child.set("_slime_parent", self)
		if child.has_method("configure_boss"):
			child.configure_boss("viscid")
		if child.has_method("setup"):
			child.setup(child_hp)
		# Each child is its own enemy: random pace (fire cadence), random
		# ellipse arc (center, radii, angular speed, start angle) — nothing
		# ticks in sync and no pair ever drifts in parallel.
		child.set("_turret_shot_cd", randf_range(0.3, 1.2))
		child.set("_slime_pace", randf_range(0.72, 1.35))
		child.set("_slime_orbit_a", randf() * TAU)
		child.set("_slime_orbit_cx", randf_range(-150.0, 150.0))
		child.set("_slime_orbit_ax", randf_range(60.0, 135.0) if child_size == "medium" else randf_range(45.0, 100.0))
		child.set("_slime_orbit_ay", randf_range(14.0, 42.0))
		child.set("_slime_orbit_spd", randf_range(0.5, 0.95) * (0.85 if child_size == "small" else 1.0))
		child.set("_slime_blip_cd", randf_range(0.4, 1.2))


## Any other live slime left in the chain (live medium or small — a live
## medium simply hasn't split yet)? If not, this one is the last member and
## takes over the boss death sequence.
func _chain_has_live_slime() -> bool:
	for n in get_tree().get_nodes_in_group("boss"):
		if is_instance_valid(n) and n != self and not n.get("_slime_dormant") \
				and not n.get("is_dead"):
			return true
	return false


## A chain member reported in (small popped, or a dormant medium whose own
## children emptied). The root wraps up once every branch reports.
func _on_slime_gone_from(child: Node) -> void:
	_chain_slime_done()


func _chain_slime_done() -> void:
	if _slime_pending > 0:
		_slime_pending -= 1
	if _slime_pending > 0 or not _slime_dormant:
		return
	if _slime_parent != null:
		_slime_parent._on_slime_gone_from(self)
		queue_free()
	else:
		_final_slime_death()


## Root wrap-up: the last slime already ran the full death sequence in place,
## so the dormant root only hands over its kill credit and vanishes.
func _final_slime_death() -> void:
	if not is_dead:
		GameManager.register_kill(score_value)
	is_dead = true
	death_fx_done = true
	queue_free()


## Small slime pop: quick goo burst + fade — no victory lock, no field chain.
func _slime_pop_death() -> void:
	_spawn_bang_burst(global_position, 0.45)
	_spawn_bang_burst(global_position + Vector2(randf_range(-14.0, 14.0), randf_range(-10.0, 10.0)), 0.3)
	Sfx.play("kill", 1.15)
	await get_tree().create_timer(0.4).timeout
	if not is_instance_valid(self):
		return
	death_fx_done = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_property(self, "scale", scale * Vector2(1.4, 0.3), 0.3)
	tw.tween_callback(queue_free)


func _start_tempest_ram() -> void:
	_ram_phase = 1
	_ram_t = 0.55
	if _sprite:
		_sprite.modulate = Color(1.7, 1.7, 2.2)
		var tw := create_tween()
		tw.tween_property(_sprite, "modulate", Color.WHITE, 0.3)


# --- Sentinel S9: high drift + warden-style attack mix -----------------------

func _move_sentinel(delta: float) -> void:
	# Hovers HIGH and drifts AWAY from the player (never chases down the lane).
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var dir := 1.0
	if player and is_instance_valid(player):
		dir = 1.0 if player.global_position.x >= global_position.x else -1.0
	# Lateral drift is a bit quicker than the S1–S8 bosses and ramps per phase;
	# bob stays tiny (it reads "watchful"). Phases are 1-based, so (phase - 1).
	var spd := (SENTINEL_DRIFT + float(_phase - 1) * 14.0) * delta
	global_position.x += dir * spd
	global_position.y = _hold_y + sin(_time * 0.8) * (10.0 + float(_phase) * 2.0)


func _update_sentinel_combat(delta: float) -> void:
	# Constant single-diver drumbeat — the boss's signature: one missile
	# every 2s in phase 1, faster in phase 2 (1.4s) and even faster in
	# phase 3 (1.0s). On a separate, slower timer the warden-style mix
	# (aimed bursts + clock rings) layers on top.
	if not _sentinel_skm_seeded:
		# Escort pair sits at the fight start: one stinger each side.
		_sentinel_skm_seeded = true
		_spawn_sentinel_stinger(-SENTINEL_SKM_SPREAD)
		_spawn_sentinel_stinger(SENTINEL_SKM_SPREAD)
		_sentinel_skm_cd = SENTINEL_SKM_RESPAWN
	_sentinel_skm_cd -= delta
	_skm_prune()
	if _sentinel_skm_cd <= 0.0 and _sentinel_skm.size() < SENTINEL_SKM_COUNT:
		_spawn_sentinel_stinger(_stinger_spread_x())
		_sentinel_skm_cd = SENTINEL_SKM_RESPAWN
	_sentinel_missile_cd -= delta
	if _sentinel_missile_cd <= 0.0:
		_spawn_sentinel_missile(_sentinel_missile_x())
		Sfx.play("phase", 0.55 + float(_phase) * 0.05)
		_sentinel_missile_cd = float(SENTINEL_MISSILE_CD.get(_phase, 2.0))
	_sentinel_attack_cd -= delta
	if _sentinel_attack_cd > 0.0:
		return
	var r := randf()
	if r < 0.55:
		# Aimed bursts at the player — tighter than the diver rhythm.
		_fire_aimed_volley(1 + _shot_count())
	else:
		# Instant clock ring — count and speed scale with phase.
		_fire_clock(6 + _phase * 2, randf() * TAU, shot_speed * 0.88, shot_damage)
		Sfx.play("shoot", 0.55 + float(_phase) * 0.05)
	_sentinel_attack_cd = _fire_interval() * 1.7

func _sentinel_missile_x() -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var cx := 0.0
	if player and is_instance_valid(player):
		cx = player.global_position.x
	# Small jitter so the drumbeat never stacks on the exact same lane twice.
	return clampf(cx + randf_range(-30.0, 30.0),
		Playfield.LEFT_BOUND + 34.0, Playfield.RIGHT_BOUND - 34.0)


func _spawn_sentinel_missile(at_x: float) -> void:
	var world := get_parent()
	if world == null:
		return
	var child: Node = BASIC_ENEMY_SCENE.instantiate()
	if child == null:
		return
	var spawn_pos := Vector2(at_x, SENTINEL_MISSILE_Y)
	if child is Node2D:
		(child as Node2D).position = spawn_pos
	world.add_child(child)
	if child is Node2D:
		(child as Node2D).global_position = spawn_pos
	if child.has_method("setup_kind"):
		# Speed arg drives the cruise-down-to-hold pace; the diver is
		# unkillable, so hp is ignored (setup_kind forces 0).
		child.setup_kind("diver", SENTINEL_MISSILE_HP, 40.0)
	if "_diver_hold_y" in child:
		child.set("_diver_hold_y", SENTINEL_MISSILE_Y + 20.0)
	# Do not register with LevelRunner wave counter — boss owns win condition,
	# and BOSS dive missiles are hazards, not wave units (mirrors nexus mines).


func _spawn_sentinel_stinger(offset_x: float) -> void:
	var world := get_parent()
	if world == null or is_dead:
		return
	var child: Node = BASIC_ENEMY_SCENE.instantiate()
	if child == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var cx := 0.0
	if player and is_instance_valid(player):
		cx = player.global_position.x
	var spawn_pos := Vector2(clampf(cx + offset_x,
		Playfield.LEFT_BOUND + 40.0, Playfield.RIGHT_BOUND - 40.0), SENTINEL_SKM_Y)
	if child is Node2D:
		(child as Node2D).position = spawn_pos
	world.add_child(child)
	if child is Node2D:
		(child as Node2D).global_position = spawn_pos
	if child.has_method("setup_kind"):
		child.setup_kind("kamikaze", 25.0, 40.0)
	# Tracked by the boss so it can replenish losses. Not registered with the
	# wave counter — boss-owned adds, like the diver missiles.
	_sentinel_skm.append(child)


func _skm_prune() -> void:
	# Drop any escort that died, self-destructed, or leaked off the arena.
	var alive: Array = []
	for s in _sentinel_skm:
		if is_instance_valid(s) and not bool(s.get("is_dead")):
			alive.append(s)
	_sentinel_skm = alive


func _stinger_spread_x() -> float:
	var side := -1.0 if randi() % 2 == 0 else 1.0
	return side * randf_range(95.0, 165.0)


# --- Omega S10: layered parts (cannons + unlock lasers + unlock hangars) -----

func _move_omega(delta: float) -> void:
	# Tiny rock — the hull is too wide to chase with.
	_omega_strafe_x += _strafe_dir * OMEGA_DRIFT * delta
	if _omega_strafe_x > OMEGA_STRAFE_AMP:
		_omega_strafe_x = OMEGA_STRAFE_AMP
		_strafe_dir = -1.0
	elif _omega_strafe_x < -OMEGA_STRAFE_AMP:
		_omega_strafe_x = -OMEGA_STRAFE_AMP
		_strafe_dir = 1.0
	global_position.x = _omega_strafe_x
	global_position.y = _hold_y + sin(_time * 0.45) * 4.0


func _setup_omega_parts() -> void:
	_teardown_omega_parts()
	if _boss_id != "omega":
		return
	_ensure_sprites()
	if _sprite == null:
		return
	var ttex: Texture2D = ShipSpritesScr.get_texture("burst_turret_gun")
	for id in OMEGA_OFFSETS:
		var part: Area2D = BossPartScr.new()
		part.position = OMEGA_OFFSETS[id]
		_sprite.add_child(part)
		part.setup(id, float(OMEGA_PART_HP.get(id, 200.0)), OMEGA_HIT[id])
		part.destroyed.connect(_on_omega_part_destroyed)
		_omega_parts[id] = part
		if id.begins_with("cannon"):
			var spr := Sprite2D.new()
			spr.name = "Gun_%s" % id
			spr.texture = ttex
			spr.centered = true
			spr.z_index = 2
			spr.scale = Vector2(OMEGA_TURRET_SCALE, OMEGA_TURRET_SCALE)
			spr.rotation = 0.0
			part.add_child(spr)
			spr.position = Vector2.ZERO
			_omega_turrets[id] = spr
		elif id.begins_with("laser"):
			part.attach_overlay(ShipSpritesScr.get_texture("omega_laser"), OMEGA_LASER_SCALE)
		elif id.begins_with("hangar"):
			part.attach_overlay(ShipSpritesScr.get_texture("omega_hangar"), OMEGA_HANGAR_SCALE)
	_omega_build_beams()
	_omega_set_hull_solid(false)


func _teardown_omega_parts() -> void:
	for id in _omega_parts:
		var p = _omega_parts[id]
		if is_instance_valid(p):
			p.queue_free()
	_omega_parts.clear()
	_omega_turrets.clear()
	_omega_end_lasers()
	for id in _omega_beams:
		var b = _omega_beams[id]
		if b is Dictionary:
			var n = b.get("node")
			if is_instance_valid(n):
				n.queue_free()
	_omega_beams.clear()


func _omega_reset_combat() -> void:
	_phase = 1
	_omega_strafe_x = 0.0
	_omega_cannon_cd = 0.8
	_omega_cannon_burst_left = 0
	_omega_cannon_gap = 0.0
	_omega_laser_state = "idle"
	_omega_laser_cd = 2.0
	_omega_laser_t = 0.0
	_omega_laser_tick = 0.0
	_omega_mine_cd = 1.6
	_omega_core_cd = 1.2
	_omega_clock_cd = 0.8  # first clock lands with the first cannon burst
	_omega_end_lasers()
	_omega_set_hangars_open(false)
	for id in _omega_parts:
		var p = _omega_parts[id]
		if is_instance_valid(p) and p.has_method("reset_hp"):
			p.reset_hp()
			p.set_armed(false)
	for id in _omega_turrets:
		var s = _omega_turrets[id]
		if is_instance_valid(s):
			s.visible = true
			s.modulate = Color.WHITE
	_omega_set_hull_solid(false)
	_update_labels()


func _omega_set_hull_solid(on: bool) -> void:
	# Layer 0 until the core or bolts die on the hull and never reach parts.
	collision_layer = 2 if on else 0
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col:
		col.set_deferred("disabled", not on)


func _omega_enter_phase(next_phase: int) -> void:
	if next_phase < _phase:
		return
	var first := next_phase != _phase
	_phase = next_phase
	if first:
		phase_changed.emit(_phase)
		Sfx.play("phase", 0.85 + float(_phase) * 0.08)
		if _phase == 2:
			_omega_set_hangars_open(true)
			_omega_mine_cd = 1.4
		elif _phase == 3:
			_omega_core_cd = 0.8
		elif _phase >= 4:
			_omega_core_cd = minf(_omega_core_cd, 0.8)
		var main := get_tree().current_scene
		if main and main.has_method("add_screen_shake"):
			main.add_screen_shake(7.0, 0.22)
	_omega_refresh_armed()
	_omega_set_hull_solid(_phase >= 4)
	_update_labels()


func _omega_refresh_armed() -> void:
	for id in _omega_parts:
		var p = _omega_parts[id]
		if not is_instance_valid(p):
			continue
		var on := not bool(p.is_dead)
		if str(id).begins_with("hangar"):
			on = on and _phase >= 2
		p.set_armed(on)


func _omega_set_hangars_open(open: bool) -> void:
	var tex: Texture2D = ShipSpritesScr.get_texture(
		"omega_hangar_open" if open else "omega_hangar"
	)
	for id in ["hangar_l", "hangar_r"]:
		var p = _omega_parts.get(id)
		if is_instance_valid(p) and not bool(p.is_dead) and p.has_method("set_overlay"):
			p.set_overlay(tex)


func _on_omega_part_destroyed(part_id: String) -> void:
	if part_id.begins_with("laser"):
		_omega_hide_beam(part_id)
	Sfx.play("kill", 0.7)
	var main := get_tree().current_scene
	if main and main.has_method("add_screen_shake"):
		main.add_screen_shake(5.0, 0.16)
	_update_labels()
	# Leave area_entered before flipping monitorable (Godot blocks it).
	var next_ph := _omega_phase_for_kills(_omega_dead_count())
	if next_ph > _phase:
		call_deferred("_omega_enter_phase", next_ph)


func _omega_dead_count() -> int:
	var n := 0
	for id in _omega_parts:
		var p = _omega_parts[id]
		if is_instance_valid(p) and bool(p.is_dead):
			n += 1
	return n


func _omega_phase_for_kills(n: int) -> int:
	if n >= 6:
		return 4
	if n >= 4:
		return 3
	if n >= 2:
		return 2
	return 1


func _omega_all_parts_dead() -> bool:
	return not _omega_parts.is_empty() and _omega_dead_count() >= _omega_parts.size()


func _omega_bar_pool() -> Vector2:
	if _phase >= 4:
		return Vector2(health, max_health)
	var cur := 0.0
	var cap := 0.0
	for id in OMEGA_OFFSETS:
		var p = _omega_parts.get(id)
		if is_instance_valid(p):
			if not bool(p.is_dead):
				cur += float(p.health)
			cap += float(p.max_health)
		else:
			cap += float(OMEGA_PART_HP.get(id, 200.0))
	return Vector2(cur, maxf(cap, 1.0))


func _omega_part_live(id: String) -> bool:
	var p = _omega_parts.get(id)
	return is_instance_valid(p) and not bool(p.is_dead)


func _omega_fire_hull() -> void:
	# Last-phase pattern — starts at 4 kills, while the hull is still immune.
	_fire_aimed_volley(4)


func _update_omega_combat(delta: float) -> void:
	_omega_prune_adds()
	_omega_aim_cannons()
	_omega_update_lasers(delta)
	_omega_update_cannons(delta)
	_omega_clock_cd -= delta
	if _omega_clock_cd <= 0.0:
		_fire_clock(OMEGA_HULL_CLOCK, randf() * TAU, shot_speed * 0.9, shot_damage)
		Sfx.play("shoot", 0.55)
		_omega_clock_cd = OMEGA_CLOCK_INTERVAL
	if _phase >= 2:
		_omega_mine_cd -= delta
		if _omega_mine_cd <= 0.0:
			_omega_drop_mines()
			_omega_mine_cd = OMEGA_MINE_PAUSE
	if _phase >= 3:
		_omega_core_cd -= delta
		if _omega_core_cd <= 0.0:
			_omega_fire_hull()
			_omega_core_cd = OMEGA_HULL_FIRE


func _omega_update_cannons(delta: float) -> void:
	if not (_omega_part_live("cannon_l") or _omega_part_live("cannon_r")):
		_omega_cannon_burst_left = 0
		return
	if _omega_cannon_burst_left > 0:
		_omega_cannon_gap -= delta
		if _omega_cannon_gap > 0.0:
			return
		_fire_omega_cannons()
		_omega_cannon_burst_left -= 1
		if _omega_cannon_burst_left > 0:
			_omega_cannon_gap = OMEGA_CANNON_GAP
		else:
			_omega_cannon_cd = OMEGA_CANNON_PAUSE
		return
	_omega_cannon_cd -= delta
	if _omega_cannon_cd <= 0.0:
		_omega_cannon_burst_left = OMEGA_CANNON_BURST
		_omega_cannon_gap = 0.0


func _omega_aim_cannons() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	for id in _omega_turrets:
		if not _omega_part_live(id):
			continue
		var spr = _omega_turrets[id]
		if not is_instance_valid(spr):
			continue
		var dir := Vector2.DOWN
		if player and is_instance_valid(player):
			var to_p: Vector2 = player.global_position - spr.global_position
			if to_p.length_squared() > 4.0:
				dir = to_p.normalized()
				if dir.y < 0.15:
					dir.y = 0.15
					dir = dir.normalized()
		spr.rotation = dir.angle() - PI * 0.5


func _fire_omega_cannons() -> void:
	var n := OMEGA_CANNON_PAIR
	var fired := false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	for id in ["cannon_l", "cannon_r"]:
		if not _omega_part_live(id):
			continue
		var spr = _omega_turrets.get(id)
		if not is_instance_valid(spr):
			continue
		var origin: Vector2 = spr.global_position
		var dir := Vector2.DOWN
		if player and is_instance_valid(player):
			var to_p: Vector2 = player.global_position - origin
			if to_p.length_squared() > 4.0:
				dir = to_p.normalized()
				if dir.y < 0.15:
					dir.y = 0.15
					dir = dir.normalized()
		origin += dir * OMEGA_BARREL_LEN
		for i in n:
			var t := 0.0 if n <= 1 else (float(i) / float(n - 1) - 0.5)
			_spawn_shot(origin, dir.rotated(t * 0.18), OMEGA_CANNON_SPD, shot_damage, OMEGA_CANNON_LIFE)
		fired = true
	if fired:
		Sfx.play("shoot", 0.62)


func _omega_build_beams() -> void:
	for id in ["laser_l", "laser_r"]:
		var node := Node2D.new()
		node.name = "OmegaBeam_%s" % id
		node.visible = false
		node.z_index = 7
		add_child(node)
		var glow := Polygon2D.new()
		glow.color = Color(1.5, 0.4, 0.15, 0.22)
		node.add_child(glow)
		var poly := Polygon2D.new()
		poly.color = Color(1.6, 0.55, 0.2, 0.8)
		node.add_child(poly)
		_omega_beams[id] = {"node": node, "poly": poly, "glow": glow}


func _omega_rebuild_beam(id: String, charging: bool) -> void:
	var rec: Dictionary = _omega_beams.get(id, {})
	if rec.is_empty():
		return
	var hw := OMEGA_LASER_HALF_W * (0.7 if charging else 1.0)
	var len := OMEGA_LASER_LEN
	var poly: Polygon2D = rec.get("poly")
	var glow: Polygon2D = rec.get("glow")
	if poly:
		poly.polygon = PackedVector2Array([
			Vector2(-hw, 6.0), Vector2(-hw * 0.7, len),
			Vector2(hw * 0.7, len), Vector2(hw, 6.0)
		])
		poly.color = Color(1.3, 0.55, 0.2, 0.28) if charging else Color(1.55, 0.45, 0.18, 0.88)
	if glow:
		glow.polygon = PackedVector2Array([
			Vector2(-hw * 2.0, 4.0), Vector2(-hw * 1.3, len + 8.0),
			Vector2(hw * 1.3, len + 8.0), Vector2(hw * 2.0, 4.0)
		])
		glow.color = Color(1.5, 0.4, 0.15, 0.16 if charging else 0.28)


func _omega_begin_lasers() -> void:
	if not (_omega_part_live("laser_l") or _omega_part_live("laser_r")):
		return
	_omega_laser_state = "charging"
	_omega_laser_t = OMEGA_LASER_CHARGE
	for id in ["laser_l", "laser_r"]:
		if not _omega_part_live(id):
			continue
		var rec: Dictionary = _omega_beams.get(id, {})
		var node: Node2D = rec.get("node")
		if node:
			node.visible = true
		_omega_rebuild_beam(id, true)
	Sfx.play("laser_charge", 1.0)


func _omega_fire_lasers() -> void:
	_omega_laser_state = "firing"
	_omega_laser_t = OMEGA_LASER_FIRE
	_omega_laser_tick = 0.0
	Sfx.stop("laser_charge")
	Sfx.play("laser_fire", 0.85)
	for id in ["laser_l", "laser_r"]:
		if not _omega_part_live(id):
			_omega_hide_beam(id)
			continue
		_omega_rebuild_beam(id, false)
		var rec: Dictionary = _omega_beams.get(id, {})
		var node: Node2D = rec.get("node")
		if node:
			node.visible = true


func _omega_end_lasers() -> void:
	_omega_laser_state = "idle"
	_omega_laser_t = 0.0
	Sfx.stop("laser_charge")
	Sfx.stop("laser_fire")
	for id in _omega_beams:
		_omega_hide_beam(id)


func _omega_hide_beam(id: String) -> void:
	var rec: Dictionary = _omega_beams.get(id, {})
	var node: Node2D = rec.get("node")
	if node:
		node.visible = false


func _omega_update_lasers(delta: float) -> void:
	for id in ["laser_l", "laser_r"]:
		var rec: Dictionary = _omega_beams.get(id, {})
		var node: Node2D = rec.get("node")
		var part = _omega_parts.get(id)
		if node and is_instance_valid(part):
			node.global_position = part.global_position
			node.rotation = 0.0
	if not (_omega_part_live("laser_l") or _omega_part_live("laser_r")):
		if _omega_laser_state != "idle":
			_omega_end_lasers()
		return
	if _omega_laser_state == "idle":
		_omega_laser_cd -= delta
		if _omega_laser_cd <= 0.0:
			_omega_begin_lasers()
		return
	if _omega_laser_state == "charging":
		_omega_laser_t -= delta
		var pulse := 0.25 + 0.35 * absf(sin(_time * 14.0))
		for id in ["laser_l", "laser_r"]:
			if not _omega_part_live(id):
				_omega_hide_beam(id)
				continue
			var rec: Dictionary = _omega_beams.get(id, {})
			var poly: Polygon2D = rec.get("poly")
			var glow: Polygon2D = rec.get("glow")
			if poly:
				poly.modulate.a = pulse
			if glow:
				glow.modulate.a = 0.2 + 0.45 * absf(sin(_time * 18.0))
		if _omega_laser_t <= 0.0:
			_omega_fire_lasers()
		return
	if _omega_laser_state == "firing":
		_omega_laser_t -= delta
		if _omega_laser_t <= 0.0:
			_omega_end_lasers()
			_omega_laser_cd = OMEGA_LASER_REST
			return
		var pulse := 0.8 + 0.2 * sin(_time * 22.0)
		for id in ["laser_l", "laser_r"]:
			if not _omega_part_live(id):
				_omega_hide_beam(id)
				continue
			var rec: Dictionary = _omega_beams.get(id, {})
			var poly: Polygon2D = rec.get("poly")
			var glow: Polygon2D = rec.get("glow")
			if poly:
				poly.modulate.a = pulse
			if glow:
				glow.modulate.a = 0.5 + 0.25 * sin(_time * 18.0)
		_omega_laser_tick -= delta
		if _omega_laser_tick > 0.0:
			return
		_omega_laser_tick = OMEGA_LASER_TICK
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player and is_instance_valid(player):
			for id in ["laser_l", "laser_r"]:
				if _omega_part_live(id) and _omega_player_in_beam(id, player.global_position):
					if player.has_method("take_damage"):
						player.take_damage(OMEGA_LASER_DMG)
					break


func _omega_player_in_beam(id: String, world_pos: Vector2) -> bool:
	var rec: Dictionary = _omega_beams.get(id, {})
	var node: Node2D = rec.get("node")
	if node == null or not node.visible:
		return false
	var local: Vector2 = world_pos - node.global_position
	# Point-test plus player hull so standing in the visible beam actually ticks.
	return local.y >= -8.0 and local.y <= OMEGA_LASER_LEN \
		and absf(local.x) <= OMEGA_LASER_HALF_W * 1.15 + OMEGA_LASER_PLAYER_PAD


func _omega_drop_mines() -> void:
	_omega_prune_adds()
	if _omega_adds.size() >= OMEGA_MINE_CAP:
		return
	var dropped := false
	for id in ["hangar_l", "hangar_r"]:
		if not _omega_part_live(id):
			continue
		if _omega_adds.size() >= OMEGA_MINE_CAP:
			break
		var part = _omega_parts[id]
		var at: Vector2 = part.global_position + Vector2(0.0, 18.0)
		var mine := _spawn_nexus_mine(at)
		if mine:
			_omega_adds.append(mine)
		dropped = true
	if dropped:
		Sfx.play("phase", 0.5)
		_omega_mine_cd = OMEGA_MINE_PAUSE


func _omega_prune_adds() -> void:
	var alive: Array = []
	for a in _omega_adds:
		if is_instance_valid(a) and not bool(a.get("is_dead")):
			alive.append(a)
	_omega_adds = alive


func _animate_visual() -> void:
	if _sprite:
		_sprite.position.y = sin(_time * 3.5) * 2.5
		_sprite.rotation = 0.0
		_sprite.skew = 0.0
		_sprite.scale = Vector2(_ship_scale, _ship_scale)
	if _glow_sprite and _sprite:
		if _boss_id == "omega":
			_glow_sprite.visible = false
		else:
			_glow_sprite.position = _sprite.position
			_glow_sprite.rotation = 0.0
			_glow_sprite.skew = 0.0
			_glow_sprite.scale = Vector2(_ship_scale * 1.22, _ship_scale * 1.22)
			_glow_sprite.modulate.a = 0.32 + 0.12 * sin(_aura_pulse)
	# Nexus turrets are hull children — never reparent, resize, or offset them here.

func take_damage(amount: float) -> void:
	if is_dead:
		return
	# Split already committed — a second bolt in the same flush must not
	# fall through into a real death and skip the 1→2→4 chain.
	if _slime_dormant or _slime_split_started:
		return
	# Omega hull is invulnerable until the core phase; parts eat the bolts.
	if _boss_id == "omega" and _phase < 4:
		return
	if not _can_fight:
		amount *= 0.35
	health -= amount
	_update_labels()
	Sfx.play("boss_hit", randf_range(0.9, 1.05))
	if _sprite:
		_sprite.modulate = Color(2.2, 1.6, 1.3)
		var tw := create_tween()
		tw.tween_property(_sprite, "modulate", Color.WHITE, 0.1)

	var ratio := health / maxf(max_health, 0.001)
	var new_phase := 1
	if _boss_id == "omega":
		new_phase = _phase
	elif ratio <= 0.33:
		new_phase = 3
	elif ratio <= 0.66:
		new_phase = 2
	if new_phase != _phase:
		_phase = new_phase
		phase_changed.emit(_phase)
		Sfx.play("phase", 0.85 + float(_phase) * 0.1)
		_fire_cd = minf(_fire_cd, 0.3)
		if _boss_id == "apex":
			_laser_cd = minf(_laser_cd, 0.8)
		if _boss_id == "nexus":
			_turret_shot_cd = minf(_turret_shot_cd, 0.35)
			_mine_cd = minf(_mine_cd, 0.55)
		if _boss_id == "tyrant":
			_turret_shot_cd = minf(_turret_shot_cd, 0.35)
			_pulse_cd = minf(_pulse_cd, 0.5)
		var main := get_tree().current_scene
		if main and main.has_method("add_screen_shake") and _boss_id != "tempest":
			main.add_screen_shake(6.0, 0.2)

	if health <= 0.0:
		_die(false)

# --- Fire patterns -----------------------------------------------------------

func _fire_overseer() -> void:
	# Aimed volleys — learning boss, mostly toward player.
	var n := _shot_count()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var aim := Vector2(global_position.x, Playfield.PLAYER_Y)
	if player and is_instance_valid(player):
		aim = player.global_position
	for i in n:
		var t := 0.0 if n <= 1 else (float(i) / float(n - 1) - 0.5)
		var target := aim + Vector2(t * 90.0, 0.0)
		var origin := global_position + Vector2(t * 18.0, 20.0)
		var dir := (target - origin).normalized()
		_spawn_shot(origin, dir, shot_speed * (1.0 + 0.05 * float(_phase - 1)), shot_damage * (1.0 + 0.08 * float(_phase - 1)))
	Sfx.play("shoot", 0.65 + float(_phase) * 0.08)

func _fire_warden() -> void:
	# Mix: aimed volleys OR sequential clock sweep (1→2→3… o'clock, not instant).
	if _sweep_active:
		return
	var use_clock := randf() < (0.45 if _phase == 1 else (0.55 if _phase == 2 else 0.65))
	# 50% flip to the OTHER pattern — no long spams, still unpredictable.
	if randf() < 0.5:
		use_clock = not use_clock
	if use_clock:
		_start_clock_sweep()
	else:
		_fire_aimed_volley(_shot_count())
	# Next pattern waits a beat after this one starts
	_fire_cd = _fire_interval() + (1.15 if use_clock else 0.15)

func _start_clock_sweep() -> void:
	# 12 hour-marks; fire one at a time so the full ring takes ~1.1–1.4s.
	var marks := 12
	_sweep_active = true
	_sweep_left = marks
	_sweep_step = TAU / float(marks)
	# Start at a random hour; always go clockwise
	_sweep_angle = randf() * TAU
	_sweep_spd = shot_speed * (0.9 + 0.04 * float(_phase))
	_sweep_dmg = shot_damage
	# Slightly faster in later phases, still readable
	_sweep_cd = 0.0
	Sfx.play("shoot", 0.5 + float(_phase) * 0.06)

func _update_sweep(delta: float) -> void:
	if not _sweep_active or is_dead:
		return
	_sweep_cd -= delta
	if _sweep_cd > 0.0:
		return
	# Spacing between hour marks (~0.09–0.11s → full circle ~1.1–1.3s)
	var gap := 0.11 - float(_phase - 1) * 0.01
	_sweep_cd = maxf(0.08, gap)
	var dir := Vector2(cos(_sweep_angle), sin(_sweep_angle)).normalized()
	_spawn_shot(global_position + dir * 22.0, dir, _sweep_spd, _sweep_dmg)
	Sfx.play("shoot", 0.48 + float(_sweep_left) * 0.02)
	_sweep_angle += _sweep_step
	_sweep_left -= 1
	if _sweep_left <= 0:
		_sweep_active = false

func _fire_aimed_volley(n: int) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var aim := Vector2(global_position.x, Playfield.PLAYER_Y)
	var speed := shot_speed * (1.0 + 0.04 * float(_phase - 1))
	# Fan sweeps along the player's motion by default — an orbit gets bracketed,
	# not just re-aimed at a single point. Falls back to horizontal when idle.
	var fan_axis := Vector2.RIGHT
	if player and is_instance_valid(player):
		aim = player.global_position
		var to_player := aim - global_position
		var dist := to_player.length()
		if dist > 1.0:
			# A: intercept lead — aim where the player WILL be when the bolt lands
			# (velocity × time-to-impact, clamped, 80% lead so it reads fair).
			# Kills the orbit-and-shoot exploit: the volley now meets you on the arc.
			var vel := Vector2.ZERO
			if "velocity" in player:
				vel = player.get("velocity")
			var lead := vel * (dist / maxf(speed, 1.0))
			aim += lead.limit_length(180.0) * 0.8
			if vel.length_squared() > 2500.0:
				fan_axis = vel.normalized()
	var count := maxi(n, 1)
	# B: wider fan centered on the lead point (old 85px total). Even counts keep
	# a dead-center bolt so a stationary player can't thread the gap.
	var half_spread := 75.0 + float(_phase) * 10.0
	for i in count:
		var t := float(i) / float(maxi(count - 1, 1)) - 0.5
		if count % 2 == 0:
			t = float(i - (count - 2)) * 0.5  # dead-center bolt + spill one side
		var target := aim + fan_axis * (t * half_spread * 2.0)
		var origin := global_position + Vector2(t * 16.0, 18.0)
		var dir := (target - origin).normalized()
		_spawn_shot(origin, dir, speed, shot_damage)
	Sfx.play("shoot", 0.6 + float(_phase) * 0.07)

func _fire_harbinger_rotation() -> void:
	# Clock ring, aimed volley, or dash strike — never the same twice in a row.
	var prev := _harbinger_cycle
	while _harbinger_cycle == prev:
		_harbinger_cycle = randi() % 3
	match _harbinger_cycle:
		0: _fire_harbinger()
		1: _fire_aimed_volley(mini(_shot_count(), 5))
		2: _start_harbinger_strike()

func _start_harbinger_strike() -> void:
	# Dash at the player now; the fan fires as the dash commits (see mover).
	_strike_pending = true
	_dash_cd = -1.0
	Sfx.play("phase", 0.7)

func _fire_strike_fan() -> void:
	# Fan of three aimed bolts, fired the moment the dash starts.
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var aim := Vector2(global_position.x, Playfield.PLAYER_Y)
	if player and is_instance_valid(player):
		aim = player.global_position
	for i in 3:
		var t := float(i) - 1.0
		var target := aim + Vector2(t * 55.0, 0.0)
		var dir := (target - global_position).normalized()
		_spawn_shot(global_position + dir * 24.0, dir, shot_speed * 1.05, shot_damage)
	Sfx.play("shoot", 0.7 + float(_phase) * 0.05)

func _fire_apex_rotation() -> void:
	# Clock ring or twin counter-rotating rings (laser stays on its own timer).
	var prev := _apex_cycle
	while _apex_cycle == prev:
		_apex_cycle = randi() % 2
	match _apex_cycle:
		0: _fire_apex()
		1: _fire_apex_twins()

func _fire_apex_twins() -> void:
	# Two rings rotating in opposite directions — a pinwheel.
	var n := _shot_count()
	var spin := _time * 0.6 + float(_phase) * 0.15
	var spd := shot_speed * 0.95
	_fire_clock(n, spin, spd, shot_damage)
	_fire_clock(n, -spin, spd, shot_damage)
	Sfx.play("shoot", 0.72 + float(_phase) * 0.04)

func _fire_harbinger() -> void:
	# Single lighter clock ring (no double rings); phase 3 adds one aimed bolt.
	var n := _shot_count()
	var spin := _time * 0.4
	_fire_clock(n, spin, shot_speed * 0.92, shot_damage * 0.95)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and is_instance_valid(player) and _phase >= 3:
		var dir := (player.global_position - global_position).normalized()
		_spawn_shot(global_position + dir * 24.0, dir, shot_speed * 1.05, shot_damage)
	Sfx.play("shoot", 0.68 + float(_phase) * 0.05)

func _fire_apex() -> void:
	# Single clock ring; occasional aimed bolt. Laser is separate + telegraphed (down only).
	var n := _shot_count()
	var spin := _time * 0.5 + float(_phase) * 0.1
	_fire_clock(n, spin, shot_speed * 0.95, shot_damage)
	if randf() < 0.3 + 0.15 * float(_phase - 1):
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player and is_instance_valid(player):
			var dir := (player.global_position - global_position).normalized()
			_spawn_shot(global_position + dir * 24.0, dir, shot_speed * 1.1, shot_damage * 1.05)
	Sfx.play("shoot", 0.72 + float(_phase) * 0.04)


# --- Nexus: dual gunner turrets + mine drops (no laser / clock) ---------------

func _update_nexus_combat(delta: float) -> void:
	_turret_shot_cd -= delta
	_mine_cd -= delta
	if _turret_shot_cd <= 0.0:
		_fire_nexus_turrets()
		# Dual aimed salvos — slightly faster each phase
		_turret_shot_cd = maxf(0.72, 1.25 - float(_phase) * 0.14)
	if _mine_cd <= 0.0:
		_drop_nexus_mines()
		_mine_cd = _fire_interval() * randf_range(0.8, 1.25)


func _nexus_aim_dir(from: Vector2) -> Vector2:
	var dir := Vector2.DOWN
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and is_instance_valid(p):
		var dead := false
		if "is_dead" in p:
			dead = bool(p.is_dead)
		if not dead:
			var to_p := p.global_position - from
			if to_p.length_squared() > 4.0:
				dir = to_p.normalized()
				# Soft clamp: never fire hard upward
				if dir.y < 0.12:
					dir.y = 0.12
					dir = dir.normalized()
	return dir


func _aim_nexus_turrets() -> void:
	# Rotation only — position/scale stay fixed on the hull sprite.
	for t in _turret_sprites:
		if not is_instance_valid(t):
			continue
		var dir := _nexus_aim_dir(t.global_position)
		# Turret art points down (+Y); Godot 0 rad = +X
		t.rotation = dir.angle() - PI * 0.5


func _fire_nexus_turrets() -> void:
	if is_dead:
		return
	var world := get_parent()
	if world == null:
		return
	var dmg := shot_damage * (1.0 + 0.06 * float(_phase - 1))
	var spd := shot_speed * (1.0 + 0.04 * float(_phase - 1))
	for t in _turret_sprites:
		if not is_instance_valid(t):
			continue
		var mount: Vector2 = t.global_position
		var dir := _nexus_aim_dir(mount)
		var origin := mount + dir * NEXUS_BARREL_LEN
		_spawn_shot(origin, dir, spd, dmg)
	_aim_nexus_turrets()
	Sfx.play("shoot", 0.58 + float(_phase) * 0.05)


func _drop_nexus_mines() -> void:
	if is_dead or BASIC_ENEMY_SCENE == null:
		return
	var count := _shot_count()
	# Drop from ventral bays under the hull
	var bay_y := 38.0
	var bases: Array[Vector2] = []
	if count <= 1:
		bases.append(Vector2(0.0, bay_y))
	else:
		bases.append(Vector2(-28.0, bay_y))
		bases.append(Vector2(28.0, bay_y))
	for off in bases:
		var spawn_pos := global_position + off + Vector2(randf_range(-10.0, 10.0), 4.0)
		_spawn_nexus_mine(spawn_pos)
	Sfx.play("phase", 0.55 + float(_phase) * 0.05)

func _spawn_nexus_mine(at: Vector2) -> Node:
	var world := get_parent()
	if world == null:
		return null
	var child: Node = BASIC_ENEMY_SCENE.instantiate()
	if child == null:
		return null
	if child is Node2D:
		(child as Node2D).position = at
	world.add_child(child)
	if child is Node2D:
		(child as Node2D).global_position = at
	if child.has_method("setup_kind"):
		child.setup_kind("mini", NEXUS_MINE_HP, NEXUS_MINE_SPD)
	if "is_split_child" in child:
		child.is_split_child = true
	if "_base_x" in child:
		child.set("_base_x", at.x)
	# Do not register with LevelRunner wave counter — boss fight owns win condition.
	return child


func _fire_clock(count: int, phase_rad: float, spd: float, dmg: float) -> void:
	var n := maxi(count, 3)
	for i in n:
		var ang := phase_rad + TAU * float(i) / float(n)
		var dir := Vector2(cos(ang), sin(ang)).normalized()
		_spawn_shot(global_position + dir * 22.0, dir, spd, dmg)

func _spawn_shot(origin: Vector2, dir: Vector2, spd: float, dmg: float, life: float = -1.0) -> void:
	var proj := CombatFxScr.spawn_enemy_bolt(get_parent(), origin, dir, spd, dmg, "", life)
	if proj == null:
		return
	var tint := Color(
		minf(_theme_color.r * 1.2 + 0.35, 1.6),
		minf(_theme_color.g * 0.85 + 0.2, 1.3),
		minf(_theme_color.b * 0.85 + 0.2, 1.3)
	)
	# Keep the authored enemy_bolt look. Boss theme used to recolor the
	# sprite (Omega's gold turned the old green rim muddy); skip that.
	if proj.has_node("Visual") and proj.get_node("Visual") is Polygon2D:
		(proj.get_node("Visual") as Polygon2D).color = tint

# --- Apex barrier laser (charge ~1s → beam 1–1.5s) ---------------------------

func _pick_laser_angle() -> void:
	# Always fire the barrier laser straight down the arena (never side sweeps).
	_laser_angle = Vector2.DOWN.angle()

func _begin_laser_charge() -> void:
	# ~1s telegraph: dim flickering beam shows where the barrier will land.
	_laser_charging = true
	_laser_charge_left = LASER_CHARGE
	_laser_left = 0.0
	_pick_laser_angle()
	if _laser_node:
		_laser_node.visible = true
		_laser_node.rotation = _laser_angle
	_rebuild_laser_poly(true)
	Sfx.play("laser_charge", 1.0)
	var main := get_tree().current_scene
	if main and main.has_method("add_screen_shake"):
		main.add_screen_shake(2.0, 0.1)

func _fire_laser() -> void:
	_laser_charging = false
	_laser_charge_left = 0.0
	_laser_left = randf_range(LASER_DURATION_MIN, LASER_DURATION_MAX)
	_laser_cd = randf_range(4.5, 6.0) - float(_phase) * 0.5
	_laser_tick = 0.0
	if _laser_node:
		_laser_node.visible = true
		_laser_node.rotation = _laser_angle
	_rebuild_laser_poly(false)
	Sfx.stop("laser_charge")
	Sfx.play("apex_beam", 1.0)
	var main := get_tree().current_scene
	if main and main.has_method("add_screen_shake"):
		main.add_screen_shake(5.0, 0.18)

func _end_laser() -> void:
	_laser_left = 0.0
	_laser_charge_left = 0.0
	_laser_charging = false
	_laser_retreating = false
	Sfx.stop("laser_charge")
	Sfx.stop("laser_fire")
	Sfx.stop("apex_beam")
	if _laser_node:
		_laser_node.visible = false

func _rebuild_laser_poly(charging: bool) -> void:
	# Local-space beam along +X (rotated by node)
	var hw := LASER_HALF_W * (1.0 + 0.1 * float(_phase - 1))
	var len := LASER_LENGTH
	if charging:
		hw *= 0.7
	if _laser_poly:
		_laser_poly.polygon = PackedVector2Array([
			Vector2(8, -hw), Vector2(len, -hw * 0.7), Vector2(len, hw * 0.7), Vector2(8, hw)
		])
		if charging:
			_laser_poly.color = Color(1.3, 0.55, 0.2, 0.28)
		else:
			_laser_poly.color = Color(
				minf(_theme_color.r + 0.5, 1.6),
				minf(_theme_color.g + 0.15, 1.0),
				minf(_theme_color.b * 0.5, 0.5),
				0.9
			)
	if _laser_glow:
		_laser_glow.polygon = PackedVector2Array([
			Vector2(4, -hw * 2.2), Vector2(len + 10, -hw * 1.4), Vector2(len + 10, hw * 1.4), Vector2(4, hw * 2.2)
		])
		_laser_glow.color = Color(1.5, 0.4, 0.15, 0.18 if charging else 0.32)

func _update_laser(delta: float) -> void:
	if _laser_charging:
		_laser_charge_left -= delta
		if _laser_node:
			_laser_node.rotation = _laser_angle
			# Flicker / pulse so the charge is obvious
			var pulse := 0.25 + 0.35 * absf(sin(_time * 14.0))
			if _laser_poly:
				_laser_poly.modulate.a = pulse
			if _laser_glow:
				_laser_glow.modulate.a = 0.2 + 0.45 * absf(sin(_time * 18.0))
		if _laser_charge_left <= 0.0:
			_fire_laser()
		return

	if _laser_left <= 0.0:
		return
	_laser_left -= delta
	if _laser_left <= 0.0:
		_end_laser()
		return
	if _laser_node:
		_laser_node.rotation = _laser_angle
		var pulse := 0.8 + 0.2 * sin(_time * 22.0)
		if _laser_poly:
			_laser_poly.modulate.a = pulse
		if _laser_glow:
			_laser_glow.modulate.a = 0.55 + 0.3 * sin(_time * 18.0)

	_laser_tick -= delta
	if _laser_tick > 0.0:
		return
	_laser_tick = 0.12
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not is_instance_valid(player):
		return
	if _player_in_laser(player.global_position):
		if player.has_method("take_damage"):
			player.take_damage(LASER_DMG * (0.9 + 0.1 * float(_phase)))

func _player_in_laser(world_pos: Vector2) -> bool:
	# Transform player into laser local space (beam along +X from boss).
	var local := (world_pos - global_position).rotated(-_laser_angle)
	var hw := LASER_HALF_W * (1.15 + 0.08 * float(_phase - 1))
	return local.x >= 6.0 and local.x <= LASER_LENGTH and absf(local.y) <= hw

func _leak() -> void:
	has_leaked = true
	var leak_dmg := maxf(1.0, health)
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("take_damage") and not GameManager.outro_active:
		player.take_damage(leak_dmg)
	_die(true)

func _die(from_leak: bool) -> void:
	if is_dead:
		return
	# Viscid chain: big/medium slimes never die — they split. Small slimes
	# pop for real; the last one standing runs the boss victory sequence.
	if _boss_id == "viscid" and not from_leak and not _slime_split_started \
			and _slime_size != "small":
		_begin_slime_split()
		return
	is_dead = true
	death_fx_done = false
	_can_fight = false
	_end_laser()
	_sweep_active = false
	# Freeze combat collision so the corpse is only a light show.
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col:
		col.set_deferred("disabled", true)
	set_deferred("collision_layer", 0)
	for t in _turret_sprites:
		if is_instance_valid(t):
			t.visible = false
	if not from_leak:
		GameManager.register_kill(score_value)
	died.emit()
	# Cast wells don't linger past the fight.
	if _tyrant_well and is_instance_valid(_tyrant_well):
		_tyrant_well.queue_free()
	# Sentinel escort kamikazes clear with the carrier — no stragglers in
	# the victory light show.
	for s in _sentinel_skm:
		if is_instance_valid(s):
			s.queue_free()
	_sentinel_skm.clear()
	_omega_end_lasers()
	for a in _omega_adds:
		if is_instance_valid(a):
			a.queue_free()
	_omega_adds.clear()
	for id in _omega_parts:
		var p = _omega_parts[id]
		if is_instance_valid(p):
			p.queue_free()
	_omega_parts.clear()
	if _boss_id == "viscid" and _slime_size == "small":
		# Last live slime owns the victory outro. Notify the chain only after
		# FX so the root stays in-tree until the bangs finish (LevelRunner
		# tracks the root; freeing it mid-sequence cuts the win wait short).
		if _chain_has_live_slime():
			if _slime_parent != null:
				_slime_parent._on_slime_gone_from(self)
			_slime_pop_death()
			return
		GameManager.outro_active = true
		_run_death_sequence(false)
		return
	# Victory lock — player invulnerable, mines chain-react without hurting.
	GameManager.outro_active = true
	# Async multi-bang sequence (all bosses).
	_run_death_sequence(from_leak)


func _run_death_sequence(from_leak: bool) -> void:
	var main := get_tree().current_scene
	# Opening punch
	Sfx.play("boss_hit", 0.85)
	Sfx.play("kill", 0.75)
	if main and main.has_method("add_screen_shake"):
		main.add_screen_shake(12.0 if not from_leak else 7.0, 0.4)
	_spawn_bang_burst(global_position, 1.0)

	# Chain-detonate every mine (and leftover fodder) with staggered bangs.
	await _chain_detonate_field()

	# Several hull bangs while the ship fades.
	var bangs := 5 if not from_leak else 3
	var base_scale := scale
	for i in bangs:
		if not is_instance_valid(self):
			return
		var off := Vector2(randf_range(-42.0, 42.0), randf_range(-28.0, 28.0))
		_spawn_bang_burst(global_position + off, 0.75 + float(i) * 0.12)
		var pitch := 0.65 + float(i) * 0.08
		if i % 2 == 0:
			Sfx.play("boss_hit", pitch)
		else:
			Sfx.play("kill", pitch)
		if main and main.has_method("add_screen_shake"):
			main.add_screen_shake(5.0 + float(i) * 1.2, 0.14)
		modulate = Color(2.2, 1.6, 1.2, modulate.a)
		var flash := create_tween()
		var target_a := 1.0 - (float(i + 1) / float(bangs + 1)) * 0.55
		flash.tween_property(self, "modulate", Color(1.0, 0.7, 0.5, target_a), 0.12)
		var wobble := base_scale * (1.0 + 0.04 * float(i % 2))
		flash.parallel().tween_property(self, "scale", wobble, 0.1)
		await get_tree().create_timer(0.22 if not from_leak else 0.16).timeout

	if not is_instance_valid(self):
		return

	# Long fade-out + final bloom
	Sfx.play("phase", 0.7)
	Sfx.play("boss_hit", 0.55)
	if main and main.has_method("add_screen_shake"):
		main.add_screen_shake(14.0, 0.45)
	_spawn_bang_burst(global_position, 1.6)
	_spawn_bang_burst(global_position + Vector2(-30, 10), 1.0)
	_spawn_bang_burst(global_position + Vector2(30, -8), 1.0)

	var fade := create_tween()
	fade.set_parallel(true)
	fade.tween_property(self, "modulate:a", 0.0, 0.85)
	fade.tween_property(self, "scale", base_scale * Vector2(1.35, 0.35), 0.85)
	if _sprite and is_instance_valid(_sprite):
		fade.tween_property(_sprite, "modulate", Color(2.0, 1.2, 0.4, 0.0), 0.85)
	await fade.finished

	if not is_instance_valid(self):
		return
	# Last crack
	Sfx.play("kill", 0.5)
	_spawn_bang_burst(global_position, 1.2)
	death_fx_done = true
	if _boss_id == "viscid" and _slime_size == "small":
		if _slime_parent != null and is_instance_valid(_slime_parent):
			_slime_parent._on_slime_gone_from(self)
	queue_free()


func _chain_detonate_field() -> void:
	var world := get_parent()
	if world == null:
		return
	var targets: Array = []
	for n in get_tree().get_nodes_in_group("enemies"):
		if n == self or not is_instance_valid(n):
			continue
		# Prefer mines; also clear any other non-boss leftovers.
		if n.is_in_group("boss"):
			continue
		var is_m := "is_mine" in n and bool(n.is_mine)
		targets.append({"node": n, "mine": is_m, "x": (n as Node2D).global_position.x if n is Node2D else 0.0})
	# Mines first (left→right), then other fodder.
	targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a.get("mine", false)) != bool(b.get("mine", false)):
			return bool(a.get("mine", false))
		return float(a.get("x", 0.0)) < float(b.get("x", 0.0))
	)
	if targets.is_empty():
		await get_tree().create_timer(0.12).timeout
		return
	var main := get_tree().current_scene
	for i in targets.size():
		var entry: Dictionary = targets[i]
		# Keep untyped: `as Node` / typed assign on a freed Object raises
		# "Trying to cast a freed object" (earlier chain bangs free peers).
		var n = entry.get("node")
		if not is_instance_valid(n):
			continue
		if n.has_method("detonate_cinematic"):
			n.detonate_cinematic()
		elif n.has_method("queue_free"):
			n.queue_free()
		if main and is_instance_valid(main) and main.has_method("add_screen_shake") and i % 2 == 0:
			main.add_screen_shake(3.5, 0.08)
		# Stagger so the field "pops" instead of one frame of chaos.
		if not is_instance_valid(self):
			return
		await get_tree().create_timer(0.07).timeout
	# Brief beat before hull multi-bangs.
	if not is_instance_valid(self):
		return
	await get_tree().create_timer(0.15).timeout


func _spawn_bang_burst(at: Vector2, power: float = 1.0) -> void:
	var world := get_parent()
	if world == null:
		return
	var p := CPUParticles2D.new()
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = int(28.0 * power)
	p.lifetime = 0.45 + 0.15 * power
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 40.0 * power
	p.initial_velocity_max = 220.0 * power
	p.gravity = Vector2(0, 140)
	p.scale_amount_min = 2.0 * power
	p.scale_amount_max = 6.5 * power
	p.color = _theme_color if randf() < 0.55 else Color(1.5, 0.9, 0.35)
	p.z_index = 40
	world.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	# Second warmer ring for bigger bangs
	if power >= 1.0:
		var p2 := CPUParticles2D.new()
		p2.emitting = true
		p2.one_shot = true
		p2.explosiveness = 1.0
		p2.amount = int(18.0 * power)
		p2.lifetime = 0.35
		p2.direction = Vector2(0, -1)
		p2.spread = 180.0
		p2.initial_velocity_min = 80.0
		p2.initial_velocity_max = 280.0 * power
		p2.scale_amount_min = 1.5
		p2.scale_amount_max = 4.0
		p2.color = Color(1.7, 1.2, 0.4, 0.9)
		p2.z_index = 41
		world.add_child(p2)
		p2.global_position = at
		p2.finished.connect(p2.queue_free)


func _death_burst() -> void:
	_spawn_bang_burst(global_position, 1.0)
	for i in 3:
		_spawn_bang_burst(
			global_position + Vector2(randf_range(-24, 24), randf_range(-14, 14)),
			0.7
		)

func _update_labels() -> void:
	var bar_hp := health
	var bar_max := max_health
	if _boss_id == "omega":
		var pool := _omega_bar_pool()
		bar_hp = pool.x
		bar_max = pool.y
	if hp_label:
		hp_label.text = str(maxi(0, int(ceil(bar_hp))))
		# Omega part numbers live on the parts; hull number only in core phase.
		hp_label.visible = _boss_id != "omega" or _phase >= 4
	if name_label:
		if _boss_id == "omega":
			name_label.text = "%s  %s" % [_display_name, OMEGA_PHASE_NAME.get(_phase, "CORE")]
		else:
			name_label.text = "%s  P%d" % [_display_name, _phase]
	if _hp_fill and bar_max > 0.0:
		var ratio := clampf(bar_hp / bar_max, 0.0, 1.0)
		var half := 50.0 if _boss_id == "nexus" else 38.0
		var y := -86.0 if _boss_id == "nexus" else -64.0
		if _boss_id == "omega":
			half = 90.0
			y = -150.0
		if _boss_id == "viscid":
			if _slime_size == "big":
				half = 56.0
				y = -142.0
			elif _slime_size == "medium":
				half = 40.0
				y = -62.0
			else:
				half = 32.0
				y = -42.0
		var w := (half * 2.0 - 4.0) * ratio
		_hp_fill.polygon = PackedVector2Array([
			-half + 2.0, y + 2.0, -half + 2.0 + w, y + 2.0,
			-half + 2.0 + w, y + 6.0, -half + 2.0, y + 6.0
		])
		if ratio > 0.5:
			_hp_fill.color = Color(1.15, 0.4, 0.3)
		elif ratio > 0.33:
			_hp_fill.color = Color(1.3, 0.7, 0.2)
		else:
			_hp_fill.color = Color(1.5, 0.2, 0.15)
