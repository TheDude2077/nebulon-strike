# LEVEL TUNING GUIDE — Nebulon Strike

Rules of thumb for authoring/tuning sector waves (`_build_level_0N` in
`scripts/systems/LevelRunner.gd`, patterns in `scripts/systems/SectorKit.gd`,
TTK/pressure in `scripts/systems/WaveCatalog.gd`).

## 1. The lead rule: never let a wave OPEN with something focus-able

When a wave starts, the player has nothing else to shoot. Any unit that is
weak to immediate focus fire — yet needs time to become dangerous — dies
before it acts if it leads. A wave's first 1–2 unit groups must be **buffer**
(cheap spam the player can't profitably single out), so the real threats
arrive mid-wave with the player's attention already divided.

**Full kind review — can this kind LEAD a wave?**

| kind | hull | becomes dangerous when | may lead? | buffer needed? |
|---|---|---|---|---|
| drone | 2 shots | instantly | ✅ yes | none — dies to stray fire, perfect buffer |
| fast | 1 shot | instantly | ✅ yes | none |
| zigzag | 3 shots | once descended | ✅ yes | none |
| spark | 1 shot | instantly (weave+dodge) | ✅ yes | none — blips the first bolt, survives the lead |
| shield (tank) | 12+ shots | slow approach | ✅ yes | none — high hull makes focus-firing it a waste |
| splitter (tank) | 11+ shots | slow approach | ✅ yes | none — tank lead, mines only after it pops |
| mini (mine) | 1.5 shots | immediate, homes | ✅ yes | rare as lead; mostly spawns from splitters |
| diver | unkillable | descend → hold → dash | ✅ yes | none — immune to focus by definition |
| grower | 12.5%→200 HP cap, heals | **after it swells** | ❌ **no** | yes — needs to swell before you chew it; if it leads it's a 25-HP blob at spawn |
| gunner | 5 shots | only in fire band (~5s descent) | ❌ **no** | yes — dies while descending, never fires |
| burst_turret | 14 shots | only in fire band (~5s descent) | ❌ **no** | yes — dies while descending, never fires |
| tesla | 8 shots | must cruise → stop → charge | ❌ **no** | yes — dies before its first lance |
| kamikaze | 5 shots | enter → hover wait 1–3s | ❌ **no** | yes — a sitting target during its intro |

**The buffer rule:** when a wave contains any ❌ kind, put at least one
fodder group (drone wall / zigzag v / fast sweep) **before** it in the unit
list. One fodder group buys ~5s of busy-fire — exactly the descent window a
turret/gunner needs to reach the fire band alive (spawn −360 → band −192 at
~33 px/s ≈ 5.2s).

## 2. Spawn-first anti-patterns (observed)

- **Grower first** → shot down at spawn before it swells (25 HP). Growers are
  the S8 focus targets; they always arrive mid/end of a wave so they swell
  while you're already engaged.
- **Burst-turret first** → all turrets killed while descending; the "turrets
  targeting you" pressure never materializes. Buffer before turrets.
- **Tesla first** → chewed before it ever stops to charge.
- **Kamikaze first** → killed during `enter`/`wait` (S9 escort note: escorts
  spawn off-screen so they don't get the same treatment).
- Rule of thumb: **start = tanks, diver, fast, drone, zigzag, splitter;
  mid/end = grower, gunner, burst, tesla, kamikaze.**

## 3. Focus-target balance (grower math)

Growers are tuned against the **realistic sector focus DPS**, not the raw
base. At S8 with shop + the destroyer loadout the max is ≈ **63 raw DPS**
(15 dmg: 5 → 11 shop compounding (+1/level), ×1.4 loadout, rounded — × 4.2
rate: (5 ×1.2 shop) ×0.7 loadout). Focus-firing a slow blob lands ~all bolts,
so count this as effective DPS.

- Cap = authored HP (base **200**, `GROWER_MAX_HP`; wave `hp_mult` scales it
  to 250+ late), spawns at **12.5% of cap**, heals toward the cap at
  `cap × 0.875 / GROWER_GROW_TIME` ≈ **29 HP/s on base** (`GROW_TIME = 6.0`).
- Slimes take **2× damage** — each bolt carves 10, so at ~126 slime DPS
  (63 raw × 2×) a full wall dies in **~2.1s**, while a half-killed blob
  regrows to full in **~3.5s** if ignored. The heal matters only when you
  stop firing (the dodge moments), which is the whole focus-fire trade.
- The 2× multiplier lives in `BasicEnemy.take_damage` and only ever applies to
  growers — S8-only by construction (viscid slimes use `Boss.take_damage`).
- No 2× damage bonus — each bolt carves 5; the shrink and the HP drop are the
  same event. Hitbox re-fits every frame from the opaque-scan cache; scale
  follows health (`GROWER_SCALE_FLOOR 0.55 → 1.9`).
- Wave budgets count growers at full-size paper TTK (`shots: 40` → 200 HP), so
  `[WaveBudget]` pressure/HP-shots are honest about the time sink.

## 4. Pacing hard caps (do not break)

- `SectorKit.base_speed` ≤ 68 and spawn `gap` ≥ 0.19 (S5's density). Later
  sectors add mechanics, never speed/density.
- World origin (0,0) = lane center; spawns/walls symmetric inside
  `Playfield.LEFT_BOUND..RIGHT_BOUND` (±300).
- Waves **wait for a full clear** before the next step — anything placed in a
  wave is mandatory to kill. Use it: growers placed late in the list are a
  forced focus moment, not optional.
- Pressure bands (S1→S9, `PRESSURE_BAND`): keep every wave inside its band;
  `[WaveBudget]` lines flag `[light]`/`[HEAVY]`. The band is a **heuristic**:
  a sector's pressure spread reflects the authored enemy mix, but real
  difficulty also comes from hazards, portal paths, and shop/loadout choices —
  a modest wave in a strong portal path is harder than a [HEAVY] one without.
  Size the band to the sector's authored spread (min–max wave), don't treat it
  as absolute difficulty.

## 5. Checks before shipping a sector

1. Read the `[WaveBudget]` lines — every wave inside its band.
2. Re-read the unit list in order: does anything ❌-kind lead? Does every
   shooter have a fodder group before it?
3. Verify the grower math against the sector's assumed loadout DPS if
   growers are the focus.
4. `./check.sh` clean; headless probe for behavior (see `docs/DEBUGGING.md`).

## 6. Campaign scope note (finish track)

Sectors **1–10 + OT are shipped**. Sector 10 is a **lean remix** of existing
kinds only + boss OMEGA. Pressure band S10: `Vector2(45, 79)` in
`WaveCatalog.PRESSURE_BAND`. Tune late waves if family play finds them heavy.

Omega cadence: start = cannons + lasers. After 2 kills hangars open (3.2s
mine beat, cap 5). After 4 kills the hull uses the last-phase barrage (aimed
volley every 1.35s) but stays immune. After all 6 parts die the core is hittable. Cannons 2-bolt × 5 then
2.5s pause (bolts at 95 px/s so a burst covers the field); an 8-shot clock
rings every 4s from the first cannon burst; lasers charge 1.5s / fire 1.7s / rest 5s (14 dmg / 0.4s, padded
to the player hull). Part HP: cannons 400, lasers 300, hangars 250, core 800.
