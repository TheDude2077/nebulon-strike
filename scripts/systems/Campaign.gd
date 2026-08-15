extends RefCounted
class_name Campaign

## Authored campaign data. LevelRunner is the step machine; this file only
## builds step arrays from WaveCatalog.kit(N).

const WaveCatalog = preload("res://scripts/systems/WaveCatalog.gd")


static func steps_for(sector_id: String) -> Array:
	match sector_id:
		"sector_2":
			return build_level_02()
		"sector_3":
			return build_level_03()
		"sector_4":
			return build_level_04()
		"sector_5":
			return build_level_05()
		"sector_6":
			return build_level_06()
		"sector_7":
			return build_level_07()
		"sector_8":
			return build_level_08()
		"sector_9":
			return build_level_09()
		"sector_10":
			return build_level_10()
		"overtime":
			return build_overtime()
		_:
			return build_level_01()


static func build_level_01() -> Array:
	# 3.2: S1 stays light — pure fodder first, then 1–2 intro gunners only.
	var k = WaveCatalog.kit(1)
	var steps: Array = [
		k.intro("SECTOR 1 — THE APPROACH\nLearn the lane"),

		k.wave("WAVE 1",
			k.wall("drone", 6)),

		k.portal(),
		
		k.wave("WAVE 2",
			k.sweep("fast", 5)
			+ k.after_fast()
			# Intro gunners: bolt-dodge lesson without packing the field
			+ k.shooter_flank("gunner", 150.0)
			+ k.after_shooter()
			+ k.wall("drone", 5)
			+ k.after_fodder()
			+ k.dual_column("drone", 2, 90.0)),

		k.portal(),

		k.wave("WAVE 3",
			k.flank("fast", 4)
			+ k.after_fast()
			+ k.v_form("zigzag", 5)
			+ k.after_mid()
			+ k.wall("drone", 5)),

		k.portal(),

		k.wave("WAVE 4",
			k.flank("fast", 5)
			+ k.after_fast()
			+ k.wall("drone", 6)
			+ k.before_tank()
			+ k.at("shield", 0.0)
			+ k.after_tank()
			+ k.sweep("zigzag", 4)),
	]
	steps.append_array(k.boss("overseer"))
	k.log_sector(steps)
	return steps

static func build_level_02() -> Array:
	# 3.2: denser shooters mixed into walls / V-leads; still room to dodge.
	var k = WaveCatalog.kit(2)
	var steps: Array = [
		k.intro("SECTOR 2 — DEEP GRID\nArmor & shields"),

		k.wave("WAVE 1",
			k.wall_mix("drone", 6, "gunner", 2)
			+ k.after_shooter()
			+ k.before_tank()
			+ k.pairs("shield", 1)),

		k.portal(),

		k.wave("WAVE 2",
			k.sweep("fast", 5)
			+ k.after_fast()
			+ k.v_with_leader("drone", 5, "gunner")
			+ k.after_shooter()
			+ k.wall("drone", 5)
			+ k.before_tank()
			+ k.wall("shield", 2, 0.9)
			+ k.after_tank()
			+ k.flank("fast", 4)),

		k.portal(),

		k.wave("WAVE 3",
			k.dual_column("drone", 3, 110.0)
			+ k.after_fodder()
			+ k.at("burst_turret", 0.0)
			+ k.after_shooter()
			+ k.sweep("zigzag", 5)
			+ k.before_tank()
			+ k.pairs("shield", 1)),

		k.portal(),

		k.wave("WAVE 4",
			k.flank("fast", 5)
			+ k.before_tank()
			+ k.pairs("shield", 1)
			+ k.after_tank()
			+ k.wall_mix("drone", 6, "gunner", 2)
			+ k.after_shooter()),

		k.portal(),

		k.wave("WAVE 5",
			k.wall("drone", 6)
			+ k.before_tank()
			+ k.v_form("shield", 3, 0.9)
			+ k.after_tank()
			+ k.pairs("gunner", 1)
			+ k.after_shooter()
			+ k.shooter_flank("burst_turret", 100.0)
			+ k.after_shooter()
			+ k.sweep("zigzag", 4)
			+ k.after_mid()
			+ k.flank("fast", 4)),
	]
	steps.append_array(k.boss("warden"))
	k.log_sector(steps)
	return steps

