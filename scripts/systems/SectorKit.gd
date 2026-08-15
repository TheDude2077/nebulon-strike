extends RefCounted
class_name SectorKit

## Per-sector level authoring helper. HP and speeds come from WaveCatalog.
## Create via WaveCatalog.kit(sector) or SectorKit.new(sector).

const WC = preload("res://scripts/systems/WaveCatalog.gd")

var sector: int = 1
## Base fodder descent speed; roles multiply this.
var base_speed: float = 58.0
## Default spawn gap between non-pause units in a wave.
var gap: float = 0.30
var _speeds: Dictionary = {}


func _init(sector_n: int = 1) -> void:
	sector = maxi(sector_n, 1)
	# Gentle speed ramp across sectors (matches prior hand-tuned 58/60/62/64).
	# Hard cap at 68: later sectors add mechanics, never outpace the dodge window.
	base_speed = minf(56.0 + float(sector) * 2.0, 68.0)
	# Spawn gap floors at S5's value (0.19) — beyond that, density hurts readability.
	gap = maxf(0.19, 0.34 - float(sector) * 0.03)
	_rebuild_speeds()


func _rebuild_speeds() -> void:
	_speeds = {
		"fodder": base_speed,
		"fast": base_speed * 1.9,
		"mid": base_speed * 0.88,
		"spark": base_speed * 0.88,  # ion dart — faster weave (threat = bolt dodge)
		"gunner": base_speed * 0.55,
		"burst": base_speed * 0.48,
		"mine": base_speed * 0.42,  # slow homing mines from splitter
		"tank": base_speed * 0.40,
		"blob": base_speed * 0.36,  # grower slime — slow, threat = swelling
		"tesla": base_speed * 0.72,  # charge-and-lance tower — cruises in fast so
		# its first charge isn't a 6s+ wait; the threat is the lance, not the trip
		"diver": base_speed * 0.52,  # dive missile — slow approach to its high hold
		"kamikaze": base_speed * 0.6,  # kamikaze — homing dart (faster than mines)
	}


## Multiply all role speeds (OT creep, special set pieces).
func scale_speeds(mult: float) -> void:
	base_speed *= maxf(mult, 0.1)
	_rebuild_speeds()


func speed_of(kind: String) -> float:
	var role := str(WC.kind_info(kind).get("speed", "fodder"))
	return float(_speeds.get(role, base_speed))


func hp_of(kind: String, hp_mult: float = 1.0) -> float:
	return WC.hp_for(kind, sector, hp_mult)


func shots_of(kind: String, hp_mult: float = 1.0) -> float:
	return WC.shots_for(kind, sector, hp_mult)


# ── Unit / pattern builders (HP + speed filled automatically) ───────────────

func unit(kind: String, x: float, hp_mult: float = 1.0, y: float = 0.0) -> Dictionary:
	return {
		"kind": kind,
		"hp": hp_of(kind, hp_mult),
		"speed": speed_of(kind),
		"x": clampf(x, Playfield.LANE_MIN, Playfield.LANE_MAX),
		"y": y,
	}


## Alias for a single placed enemy.
func at(kind: String, x: float, hp_mult: float = 1.0) -> Array:
	return [unit(kind, x, hp_mult)]


func pause(seconds: float) -> Array:
	return [{"_pause": maxf(0.05, seconds)}]


func after_fast() -> Array:
	return pause(2.2)


func after_fodder() -> Array:
	return pause(2.8)


func after_mid() -> Array:
	return pause(3.2)


func after_shooter() -> Array:
	return pause(1.5)


func before_tank() -> Array:
	return pause(2.5)


func after_tank() -> Array:
	return pause(5.5)


func wall(kind: String, count: int, hp_mult: float = 1.0) -> Array:
	count = maxi(count, 1)
	var out: Array = []
	for i in count:
		var t := 0.0 if count == 1 else float(i) / float(count - 1)
		var x := lerpf(Playfield.LANE_MIN, Playfield.LANE_MAX, t)
		out.append(unit(kind, x, hp_mult))
	return out


