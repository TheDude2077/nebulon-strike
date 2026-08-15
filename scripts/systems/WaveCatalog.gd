extends RefCounted
class_name WaveCatalog

## Single source of truth for enemy TTK, speeds, and level authoring helpers.
##
## Design rules (fresh loadout, no portal power — base bolt only):
##   Balance.BASE_DAMAGE = 5, fire rate 5/s, hit factor ~0.7 → ~17.5 DPS
##   Kind HP is always `shots_to_kill * Balance.BASE_DAMAGE` so portals always feel good.
##
## Usage:
##   var k := WaveCatalog.kit(1)   # sector 1 kit (speeds, gaps, tank scaling)
##   k.wave("WAVE 1", k.wall("drone", 6) + k.after_fodder() + k.pairs("gunner", 1))
##   k.log_sector(steps)          # prints enemy counts / HP-shots / pressure / ~clear time
##
## Difficulty units ("pressure"): sum of per-kind weights. Rough wave targets:
##   S1  6–18   |  S2 10–24  |  S3 14–30  |  S4 18–36
##   6 drones ≈ 6, gunner ≈ 3.2, burst ≈ 4.2, shield ≈ 4.8, splitter ≈ 5.2

# ── Combat baseline ──────────────────────────────────────────────────────────
## Player cannon stats come from Balance.gd (single tuning surface); kind HP is
## shots_to_kill × Balance.BASE_DAMAGE, so retuning damage re-derives every HP.
const HIT_FACTOR := 0.70

## Wave catalog for SectorKit: TTK shots × base bolt 5 (WaveCatalog_kit)

## Print a budget line for every wave when a sector is built (toggle off if noisy).
static var log_budgets: bool = true

# ── Kind catalog ─────────────────────────────────────────────────────────────
## Single source of truth for live enemy kinds. Unknown ids push_error and
## refuse (they must not silently become drones).
## shots  = base bolts to kill (TTK currency). 0 = unkillable (diver).
## speed  = role key → SectorKit speed table
## weight = pressure units (density + threat, not pure HP)
## tank_scale = add (sector-1) shots on higher sectors
## score / scale = kill points + body scale (was BasicEnemy.KIND_DEFAULTS)
const KIND := {
	"fast": {
		"shots": 1.0, "speed": "fast", "weight": 1.0, "role": "dart",
		"score": 12, "scale": 0.9,
	},
	"drone": {
		"shots": 2.0, "speed": "fodder", "weight": 1.0, "role": "fodder",
		"score": 10, "scale": 0.72,
	},
	"zigzag": {
		"shots": 3.0, "speed": "mid", "weight": 1.25, "role": "mid",
		"score": 14, "scale": 0.95,
	},
	"mini": {
		# Splitter mines: slow home + contact explode (not fast darts).
		"shots": 1.5, "speed": "mine", "weight": 1.1, "role": "mine",
		"score": 12, "scale": 0.85,
	},
	# Ion storm darts: slow crackle-zigzag; blip-dodges the first bolt on a
	# 2s cooldown, so the second shot lands (1-shot hull).
	"spark": {
		"shots": 1.0, "speed": "spark", "weight": 1.1, "role": "dart",
		"score": 12, "scale": 0.95,
	},
	# Electric tanks: fast cruise in, stop, charge, then a telegraphed lance.
	"tesla": {
		"shots": 8.0, "speed": "tesla", "weight": 4.6, "role": "shooter",
		"score": 30, "scale": 1.1,
	},
	# Shooters: chunky mid-threats — pressure is bolts + HP, not pure sponge
	"gunner": {
		"shots": 5.0, "speed": "gunner", "weight": 3.2, "role": "shooter",
		"score": 22, "scale": 1.05,
	},
	"burst_turret": {
		"shots": 14.0, "speed": "burst", "weight": 4.2, "role": "shooter",
		"score": 28, "scale": 1.12,
	},
	"shield": {
		"shots": 12.0, "speed": "tank", "weight": 4.8, "role": "tank",
		"tank_scale": true, "score": 18, "scale": 1.05,
	},
	"splitter": {
		"shots": 11.0, "speed": "tank", "weight": 5.2, "role": "tank",
		"tank_scale": true, "score": 22, "scale": 1.15,
	},
	# S8 grower slime: HP == size. Cap = authored hp (base 200 = shots 40 × bolt 5;
	# wave hp_mult scales it to 250+), spawns at 12.5% of cap, swells/heals toward
	# the cap at ~29 HP/s. Slimes take 2× damage (each bolt carves 10).
	# effective shots ≈ 20 at full size.
	"grower": {
		"shots": 40.0, "speed": "blob", "weight": 3.2, "role": "tank",
		"score": 18, "scale": 0.9,
	},
	# S9 dive missile: UNKILLABLE — no hull, bullets pass through it.
	# Cruises down, waits a random beat, rotates toward the player, then
	# dashes at the locked point in a straight line and off the arena.
	# A hazard, not a target — dodge the dash. shots 0 → budget HP 0.
	"diver": {
		"shots": 0.0, "speed": "diver", "weight": 2.4, "role": "dart",
		"score": 18, "scale": 0.9,
	},
	# S9 kamikaze: killable stinger — 5-shot hull. Waits 1–3s, then runs
	# 3–5 randomized locked charges at the player. Shoot it down any time;
	# if it survives every charge it self-destructs with a blast slightly
	# bigger than itself that deals the same damage as a ram hit.
	"kamikaze": {
		"shots": 5.0, "speed": "kamikaze", "weight": 2.4, "role": "dart",
		"score": 16, "scale": 1.0,
	},
}