static func build_level_03() -> Array:
	# 3.2: shooters inside walls + V-leads; mines from splitters matter more.
	var k = WaveCatalog.kit(3)
	var steps: Array = [
		k.intro("SECTOR 3 — ASTEROID BELT\nZigzag & mines"),

		# Ambient wreckage rain per wave — random rock, random lane. Spawns as
		# the first unit of each wave so it starts with the fighting, and is
		# swept on wave clear so powerup picks stay clean.
		k.wave("WAVE 1",
			[k.debris_field(2.1)] + k.flank("fast", 5)
			+ k.after_fast()
			+ k.v_with_leader("zigzag", 5, "gunner")
			+ k.after_shooter()
			+ k.wall_mix("drone", 6, "gunner", 2)),

		k.portal(),

		k.wave("WAVE 2",
			[k.debris_field(2.1)] + k.pairs("shield", 1)
			+ k.after_tank()
			+ k.wall("drone", 6)
			+ k.after_fodder()
			+ k.shooter_flank("burst_turret", 90.0)
			+ k.after_shooter()
			+ k.sweep("fast", 5)),

		k.portal(),

		k.wave("WAVE 3",
			[k.debris_field(2.1)] + k.flank("fast", 5)
			+ k.before_tank()
			+ k.pairs("shield", 1)
			+ k.after_tank()
			+ k.v_form("zigzag", 5)
			+ k.after_mid()
			+ k.wall_mix("drone", 6, "gunner", 2)
			+ k.after_shooter()
			+ k.dual_column("drone", 2, 120.0)),

		k.portal(),

		k.wave("WAVE 4",
			[k.debris_field(2.1)] + k.sweep("zigzag", 6)
			+ k.v_form("zigzag", 5)
			+ k.after_mid()
			+ k.wall_mix("drone", 6, "burst_turret", 1)
			+ k.after_shooter()
			+ k.pairs("gunner", 1)),

		k.portal(),

		k.wave("WAVE 5",
			[k.debris_field(2.1)] + k.flank("fast", 6)
			+ k.dual_column("zigzag", 2, 100.0)
			+ k.after_mid()
			+ k.v_with_leader("zigzag", 5, "burst_turret")
			+ k.after_shooter()
			+ k.wall("drone", 6)
			+ k.before_tank()
			+ k.at("shield", 0.0, 1.1)),
	]
	steps.append_array(k.boss("harbinger"))
	k.log_sector(steps)
	return steps

static func build_level_04() -> Array:
	# 3.2: high shooter density mixed into packs; dual-column gunners + mine fields.
	var k = WaveCatalog.kit(4)
	var steps: Array = [
		k.intro("SECTOR 4 — CORE BREACH\nFull pressure"),

		k.wave("WAVE 1",
			k.flank("fast", 5)
			+ k.after_fast()
			+ k.wall_mix("drone", 6, "gunner", 2)
			+ k.after_shooter()
			+ k.before_tank()
			+ k.pairs("shield", 1, 0.9)
			+ k.after_tank()
			+ k.v_with_leader("zigzag", 5, "gunner")),

		k.portal(),

		k.wave("WAVE 2",
			k.pairs("gunner", 1)
			+ k.after_shooter()
			+ k.wall("drone", 6)
			+ k.after_fodder()
			+ k.apex_laser()
			+ k.at("burst_turret", -110.0) + k.at("burst_turret", 0.0) + k.at("burst_turret", 110.0)
			+ k.after_shooter()
			+ k.sweep("fast", 5)
			+ k.after_fast()
			+ k.dual_column("drone", 3, 130.0)),

		k.portal(),

		k.wave("WAVE 3",
			k.flank("fast", 6)
			+ k.after_fast()
			+ k.v_form("zigzag", 5)
			+ k.before_tank()
			+ k.pairs("shield", 1, 0.95)
			+ k.after_tank()
			+ k.apex_laser()
			+ k.wall_mix("drone", 6, "gunner", 2)
			+ k.after_shooter()
			+ k.pairs("gunner", 1)),

		k.portal(),

		k.wave("WAVE 4",
			k.sweep("fast", 6)
			+ k.before_tank()
			+ k.dual_column("shield", 2, 100.0, 0.85)
			+ k.after_tank()
			+ k.apex_laser()
			+ k.wall_mix("drone", 6, "burst_turret", 2)
			+ k.after_shooter()
			+ k.v_form("zigzag", 5)),

		k.portal(),

		k.wave("WAVE 5",
			k.flank("fast", 6)
			+ k.before_tank()
			+ k.wall("shield", 3, 0.85)
			+ k.after_tank()
			+ k.apex_laser()
			+ k.pairs("gunner", 1)
			+ k.after_shooter()
			+ k.wall_mix("drone", 6, "gunner", 2)
			+ k.after_shooter()
			+ k.sweep("zigzag", 5)),

		k.wave("WAVE 6",
			k.v_form("shield", 3, 0.9)
			+ k.after_tank()
			+ k.dual_column("zigzag", 2, 110.0)
			+ k.after_mid()
			+ k.apex_laser()
			+ k.wall_mix("drone", 7, "burst_turret", 2)
			+ k.after_shooter()
			+ k.sweep("zigzag", 5)
			+ k.after_mid()
			+ k.flank("fast", 5)
			+ k.after_fast()
			+ k.shooter_flank("gunner", 130.0)),
	]
	steps.append_array(k.boss("apex"))
	k.log_sector(steps)
	return steps