func flank(kind: String, count: int, hp_mult: float = 1.0) -> Array:
	count = maxi(count, 1)
	var out: Array = []
	var pair_n := ceili(count / 2.0)
	for i in count:
		var side := -1.0 if i % 2 == 0 else 1.0
		var pair_i := i / 2
		var depth := 0.0 if pair_n <= 1 else float(pair_i) / float(pair_n - 1)
		var x := side * lerpf(Playfield.LANE_MAX, 70.0, depth)
		out.append(unit(kind, x, hp_mult))
	return out


## `pair_count` mirrored pairs (unit count = 2 * pair_count).
func pairs(kind: String, pair_count: int = 1, hp_mult: float = 1.0) -> Array:
	pair_count = maxi(pair_count, 1)
	var out: Array = []
	for i in pair_count:
		var t := 0.0 if pair_count == 1 else float(i) / float(pair_count - 1)
		var dist := 160.0 if pair_count == 1 else lerpf(120.0, 230.0, t)
		out.append(unit(kind, -dist, hp_mult))
		out.append(unit(kind, dist, hp_mult))
	return out


func v_form(kind: String, count: int, hp_mult: float = 1.0) -> Array:
	count = maxi(count, 1)
	var out: Array = []
	if count == 1:
		out.append(unit(kind, 0.0, hp_mult))
		return out
	var has_tip := count % 2 == 1
	var wing_pairs := count / 2
	if has_tip:
		out.append(unit(kind, 0.0, hp_mult))
	for w in wing_pairs:
		var t := float(w + 1) / float(wing_pairs)
		var dist := lerpf(55.0, 200.0, t)
		out.append(unit(kind, -dist, hp_mult))
		out.append(unit(kind, dist, hp_mult))
	return out


func column(kind: String, count: int, x: float, hp_mult: float = 1.0) -> Array:
	count = maxi(count, 1)
	var out: Array = []
	for _i in count:
		out.append(unit(kind, x, hp_mult))
	return out


## Mirrored columns at ±x_offset. Rows stack above the spawn line with
## `row_gap` vertical spacing so same-column enemies don't overlap while
## descending (e.g. tesla towers in one column).
func dual_column(kind: String, rows: int, x_offset: float, hp_mult: float = 1.0, row_gap: float = 110.0) -> Array:
	rows = maxi(rows, 1)
	var out: Array = []
	for i in rows:
		var y := -float(i) * row_gap
		out.append(unit(kind, -x_offset, hp_mult, y))
		out.append(unit(kind, x_offset, hp_mult, y))
	return out


func sweep(kind: String, count: int, hp_mult: float = 1.0, reverse: bool = false) -> Array:
	count = maxi(count, 1)
	var out: Array = []
	for i in count:
		var t := 0.0 if count == 1 else float(i) / float(count - 1)
		if reverse:
			t = 1.0 - t
		var x := lerpf(Playfield.LANE_MIN, Playfield.LANE_MAX, t)
		out.append(unit(kind, x, hp_mult))
	return out


## Fodder wall with 1–2 shooters slotted into the center (symmetric).
## Phase 3.2: mix bolt pressure into dense lines without a full shooter wave.
func wall_mix(kind: String, count: int, shooter: String, shooter_n: int = 2, hp_mult: float = 1.0) -> Array:
	count = maxi(count, 1)
	shooter_n = clampi(shooter_n, 0, count)
	var out: Array = []
	# Indices that become shooters: center-biased
	var shoot_idx: Dictionary = {}
	if shooter_n == 1:
		shoot_idx[count / 2] = true
	elif shooter_n >= 2:
		var a := maxi(count / 2 - 1, 0)
		var b := mini(count / 2 + 1, count - 1)
		if a == b and count > 1:
			b = mini(a + 1, count - 1)
		shoot_idx[a] = true
		shoot_idx[b] = true
		# fill remaining evenly if shooter_n > 2
		var extra := shooter_n - 2
		var step := maxi(count / (extra + 1), 1)
		var i := 0
		while extra > 0 and i < count:
			if not shoot_idx.has(i):
				shoot_idx[i] = true
				extra -= 1
			i += step
	for i in count:
		var t := 0.0 if count == 1 else float(i) / float(count - 1)
		var x := lerpf(Playfield.LANE_MIN, Playfield.LANE_MAX, t)
		var knd := shooter if shoot_idx.has(i) else kind
		out.append(unit(knd, x, hp_mult))
	return out


