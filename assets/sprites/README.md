# Nebulon Strike sprites

**Style:** painted metal + neon rim glow (cyan player, hue-coded enemies).

## Status (2026-08)

Every live kind/boss has a PNG. **Art sizes are locked** (2026-08-14). Replace a live PNG in place only if it still looks wrong in play — see `ROADMAP.md`.

### Rules
1. **Strict top-down** orthographic, nose/tip **pointing down** (good refs: drone, fast). Never 3/4 or isometric tilt.
2. Aesthetic like **tyrant / harbinger / drone / zigzag** (painted dark metal + hue-coded neon)
3. Silhouette matches attack (e.g. Apex large ventral laser; tesla coil from above; diver missile)
4. **Dark-on-dark rim:** if the hull is charcoal / near-black, bake a **clear neon outline** (1–3 px bright rim, same hue as the ship) so it reads on the black arena. Do not ship a dark sprite with only interior lighting.
5. **Shooter hulls have no gun.** `gunner.png` / `burst_turret.png` are empty sockets only. The barrel lives on `gunner_turret.png` / `burst_turret_gun.png`.
6. **Turret pivot = circle center.** On a square canvas, the circular housing’s center is the **image center** (not the bounding-box center of disk+barrel). The barrel extends down from that hub so rotation spins in place.
7. **Guns never pulse.** Turret art is solid painted metal (thin static neon rim OK). No energy-ring, halo, or baked pulse. In-game the turret sprite must not scale-pulse.
8. **Only fodder is a jet.** `drone` / `fast` keep the classic fighter silhouette. Large ships (gunner, burst, shield, tesla, splitter) are massive cruisers / forts / tanks — brick hulls, not swept wings.

### Live set
player loadouts · all enemies · all bosses including omega · hazards/projectiles/UI/bg

## Ships (`ShipSprites`)

| Path | Kind |
|------|------|
| `player/default.png` | Default balanced fighter (nose up) |
| `player/fortress.png` | Tank loadout — bulkier armor |
| `player/raider.png` | Interceptor — slim dart |
| `player/destroyer.png` | Heavy — dual nose cannons |
| `player/player.png` | Alias of default |
| `enemies/drone.png` | Red neon cyberpunk fighter drone |
| `enemies/fast.png` | Orange neon interceptor jet (former gunner silhouette) |
| `enemies/zigzag.png` | Cyan neon dual-prong diamond dart |
| `enemies/shield.png` | Cyan battle-cruiser tank (barrier is procedural) |
| `enemies/splitter.png` | Purple mine-layer with dual mini pods |
| `enemies/mini.png` | Proximity mine |
| `enemies/gunner.png` / `gunner_turret.png` | Top-down battleship socket hull + mechanical turret |
| `enemies/burst_turret.png` / `_gun.png` | Top-down battleship socket hull + dual gun (user art) |
| `enemies/spark.png` | Ion crackle dart (polish) |
| `enemies/tesla.png` | Top-down grey battleship with centerline tesla coil |
| `bosses/nexus.png` / `nexus_turret.png` | Mothership (baked guns stay) + matching orange overlay turrets |
| `enemies/grower.png` | Slime blob (polish) |
| `enemies/diver.png` | Dive missile (polish) |
| `enemies/kamikaze.png` | Bomb stinger (polish) |
| `bosses/overseer.png` … `tyrant.png` | S1–S6 bosses |
| `bosses/tempest.png` | S7 electric ram (polish) |
| `bosses/viscid.png` | S8 slime queen (polish) |
| `bosses/sentinel.png` | S9 dive-missile carrier (polish) |
| `bosses/omega.png` | S10 wide mothership — empty sockets, hangars, core (512×288) |
| `bosses/omega_laser.png` | Omega wing laser lens emitter (overlay) |
| `bosses/omega_hangar.png` | Omega hangar shutter plate — closed (overlay) |
| `bosses/omega_hangar_open.png` | Omega hangar bay — open while dropping mines |

## VFX / UI (`FxSprites`, `UiChrome`)

| Path | Kind |
|------|------|
| `projectiles/player_bolt.png` | Player plasma bolt (tip up) |
| `projectiles/plasma_arc.png` | Player overdrive plasma arc (tip up, neon magenta/cyan) |
| `projectiles/enemy_bolt.png` | Enemy plasma bolt (rotates with velocity) |
| `hazards/debris_a.png` / `debris_b.png` | Asteroid rocks |
| `hazards/blackhole.png` | Singularity well |
| `ui/portal_gate.png` | Upgrade portal frame (modulated per upgrade) |
| `ui/panel.png` | Menu / hub neon panel (title band + body) |

Background plates (`bg/city`, `bg/nebula`) were removed — arena is procedural rails/stars only.

Loaded by `ShipSprites` / `FxSprites` (PNG buffer load; procedural fallback).  
Replace any PNG in place; restart the game to pick up changes.

## Facing convention

| Subject | Nose / tip |
|---------|------------|
| **Player** | **Up** (fires up) |
| **Enemies / bosses** | **Down** (toward player) |
| **Shield ring** | Barrier toward bottom (front of hull) |

## Pipeline note

Imagine → chroma-key (magenta/green) → RGBA PNG ~96–192px. Prefer transparent corners (no baked scene).  
Load path uses `load_png_from_buffer` so missing `.godot` imports don’t spam ERROR/WARNING.