static func build_level_05() -> Array:
	# Sector 5 — Singularity: THE minefield. Splitters appear on every wave
	# (first taught as a single carrier in W1), mixed with turrets + walls.
	var k = WaveCatalog.kit(5)
	var steps: Array = [
		k.intro("SECTOR 5 — SINGULARITY\nThe minefield"),

		k.wave("WAVE 1",
			k.wall_mix("drone", 7, "gunner", 2)
			+ k.after_shooter()
			+ k.sweep("fast", 6)
			+ k.after_fast()
			+ k.before_tank()
			+ k.at("splitter", 0.0)
			+ k.after_tank()
			+ k.v_with_leader("zigzag", 5, "gunner")),

		k.portal(),

		k.wave("WAVE 2",
			k.pairs("splitter", 1, 1.05)
			+ k.after_tank()
			+ k.wall_mix("drone", 7, "burst_turret", 2)
			+ k.after_shooter()
			+ k.flank("fast", 6)
			+ k.before_tank()
			+ k.pairs("shield", 1)),

		k.portal(),

		k.wave("WAVE 3",
			k.sweep("zigzag", 6)
			+ k.after_mid()
			+ k.shooter_flank("gunner", 140.0)
			+ k.after_shooter()
			+ k.wall("drone", 7)
			+ k.before_tank()
			+ k.pairs("splitter", 1, 1.1)
			+ k.after_tank()
			+ k.at("burst_turret", -100.0) + k.at("burst_turret", 0.0) + k.at("burst_turret", 100.0)),

		k.portal(),

		k.wave("WAVE 4",
			k.flank("fast", 6)
			+ k.before_tank()
			+ k.v_form("shield", 3, 0.9)
			+ k.after_tank()
			+ k.wall_mix("drone", 7, "gunner", 2)
			+ k.after_shooter()
			+ k.pairs("splitter", 1, 1.1)
			+ k.after_tank()
			+ k.v_with_leader("zigzag", 5, "burst_turret")),

		k.portal(),

		k.wave("WAVE 5",
			k.dual_column("drone", 3, 120.0)
			+ k.after_fodder()
			+ k.shooter_flank("burst_turret", 110.0)
			+ k.after_shooter()
			+ k.pairs("splitter", 1, 1.15)
			+ k.after_tank()
			+ k.wall("shield", 3, 0.9)
			+ k.after_tank()
			+ k.sweep("fast", 6)
			+ k.after_fast()
			+ k.wall_mix("drone", 6, "gunner", 2)),

		k.wave("WAVE 6",
			k.v_form("shield", 3, 0.95)
			+ k.after_tank()
			+ k.pairs("splitter", 1, 1.15)
			+ k.after_tank()
			+ k.wall_mix("drone", 7, "burst_turret", 2)
			+ k.after_shooter()
			+ k.sweep("zigzag", 6)
			+ k.after_mid()
			+ k.flank("fast", 6)
			+ k.after_fast()
			+ k.shooter_flank("gunner", 130.0)
			+ k.after_shooter()
			+ k.at("burst_turret", 0.0)),
	]
	steps.append_array(k.boss("nexus"))
	k.log_sector(steps)
	return steps