## V formation of fodder with a single shooter at the tip (reads as “leader”).
func v_with_leader(kind: String, count: int, leader: String = "gunner", hp_mult: float = 1.0) -> Array:
	# count is total units including the tip leader.
	count = maxi(count, 1)
	var out: Array = []
	out.append(unit(leader, 0.0, hp_mult))
	if count == 1:
		return out
	var remaining := count - 1
	var wing_pairs := remaining / 2
	for w in wing_pairs:
		var t := float(w + 1) / float(maxi(wing_pairs, 1))
		var dist := lerpf(55.0, 200.0, t)
		out.append(unit(kind, -dist, hp_mult))
		out.append(unit(kind, dist, hp_mult))
	# Even totals leave one leftover wing (a true V cannot be even + symmetric).
	if remaining % 2 == 1:
		out.append(unit(kind, 200.0, hp_mult))
	return out


## Symmetric flank pair of shooters (dual-column gunners / burst set piece).
func shooter_flank(kind: String = "gunner", dist: float = 150.0, hp_mult: float = 1.0) -> Array:
	return [unit(kind, -dist, hp_mult), unit(kind, dist, hp_mult)]


# ── Arena hazards (not enemies — no HP, no kills, no wave registration) ──────

## Drifting wreckage: contact damage, weave around it. Spawns at SPAWN_Y.
func debris(x: float, speed: float = 90.0, size: float = 1.0) -> Array:
	return [{"hazard": "debris", "x": x, "speed": speed, "size": size}]


## Stationary pull zone: drags the player toward its center while overlapping.
func blackhole(x: float, y: float = 40.0, radius: float = 130.0, strength: float = 360.0) -> Array:
	return [{"hazard": "blackhole", "x": x, "y": y, "radius": radius, "strength": strength}]


## Wandering pull zone: drifts with `drift_speed` and mirrors off the walls,
## so the pull region itself moves (a black hole you must track, not park on).
## `cap` = fraction of ship speed at equilibrium (S9 abyss rifts use 0.92 —
## heavy drag, still escapable).
func gravity_rift(x: float, y: float = -60.0, radius: float = 150.0, strength: float = 320.0,
		drift_speed: float = 55.0, cap: float = 0.92) -> Array:
	return [{
		"hazard": "gravity_rift", "x": x, "y": y,
		"radius": radius, "strength": strength, "drift": drift_speed, "cap": cap,
	}]


## Persistent drifting pull zone for the whole sector (cleared before boss).
func persistent_rift(x: float = 0.0, y: float = -80.0, radius: float = 170.0, strength: float = 260.0,
		drift_speed: float = 42.0, label: String = "GRAVITY RIFT") -> Dictionary:
	return {
		"type": "persistent_hazard",
		"label": label,
		"hazard": "gravity_rift",
		"x": x,
		"y": y,
		"radius": radius,
		"strength": strength,
		"drift": drift_speed,
		"persistent": true,
	}


# ── Persistent arena steps (live for the whole sector, cleared before boss) ──

