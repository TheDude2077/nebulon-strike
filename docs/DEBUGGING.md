# Debugging & Verification Guide (headless probes)

How to verify features, AI rotations, boss movement, sprites and wave budgets
without a display — and the traps that cost time the first few attempts.

## 1. What each tool proves (and doesn't)

| Tool | Proves | Misses |
|---|---|---|
| `./check.sh` | Project **loads** (parse/script errors, broken scene refs) | All runtime behavior |
| `./play` + `game.log` | Real gameplay feel, engine ERROR lines | Automation/repeatability |
| Headless probe scene | Anything you can observe/print | Rendering quality, feel |

`./check.sh` only boots the Main scene for 2 frames. It will NOT tell you if a
boss rotation runs, a projectile lands, a sprite is the right size, or a wave
budget hits its target. For those, write a probe.

## 2. Running things headless

```bash
GODOT=../godot/Godot_v4.6.3-stable_linux.x86_64

# Load-check the whole project (what ./check.sh does):
"$GODOT" --headless --path . --quit-after 2

# Run a probe scene (must live inside the project, res://):
timeout 30s "$GODOT" --headless --path . res://scenes/ProbeFoo.tscn 2>&1 | grep -E 'PROBE|SPIKE|ERROR'
```

- Autoloads (`GameManager`, `Playfield`, `Sfx`) work headless — Sfx logs
  `Loaded 12/12 sounds`.
- Always wrap probe runs in `timeout 30s` — a probe that forgets to quit
  hangs forever.
- `WARNING: ObjectDB instances leaked at exit` at shutdown is normal.
- Make the probe call `get_tree().quit(0)` itself when done (prints first!).
- Probes live in the repo (`scenes/ProbeX.gd` + `.tscn`) because they load
  project scenes via `res://`. **Delete them when done.** Stash a `.bak` in
  `/tmp/opencode/` if you think you'll want the pattern again.

Minimal probe scene file:

```
[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://scenes/ProbeFoo.gd" id="1_probe"]
[node name="Probe" type="Node2D"]
script = ExtResource("1_probe")
```

## 3. The probe pattern (proven on bosses, enemies, sprites, budgets)

```gdscript
extends Node2D

var boss: Node2D
var t := 0.0
var done := false

func _ready() -> void:
    GameManager.is_running = true          # ← CRITICAL, see gotchas
    add_to_group("player")                 # dummy player (see gotchas)
    position = Vector2(0.0, 150.0)
    var world := Node2D.new()
    add_child(world)
    boss = (load("res://scenes/enemies/Boss.tscn") as PackedScene).instantiate()
    world.add_child(boss)
    boss.configure_boss("tempest")
    boss.setup(1180.0)
    boss.global_position = Vector2(0.0, -190.0)

func take_damage(amount: float, _pierces_shield := false) -> void:
    total_dmg += amount                    # record hits like a real player

func apply_external_force(force: Vector2) -> void:
    max_force = maxf(max_force, force.length())

func _physics_process(delta: float) -> void:
    if done: return
    t += delta
    # ...sample positions, hitboxes, lance lengths, phase state...
    if t >= 12.0:
        done = true
        print("=== PROBE FOO ===")
        get_tree().quit(0)
```

Key facts about the sim:

- **Playfield** (`scripts/autoloads/Playfield.gd`): X ∈ [−300, 300],
  Y ∈ [−220 (TOP), 320 (BOTTOM)], `PLAYER_Y = 290`, `LEAK_Y = 380`.
- Enemies: instantiate `res://scenes/enemies/BasicEnemy.tscn`, call
  `setup_kind("spark")`, then position. They cruise/spawn from the top.
- Boss: `configure_boss(id)` → `setup(hp)` → place. `SPAWN_Y = -190`.
- Sample in `_physics_process` (movement happens in physics, not process).

## 4. Gotchas (each one cost a debugging session)

1. **`GameManager.is_running` gates everything.** Every enemy and boss starts
   `_physics_process` with `if is_dead or not GameManager.is_running: return`.
   A probe that forgets this shows "nothing moves" — a silent no-op.