static func build_level_06() -> Array:
	# Sector 6 — The Throne: stress test of every pattern, denser shooters,
	# faster gap, heavier tanks (shield 17 shots). True finale → TYRANT.
	var k = WaveCatalog.kit(6)
	var steps: Array = [
		k.intro("SECTOR 6 — BLACK HOLE\nEverything, at once"),

		# One big persistent drain, dead center — every wave fights the pull.
		# Pull is capped at 55% of the ship's own speed (ArenaHazard cap), so
		# it slows any ship to ~slow speed but can never pin it: a 260 px/s
		# ship escapes in ~1.5s, a maxed raider only ~35% faster.
		k.persistent_blackhole(0.0, 60.0, 240.0, 600.0),

		k.wave("WAVE 1",
			k.wall_mix("drone", 8, "gunner", 4)
			+ k.after_shooter()
			+ k.sweep("fast", 6)
			+ k.after_fast()
			+ k.v_with_leader("zigzag", 6, "gunner")),

		k.portal(),

		k.wave("WAVE 2",
			k.pairs("splitter", 1, 1.05)
			+ k.after_tank()
			+ k.wall_mix("drone", 8, "burst_turret", 3)
			+ k.after_shooter()
			+ k.flank("fast", 6)
			+ k.before_tank()
			+ k.at("shield", 0.0)),

		k.portal(),

		k.wave("WAVE 3",
			k.sweep("zigzag", 8)
			+ k.after_mid()
			+ k.shooter_flank("gunner", 150.0)
			+ k.at("gunner", 0.0)
			+ k.after_shooter()
			+ k.wall("drone", 8)
			+ k.before_tank()
			+ k.pairs("splitter", 1, 1.1)
			+ k.after_tank()
			+ k.at("burst_turret", -100.0) + k.at("burst_turret", 0.0) + k.at("burst_turret", 100.0)),

		k.portal(),

		k.wave("WAVE 4",
			k.flank("fast", 7)
			+ k.after_fast()
			+ k.v_form("shield", 3, 0.9)
			+ k.after_tank()
			+ k.wall_mix("drone", 8, "gunner", 3)
			+ k.after_shooter()
			+ k.sweep("zigzag", 6)),

		k.portal(),

		k.wave("WAVE 5",
			k.dual_column("drone", 4, 120.0)
			+ k.after_fodder()
			+ k.shooter_flank("burst_turret", 110.0)
			+ k.after_shooter()
			+ k.pairs("splitter", 1, 1.15)
			+ k.after_tank()
			+ k.wall("shield", 3, 0.9)
			+ k.after_tank()
			+ k.sweep("fast", 7)
			+ k.after_fast()
			+ k.wall_mix("drone", 6, "gunner", 3)),

		k.wave("WAVE 6",
			k.v_form("shield", 3, 0.95)
			+ k.after_tank()
			+ k.pairs("splitter", 1, 1.15)
			+ k.after_tank()
			+ k.wall_mix("drone", 7, "burst_turret", 4)
			+ k.after_shooter()
			+ k.sweep("zigzag", 8)
			+ k.after_mid()
			+ k.flank("fast", 7)
			+ k.after_fast()
			+ k.shooter_flank("gunner", 130.0)
			+ k.after_shooter()
			+ k.at("burst_turret", 0.0)),
	]
	steps.append_array(k.boss("tyrant"))
	k.log_sector(steps)
	return steps