## One big centered pull that persists through every wave of the sector.
## The pull is capped (ArenaHazard.PULL_CAP_FRAC) to a fraction of the ship's
## own speed, so slow ships are dragged but can always escape.
func persistent_blackhole(x: float = 0.0, y: float = 60.0, radius: float = 240.0, strength: float = 200.0,
		label: String = "BLACK HOLE") -> Dictionary:
	return {
		"type": "persistent_hazard",
		"label": label,
		"hazard": "blackhole",
		"x": x,
		"y": y,
		"radius": radius,
		"strength": strength,
		"persistent": true,
	}


## Ambient debris rain: random rock on a random lane, cadence ~interval seconds,
## for the whole sector. Cleared before the boss. Spawner also caps live rocks
## (see ArenaHazard.DEBRIS_MAX_ON_SCREEN).
func debris_field(interval: float = 2.1, label: String = "DEBRIS FIELD") -> Dictionary:
	return {
		"type": "persistent_hazard",
		"label": label,
		"hazard": "debris_field",
		"interval": interval,
		"persistent": true,
	}


## One-shot Apex laser strike: charge-telegraph that tracks the player, then a
## locked vertical beam. Author once per wave (Sector 4 finale waves).
func apex_laser() -> Array:
	return [{"hazard": "apex_laser"}]


# ── Step dictionaries ───────────────────────────────────────────────────────

func intro(title: String, delay: float = 1.1) -> Dictionary:
	return {"type": "intro", "label": title, "delay": delay}


func delay_step(label: String, delay: float = 1.0) -> Dictionary:
	return {"type": "delay", "label": label, "delay": delay}


func wave(label: String, units: Array, spawn_gap: float = -1.0) -> Dictionary:
	var g := gap if spawn_gap < 0.0 else spawn_gap
	if WC.log_budgets:
		print("[WaveBudget] S%d %s" % [sector, WC.format_summary(label, units, sector)])
	return {"type": "wave", "label": label, "gap": g, "units": units}


## Random upgrade trio: one damage pick, one utility pick, one random fill.
## Never duplicates; the fill may be the other damage/utility or REACH.
static func random_portal_trio() -> Array:
	var damage_pool := ["damage", "fire_rate"]
	var utility_pool := ["health", "speed", "range"]
	var dmg: String = damage_pool.pick_random()
	var util: String = utility_pool.pick_random()
	var rest: Array = []
	for t in ["damage", "fire_rate", "health", "speed", "range"]:
		if t != dmg and t != util:
			rest.append(t)
	var trio := [dmg, util, rest.pick_random()]
	trio.shuffle()
	return trio

func portal() -> Dictionary:
	var trio := random_portal_trio()
	return {
		"type": "portal",
		"label": "CHOOSE UPGRADE",
		"left": trio[0],
		"center": trio[1],
		"right": trio[2],
	}


func boss(boss_id: String, delay_label: String = "") -> Array:
	var id := boss_id.to_lower()
	var bname := WC.boss_label(id)
	var warn := delay_label if delay_label != "" else "WARNING — %s" % bname
	return [
		{"type": "delay", "label": warn, "delay": 1.3},
		{
			"type": "boss",
			"label": "BOSS — %s" % bname,
			"hp": WC.boss_hp(id),
			"name": bname,
		},
	]


func log_sector(steps: Array) -> void:
	if not WC.log_budgets:
		return
	var waves := 0
	var total_e := 0
	var total_shots := 0.0
	var total_p := 0.0
	for step in steps:
		if not step is Dictionary:
			continue
		var d: Dictionary = step
		if str(d.get("type", "")) != "wave":
			continue
		waves += 1
		var s: Dictionary = WC.summarize(d.get("units", []))
		total_e += int(s["enemies"])
		total_shots += float(s["shots"])
		total_p += float(s["pressure"])
	print(
		"[WaveBudget] S%d TOTAL waves=%d enemies=%d HP-shots=%.0f pressure=%.1f (base DPS≈%.1f)"
		% [sector, waves, total_e, total_shots, total_p,
			Balance.BASE_DAMAGE * Balance.BASE_FIRE_RATE * WC.HIT_FACTOR]
	)