## Boss hull as base-shot multiples (before Easy-mode scale). +20% vs original.
const BOSS := {
	"overseer": {"shots": 91.0, "label": "OVERSEER"},   # 455 HP
	"warden": {"shots": 115.0, "label": "WARDEN"},      # 575
	"harbinger": {"shots": 134.0, "label": "HARBINGER"}, # 670
	"apex": {"shots": 168.0, "label": "APEX"},          # 840
	"nexus": {"shots": 202.0, "label": "NEXUS"},        # 1010 — S5 finale
	"tyrant": {"shots": 228.0, "label": "TYRANT"},      # 1140 — S6 true finale
	"tempest": {"shots": 236.0, "label": "TEMPEST"},    # 1180 — S7 ion storm
	"viscid": {"shots": 100.0, "label": "VISCID"}, # 500 — S8 finale; the chain (2 mediums + 4 smalls) multiplies the hull ~2.6×
	"sentinel": {"shots": 244.0, "label": "SENTINEL"},  # 1220 — S9 abyss dive-missile carrier
	"omega": {"shots": 160.0, "label": "OMEGA"},        # 800 core — parts are extra HP
}

## Suggested pressure bands (for authors / log warnings). Includes shooter weight.
const PRESSURE_BAND := {
	1: Vector2(6.6, 19.8),
	2: Vector2(11.0, 26.4),
	3: Vector2(15.4, 33.0),
	4: Vector2(19.8, 39.6),
	5: Vector2(28.0, 66.0),
	6: Vector2(32.0, 76.0),
	7: Vector2(30.0, 60.0),
	8: Vector2(37.4, 66.0),
	9: Vector2(41.0, 72.0),
	10: Vector2(45.0, 79.0),
}


static func has_kind(kind: String) -> bool:
	return KIND.has(kind)


static func has_boss(boss_id: String) -> bool:
	return BOSS.has(boss_id.to_lower())


## Sprite DISK key for a live kind or boss. Turrets / player skins stay on ShipSprites.
static func sprite_id(kind: String) -> String:
	if KIND.has(kind):
		return str(KIND[kind].get("sprite", kind))
	var bid := kind.to_lower()
	if BOSS.has(bid):
		return str(BOSS[bid].get("sprite", bid))
	return kind


static func kind_info(kind: String) -> Dictionary:
	if KIND.has(kind):
		return KIND[kind]
	push_error("WaveCatalog: unknown kind '%s'" % kind)
	return {}