static func build_level_07() -> Array:
	# Sector 7 — Ion Storm: new identity kinds (spark crackle darts + tesla
	# lance towers), no new hazard — the electric bolts ARE the hazard.
	# Boss TEMPEST: cone fan / lightning beam / ram rotation.
	var k = WaveCatalog.kit(7)
	var steps: Array = [
		k.intro("SECTOR 7 — ION STORM\nThe field is live"),

		# Teaching wave: spark sweeps first, tesla pairs teach the lance telegraph.
		k.wave("WAVE 1",
			k.wall("drone", 6)
			+ k.after_fodder()
			+ k.sweep("spark", 6)
			+ k.after_fast()
			+ k.pairs("tesla", 1)
			+ k.after_shooter()
			+ k.wall("drone", 4)
			+ k.after_fodder()
			+ k.v_form("zigzag", 5)),

		k.portal(),

		k.wave("WAVE 2",
			k.wall_mix("drone", 8, "gunner", 3)
			+ k.after_shooter()
			+ k.sweep("spark", 8)
			+ k.after_fast()
			+ k.dual_column("tesla", 2, 130.0)
			+ k.after_shooter()
			+ k.flank("fast", 5)),

		k.portal(),

		k.wave("WAVE 3",
			k.sweep("zigzag", 7)
			+ k.after_mid()
			+ k.pairs("tesla", 1, 1.05)
			+ k.after_tank()
			+ k.wall_mix("drone", 7, "burst_turret", 3)
			+ k.after_shooter()
			+ k.sweep("spark", 5)),

		k.portal(),

		k.wave("WAVE 4",
			k.v_with_leader("spark", 6, "gunner")
			+ k.after_shooter()
			+ k.shooter_flank("tesla", 140.0)
			+ k.after_tank()
			+ k.wall("drone", 8)
			+ k.after_fodder()
			+ k.sweep("spark", 6)),

		k.portal(),

		k.wave("WAVE 5",
			k.wall_mix("drone", 7, "tesla", 3)
			+ k.after_shooter()
			+ k.sweep("zigzag", 6)
			+ k.after_mid()
			+ k.pairs("tesla", 1, 1.1)
			+ k.after_tank()
			+ k.v_form("spark", 7)),

		k.wave("WAVE 6",
			k.v_form("shield", 3, 0.9)
			+ k.after_tank()
			+ k.wall_mix("drone", 8, "burst_turret", 4)
			+ k.after_shooter()
			+ k.sweep("spark", 8)
			+ k.after_fast()
			+ k.pairs("tesla", 1, 1.15)),
	]
	steps.append_array(k.boss("tempest"))
	k.log_sector(steps)
	return steps

static func build_level_08() -> Array:
	# Sector 8 — The Slime Pit: grower blobs are the whole point. Every wave is
	# built around them: cheap fodder OPENs as buffer so nothing focus-able
	# leads (turrets/growers that reward early focus-fire are never first),
	# burst-turrets arrive mid-wave after the buffer and keep targeting you,
	# sparks sweep through trying to slip past, and the growers close the wave
	# as swell-as-you-watch soft walls. Grower is the focus-fire target: 200-HP
	# cap (hp_mult scales it to 250+ late), ~29 HP/s heal, and slimes take 2×
	# damage so focused fire chews a wall in ~3s — but look away and it regrows
	# in ~3.5s while you dodge
	# the turret bolts; no gunners/teslas/splitters here — the triad IS the sector.
	# Boss VISCID: split chain 1→2→4 — big queen rings/aimed, mediums dash,
	# smalls swarm.
	var k = WaveCatalog.kit(8)
	var steps: Array = [
		k.intro("SECTOR 8 — THE SLIME PIT\nThe floor is alive"),

		# Teaching wave: drone buffer first, then turrets + sparks, growers cap.
		k.wave("WAVE 1",
			k.wall("drone", 6)
			+ k.after_fodder()
			+ k.shooter_flank("burst_turret", 160.0)
			+ k.after_shooter()
			+ k.sweep("spark", 6)
			+ k.after_fast()
			+ k.pairs("grower", 1)
			+ k.after_tank()
			+ k.wall_mix("drone", 6, "burst_turret", 2)
			+ k.after_shooter()
			+ k.sweep("spark", 4)),

		k.portal(),

		k.wave("WAVE 2",
			k.v_form("zigzag", 7)
			+ k.after_mid()
			+ k.wall_mix("drone", 8, "burst_turret", 3)
			+ k.after_shooter()
			+ k.sweep("spark", 6)
			+ k.after_fast()
			+ k.wall("grower", 3)
			+ k.after_tank()
			+ k.sweep("spark", 4)),

		k.portal(),

		k.wave("WAVE 3",
			k.sweep("drone", 6)
			+ k.after_fodder()
			+ k.wall_mix("drone", 6, "burst_turret", 2)
			+ k.after_shooter()
			+ k.sweep("spark", 7)
			+ k.after_fast()
			+ k.shooter_flank("burst_turret", 160.0)
			+ k.after_shooter()
			+ k.pairs("grower", 2, 1.1)
			+ k.after_tank()
			+ k.v_form("zigzag", 5)),

		k.portal(),

		k.wave("WAVE 4",
			k.v_form("zigzag", 8)
			+ k.after_mid()
			+ k.sweep("spark", 7)
			+ k.after_fast()
			+ k.wall_mix("drone", 6, "burst_turret", 2)
			+ k.after_shooter()
			+ k.wall("burst_turret", 3)
			+ k.after_shooter()
			+ k.pairs("grower", 2, 1.15)
			+ k.after_tank()
			+ k.sweep("spark", 5)),

		k.portal(),

		k.wave("WAVE 5",
			k.sweep("drone", 6)
			+ k.after_fodder()
			+ k.wall_mix("drone", 8, "burst_turret", 3)
			+ k.after_shooter()
			+ k.v_with_leader("spark", 8, "burst_turret")
			+ k.after_shooter()
			+ k.pairs("grower", 2, 1.2)
			+ k.after_tank()
			+ k.pairs("grower", 1, 1.2)
			+ k.after_tank()
			+ k.sweep("spark", 5)),

		k.wave("WAVE 6",
			k.v_form("drone", 7)
			+ k.after_fodder()
			+ k.sweep("spark", 6)
			+ k.after_fast()
			+ k.wall_mix("drone", 6, "burst_turret", 2)
			+ k.after_shooter()
			+ k.v_with_leader("spark", 6, "burst_turret")
			+ k.after_shooter()
			+ k.pairs("grower", 2, 1.25)
			+ k.after_tank()
			+ k.shooter_flank("burst_turret", 140.0)
			+ k.after_shooter()
			+ k.pairs("grower", 1, 1.25)),
	]
	steps.append_array(k.boss("viscid"))
	k.log_sector(steps)
	return steps