2. **Boss intros gate combat.** Boss enters (`_entered`, eases to `_hold_y`),
   then `_can_fight` unlocks ~1s later. Before `_can_fight`,
   `take_damage(amount)` applies only **×0.35** — "wrong" HP in probes.
   `_fire_cd` starts at 0.5 when combat unlocks.

3. **Headless frame stalls fake teleports.** One physics frame can have a
   huge delta (asset/shader loads). A 150px position delta at 0.5s delta is a
   stall; **at 0.017s it is a real bug**. Always print the physics delta
   alongside max position deltas, or you'll chase ghosts (or dismiss real
   teleports as stalls).

4. **Use flags, not time windows.** `if t >= 1.0 and t - delta < 0.5` silently
   skips when a stall jumps past the window. Use
   `if not _hit1 and t >= 1.0: _hit1 = true; ...`.

5. **Give long windows.** Boss rotations (fan → beam → ram) take 5–6s each
   and timing shifts between runs. 9s windows can miss the second rotation;
   use 12–14s.

6. **Position "jumps" in this codebase are two real bug classes + shake:**
   - `_clamp_arena` snaps: a phase flip out of a deep dive (e.g. ram 2→3)
     made `my_bot` jump from 245 back to 80, teleporting the boss in one
     frame. Fix: keep the deep clamp through the whole dive+return.
   - Movers that **assign** `global_position.y = hold_y + bob` after another
     system pushed y away (beam dive) snap back. Fix: blend with
     `move_toward`/lerp instead of assigning.
   - Screen shake alone reads as a jump — gate `add_screen_shake` per boss
     (`Main.on_boss_phase(phase, boss_id)`; LevelRunner binds the boss name
     when connecting `phase_changed`).

7. **Double-fired signals.** `Boss.phase_changed` → LevelRunner →
   `Main.on_boss_phase`, and Boss.gd ALSO called it directly — double banner
   + double shake. Keep one path (signal only).

8. **GDScript has no indentation warnings.** Replacing a block inside an
   `if` with a dedented string silently moves it out of the branch — the
   block then runs unconditionally and everything below becomes **dead code**
   (the ram match never ran!). After any structural edit, re-read the
   function and `git diff` the indentation.

9. **`take_damage` ≠ 0.35x check:** verify expected damage math against the
   `_can_fight` state before assuming a balance bug.

## 5. Sprite verification

- `ShipSprites.DISK` = real PNG paths; `PLACEHOLDER` = fallback lookalikes.
  A kind shows the placeholder until the real PNG exists at its DISK path
  (e.g. spark → `enemies/spark.png`; until then `enemies/zigzag.png`).
- Runtime check: instantiate the kind, print
  `get_texture().get_width()` — placeholder sizes: zigzag 96, gunner 128,
  warden 160. A real PNG shows its true size.
- `.import` files are NOT tracked by git. After moving PNGs (`git mv`),
  stale `.import` files linger untracked — check `git status`, move them to
  `/tmp/opencode/`.

## 6. Wave budget verification

- `[WaveBudget]` lines print at sector build (S1 prints during check.sh;
  other sectors need a run or probe that drives LevelRunner).
- Targets per sector + pressure bands are in `AGENTS.md` / `WaveCatalog.gd`.
- Balance is authored via `SectorKit` patterns + `WaveCatalog.kit(N)` —
  never hand-write HP/speed in LevelRunner.

## 7. Quick recipe: prove "boss never jumps"

1. Probe spawns boss, dummy player below it in the dash lane.
2. Track `max_frame_delta` per physics frame + physics delta at the spike.
3. Force phases with flag-based `take_damage(400)` calls at t=1, t=2
   (remember ×0.35 before `_can_fight` — add the extra damage).
4. Run 12–14s so both ram rotations occur; expect:
   - `max delta < ~10px` (dash ≈ 7.5px/frame at 385–481 px/s — continuous),
   - an isolated `+28` hit with `max_force == 260` when the dash crosses the
     dummy (ram body-check),
   - no `SPIKE` lines with small physics deltas.
   Note: the TEMPEST ram dives through the player's position, then dashes out
   a random side border (±250) and returns at the same speed — a dummy parked
   at `PLAYER_Y` still gets hit. The old bottom-edge dash
   (`BOTTOM_BOUND + 60`) is gone, and so is the 12px arrival snap (phase 3
   now lands exactly on the origin in one step).