static func shots_for(kind: String, sector: int = 1, hp_mult: float = 1.0) -> float:
	if not KIND.has(kind):
		push_error("WaveCatalog.shots_for: unknown kind '%s'" % kind)
		return 0.0
	var info: Dictionary = KIND[kind]
	var shots := float(info.get("shots", 2.0))
	# Unkillable hulls (diver shots = 0) stay 0 — do not floor to 0.5.
	if shots <= 0.0:
		return 0.0
	if bool(info.get("tank_scale", false)):
		shots += float(maxi(sector - 1, 0)) * 1.0
	return maxf(0.5, shots * hp_mult)


static func hp_for(kind: String, sector: int = 1, hp_mult: float = 1.0) -> float:
	return shots_for(kind, sector, hp_mult) * Balance.BASE_DAMAGE


static func boss_hp(boss_id: String) -> float:
	var id := boss_id.to_lower()
	if not BOSS.has(id):
		push_error("WaveCatalog.boss_hp: unknown boss '%s'" % boss_id)
		id = "overseer"
	return float(BOSS[id]["shots"]) * Balance.BASE_DAMAGE


static func boss_label(boss_id: String) -> String:
	var id := boss_id.to_lower()
	if not BOSS.has(id):
		push_error("WaveCatalog.boss_label: unknown boss '%s'" % boss_id)
		return boss_id.to_upper()
	return str(BOSS[id]["label"])


static func weight_for(kind: String) -> float:
	return float(kind_info(kind).get("weight", 1.0))


## Analyze a units array (patterns + pauses). Safe to call from anywhere.
static func summarize(units: Array) -> Dictionary:
	var enemies := 0
	var total_hp := 0.0
	var pressure := 0.0
	var by_kind: Dictionary = {}
	var pauses := 0.0
	for entry in units:
		if not entry is Dictionary:
			continue
		var d: Dictionary = entry
		if d.has("_pause"):
			pauses += float(d["_pause"])
			continue
		if not d.has("kind"):
			continue  # arena hazards (debris / black holes) — not enemies
		var kind := str(d.get("kind", "drone"))
		var hp := float(d.get("hp", hp_for(kind)))
		enemies += 1
		total_hp += hp
		pressure += weight_for(kind)
		by_kind[kind] = int(by_kind.get(kind, 0)) + 1
	var shots := total_hp / Balance.BASE_DAMAGE
	# Sequential focus-fire estimate (parallel kills are faster; this is a ceiling).
	var clear_s := total_hp / maxf(Balance.BASE_DAMAGE * Balance.BASE_FIRE_RATE * HIT_FACTOR, 1.0)
	return {
		"enemies": enemies,
		"total_hp": total_hp,
		"shots": shots,
		"pressure": pressure,
		"clear_s": clear_s,
		"pause_s": pauses,
		"by_kind": by_kind,
	}


static func format_summary(label: String, units: Array, sector: int = 1) -> String:
	var s: Dictionary = summarize(units)
	var kinds := ""
	var bk: Dictionary = s["by_kind"]
	var keys: Array = bk.keys()
	keys.sort()
	for k in keys:
		if kinds != "":
			kinds += " "
		kinds += "%s×%d" % [k, int(bk[k])]
	if kinds == "":
		kinds = "(empty)"
	var band_note := ""
	if PRESSURE_BAND.has(sector):
		var band: Vector2 = PRESSURE_BAND[sector]
		var p: float = float(s["pressure"])
		if p < band.x:
			band_note = " [light]"
		elif p > band.y:
			band_note = " [HEAVY]"
	return (
		"%s | n=%d | HP-shots=%.0f | pressure=%.1f | ~clear=%.1fs | pauses=%.1fs | %s%s"
		% [
			label,
			int(s["enemies"]),
			float(s["shots"]),
			float(s["pressure"]),
			float(s["clear_s"]),
			float(s["pause_s"]),
			kinds,
			band_note,
		]
	)

static func kit(sector: int) -> RefCounted:
	## Returns a SectorKit instance (typed as RefCounted to avoid circular parse deps).
	return load("res://scripts/systems/SectorKit.gd").new(sector) as RefCounted