static func build_level_09() -> Array:
	# Sector 9 — The Abyss: dive missiles (diver) are unkillable — they wait
	# a random beat, rotate toward the player, then dash at the locked point
	# in a straight line and off the arena; kamikazes are killable stingers
	# that self-destruct after their last charge. Wandering gravity rifts add
	# pull on top of the read-the-telegraph pressure.
	# Boss SENTINEL: hovers HIGH, moves AWAY from the player, and volleys the
	# same dive missiles it fields below.
	var k = WaveCatalog.kit(9)
	var steps: Array = [
		k.intro("SECTOR 9 — THE ABYSS\nWatch the locks"),

		# Teaching wave: one diver at a time, then with classic pressure so the
		# telegraph — hold, jitter, plunge — is readable before the swarm.
		k.wave("WAVE 1",
			k.sweep("diver", 5)
			+ k.after_fast()
			+ k.wall_mix("drone", 10, "gunner", 3)
			+ k.after_shooter()
			+ k.flank("fast", 5)
			+ k.after_fast()
			+ k.at("diver", 0.0)
			+ k.after_fast()
			+ k.pairs("kamikaze", 1)),

		k.portal(),

		k.wave("WAVE 2",
			k.sweep("diver", 4)
			+ k.after_fast()
			+ k.sweep("kamikaze", 4)
			+ k.after_fast()
			+ k.wall_mix("drone", 8, "burst_turret", 2)
			+ k.after_shooter()
			+ k.v_form("diver", 5) + k.after_fast()
			+ k.flank("diver", 4)),

		k.portal(),

		k.wave("WAVE 3",
			k.gravity_rift(0.0, -80.0, 150.0, 1000.0)
			+ k.wall_mix("drone", 7, "gunner", 3)
			+ k.after_shooter()
			+ k.sweep("kamikaze", 4)
			+ k.after_fast()
			+ k.shooter_flank("burst_turret", 150.0)
			+ k.after_shooter()
			+ k.sweep("diver", 5)),

		k.portal(),

		k.wave("WAVE 4",
			k.v_form("splitter", 2, 0.9)
			+ k.after_tank()
			+ k.gravity_rift(-140.0, -40.0, 170.0, 1100.0)
			+ k.wall_mix("drone", 8, "burst_turret", 3)
			+ k.after_shooter()
			+ k.sweep("diver", 6)
			+ k.after_fast()
			+ k.sweep("kamikaze", 5)),

		k.portal(),

		k.wave("WAVE 5",
			k.v_form("shield", 3)
			+ k.after_tank()
			+ k.gravity_rift(140.0, -60.0, 190.0, 1200.0)
			+ k.wall_mix("drone", 8, "burst_turret", 4)
			+ k.after_shooter()
			+ k.sweep("diver", 6)
			+ k.after_fast()
			+ k.flank("kamikaze", 5)
			+ k.after_fast()
			+ k.sweep("fast", 7)),

		k.wave("WAVE 6",
			k.v_form("splitter", 1)
			+ k.after_tank()
			+ k.gravity_rift(0.0, -100.0, 200.0, 1300.0)
			+ k.sweep("diver", 8)
			+ k.after_fast()
			+ k.wall_mix("drone", 10, "burst_turret", 5)
			+ k.after_shooter()
			+ k.sweep("kamikaze", 6)),
	]
	steps.append_array(k.boss("sentinel"))
	k.log_sector(steps)
	return steps

static func build_level_10() -> Array:
	# Sector 10 — Omega Core: lean finale. Remix of late-game kinds only
	# (no new enemy types). Pressure ramps into the OMEGA mothership.
	var k = WaveCatalog.kit(10)
	var steps: Array = [
		k.intro("SECTOR 10 — OMEGA CORE\nEverything converges"),

		k.wave("WAVE 1",
			k.wall("drone", 10)
			+ k.after_fodder()
			+ k.wall_mix("drone", 6, "gunner", 3)
			+ k.after_shooter()
			+ k.sweep("spark", 6)
			+ k.after_fast()
			+ k.pairs("kamikaze", 1)),

		k.portal(),

		k.wave("WAVE 2",
			k.v_form("shield", 2)
			+ k.after_tank()
			+ k.wall_mix("drone", 8, "burst_turret", 3)
			+ k.after_shooter()
			+ k.sweep("diver", 5)
			+ k.after_fast()
			+ k.flank("fast", 6)),

		k.portal(),

		k.wave("WAVE 3",
			k.gravity_rift(-120.0, -60.0, 160.0, 1100.0)
			+ k.wall("drone", 8)
			+ k.after_fodder()
			+ k.pairs("tesla", 1)
			+ k.after_shooter()
			+ k.sweep("kamikaze", 5)
			+ k.after_fast()
			+ k.sweep("diver", 6)),

		k.portal(),

		k.wave("WAVE 4",
			k.v_form("splitter", 2, 0.95)
			+ k.after_tank()
			+ k.wall_mix("drone", 9, "burst_turret", 4)
			+ k.after_shooter()
			+ k.sweep("spark", 7)
			+ k.after_fast()
			+ k.wall("grower", 2, 1.1)
			+ k.after_tank()
			+ k.pairs("kamikaze", 2)),

		k.portal(),

		k.wave("WAVE 5",
			k.gravity_rift(0.0, -80.0, 180.0, 1200.0)
			+ k.wall_mix("drone", 8, "burst_turret", 3)
			+ k.after_shooter()
			+ k.sweep("diver", 6)
			+ k.after_fast()
			+ k.sweep("kamikaze", 5)
			+ k.after_fast()
			+ k.pairs("tesla", 1, 1.1)
			+ k.after_shooter()
			+ k.wall("grower", 2, 1.1)),

		k.wave("WAVE 6",
			k.v_form("shield", 2, 0.95)
			+ k.after_tank()
			+ k.gravity_rift(130.0, -50.0, 170.0, 1250.0)
			+ k.sweep("diver", 6)
			+ k.after_fast()
			+ k.wall_mix("drone", 8, "burst_turret", 4)
			+ k.after_shooter()
			+ k.sweep("kamikaze", 5)
			+ k.after_fast()
			+ k.wall("grower", 2, 1.15)
			+ k.after_tank()
			+ k.pairs("tesla", 1, 1.1)),
	]
	steps.append_array(k.boss("omega"))
	k.log_sector(steps)
	return steps

static func build_overtime() -> Array:
	var steps: Array = [
		{"type": "intro", "label": "OVERTIME — SURVIVE · NO GOLD", "delay": 1.0},
		{"type": "endless", "label": "OVERTIME"},
	]
	return steps


static func overtime_units(wave: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# Kit sector proxy scales HP and grows uncapped — waves get harder forever.
	var sector_proxy := mini(1 + wave / 3, 10)
	var k = WaveCatalog.kit(sector_proxy)
	# Speed ramp stops at level 5 (×1.15); budget keeps climbing instead.
	k.scale_speeds(1.0 + minf(float(wave), 5.0) * 0.03)
	var roster := overtime_roster(wave)

	var light := [["drone", 6.0], ["fast", 6.0], ["zigzag", 6.0]].filter(func(e): return e[0] in roster)
	var shooters := [["gunner", 3.0], ["burst_turret", 2.0]]
	var tanks := [["shield", 2.0], ["splitter", 2.0]]
	var specials := [["spark", 2.0], ["tesla", 1.5], ["grower", 1.0]]
	var darts := [["kamikaze", 1.5], ["diver", 0.6]]

	var out: Array = []
	# ── Fodder phase: count grows quadratically — massive floods by wave 10 ──
	var fodder_n := 2 + wave * wave / 2
	var f1 := ot_draw(rng, light)
	var f2 := ot_draw(rng, light)
	out += k.wall_mix(f1, maxi(2, fodder_n / 2), f2, maxi(1, fodder_n / 4))
	if rng.randf() < 0.6:
		out += k.after_fodder() + k.sweep(ot_draw(rng, light), maxi(2, wave * wave / 4))
	else:
		out += k.after_fodder() + k.flank(ot_draw(rng, light), maxi(2, wave * wave / 4))

	# ── Shooter phase (wave 2+) ──
	if "gunner" in roster:
		var g := ot_draw(rng, shooters)
		if g in roster:
			out += k.after_fodder()
			if g == "gunner":
				out += k.pairs("gunner", maxi(1, wave * wave / 10))
			else:
				for i in maxi(1, wave * wave / 20):
					out += k.after_shooter() + k.at("burst_turret", rng.randf_range(-110.0, 110.0))

	# ── Tank phase (shield wave 4+, splitter wave 5+) ──
	if "shield" in roster:
		var t := ot_draw(rng, tanks)
		if t in roster:
			out += k.before_tank() + k.pairs(t, maxi(1, wave * wave / 20)) + k.after_tank()

	# ── Special phase (spark 6+, tesla 7+, grower 8+) ──
	if "spark" in roster or "tesla" in roster or "grower" in roster:
		var s := ot_draw(rng, specials)
		if s in roster:
			match s:
				"spark":
					out += k.after_mid() + k.sweep("spark", maxi(2, wave * wave / 8))
				"tesla":
					out += k.after_shooter() + k.pairs("tesla", maxi(1, wave * wave / 30), 1.0 + float(wave) * 0.01)
				"grower":
					out += k.before_tank() + k.wall("grower", maxi(1, wave * wave / 40), 1.0 + float(wave) * 0.02) + k.after_tank()

	# ── Dart phase (wave 9+: kamikaze + unkillable diver) ──
	if "kamikaze" in roster:
		var d := ot_draw(rng, darts)
		if d == "kamikaze":
			out += k.after_fast() + k.sweep("kamikaze", maxi(2, wave / 2))
		else:
			out += k.after_mid() + k.sweep("diver", maxi(1, wave / 5))

	if WaveCatalog.log_budgets:
		print("[WaveBudget] OT %s" % WaveCatalog.format_summary("OT%d" % wave, out, sector_proxy))
	return out

## Weighted random kind draw — tanks/specials rarer than fodder.
static func ot_draw(rng: RandomNumberGenerator, pool: Array) -> String:
	var total := 0.0
	for e in pool:
		total += e[1]
	var roll := rng.randf() * total
	for e in pool:
		roll -= e[1]
		if roll <= 0.0:
			return str(e[0])
	return str(pool[0][0])

## Enemy roster unlocks one new kind per wave; wave 9 = everything through
## sector 9 (drone/fast S1, zigzag/gunner S1, burst_turret/shield S2,
## splitter S5, spark/tesla S7, grower S8, diver/kamikaze S9). S10's omega
## is a layered parts-fight boss (hangar mines); wave 10+ = full roster.
static func overtime_roster(wave: int) -> Array:
	var out := ["drone", "fast"]
	if wave >= 2:
		out += ["zigzag", "gunner"]
	if wave >= 3:
		out += ["burst_turret"]
	if wave >= 4:
		out += ["shield"]
	if wave >= 5:
		out += ["splitter"]
	if wave >= 6:
		out += ["spark"]
	if wave >= 7:
		out += ["tesla"]
	if wave >= 8:
		out += ["grower"]
	if wave >= 9:
		out += ["kamikaze", "diver"]
	return out
