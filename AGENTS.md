# AGENTS.md — Nebulon Strike (Godot 4 free-flight arena shooter)

## Campaign status (agents)
- **Shipped:** sectors 1–10 + overtime, bosses Overseer → **Omega**
- **Sprite rules:** top-down orthographic, nose **down** (never 3/4); style like tyrant/harbinger/drone; form must match attacks; **dark hulls bake a neon outline**; shooter hulls have **no gun** (empty socket); turret PNG **circle center = canvas center** (barrel down); **guns never pulse**; large ships are cruisers/forts/tanks (only drone/fast are jets). Sizes are locked — replace a live PNG in place only if it still looks wrong. Full list: `assets/sprites/README.md`
- **Export:** Windows `.exe` + Linux binary (`./export.sh` → `build/windows/NebulonStrike.exe` + `build/linux/NebulonStrike.x86_64`; `./export.sh windows|linux` for one target); see `docs/EXPORT.md`
- **Do not** implement parked kinds (weaver/seeker/mortar/carrier/armor) or new portal types unless ROADMAP explicitly re-opens them
- **Ship leftover:** S10 playtest, Windows zip → itch, one clean-PC check — see `ROADMAP.md`

## Commands (always prefer these)
- **Day-to-day dev:** `./play` or `./play --clean` (on WSL this launches **Windows** Godot — same Vulkan/vsync path as the exported `.exe`. `./play --linux` forces the old WSLg binary)
- Windows same repo: `play.bat` / `play.bat --clean` (all launchers read the gitignored `local.env`; WSL-path `GODOT_DIR` is auto-converted via `wslpath`)
- Headless: `./check.sh` or `./check.sh --clean [--timeout N]` (Linux Godot, always)
- **Release build (Windows .exe + Linux binary):** `./export.sh` or `export.bat` — needs 4.6.3 export templates; see `docs/EXPORT.md`
- No web export, no multi-user install scripts — share the exported `.exe`
- Player saves on Windows: `%APPDATA%\NebulonStrike\` (`user://`)
- Godot 4.6.3 binaries live in `../godot/` (relative to the repo) — override via `GODOT_PATH` / `GODOT_DIR` or the gitignored `local.env` (see `local.env.example`):
  - Linux: `Godot_v4.6.3-stable_linux.x86_64` (`./check.sh`, `./export.sh`, `./play --linux`)
  - Windows: `Godot_v4.6.3-stable_win64_console.exe` (+ GUI twin) for `./play` on WSL, `play.bat`, `export.bat`
- After play: inspect `game.log` (project root; gitignored via `*.log`; rewritten each launch) for engine ERRORs from the last run
- **Verifying runtime behavior (AI rotations, boss movement, sprites, wave budgets):** `./check.sh` only proves the project *loads*. Write a headless probe scene — full pattern, commands, and every trap that cost a session are in **`docs/DEBUGGING.md`** — read it before probing. Top gotchas:
  - Enemies/bosses do nothing unless the probe sets `GameManager.is_running = true`
  - Boss: `configure_boss(id)` → `setup(hp)`; `take_damage` is ×0.35 before `_can_fight` unlocks (~1s intro)
  - Sample in `_physics_process`; headless frame stalls fake teleports — always log the physics delta at max position jumps (150px at 0.017s = real bug; at 0.5s = stall)
  - Use flag-based timing (`if not _hit1 and t >= 1.0`), never `t - delta < x` windows
  - GDScript never warns about wrong indentation: a dedented edit block silently becomes dead code — re-read functions + `git diff` after structural edits
  - Position "jumps" = `_clamp_arena` snap on phase flips out of deep dives, movers that *assign* y after another system displaced it, or gated screen shake — check all three

## Structure & entrypoints
- Godot 4.6 (`project.godot`) — title **Nebulon Strike**
- Main: `scenes/Main.tscn`, `scripts/Main.gd`
- Autoloads: `GameManager`, `Playfield`, `Sfx`
- Level flow: `scripts/systems/LevelRunner.gd` (sectors 1–8 + overtime)
- Enemy kinds via `BasicEnemy.setup_kind`: drone, fast, zigzag, shield, splitter, mini (mine), **gunner**, **burst_turret**, **spark**, **tesla**, **grower**, **diver** (S9 unkillable dive missile — no HP, bullets pass straight through it; cruises down, waits a random beat, rotates toward the player, then dashes at the locked point in a straight line and off the arena), **kamikaze** (S9 killable stinger — enters from above the arena like a normal enemy, glides down to its hover line ~-110 then waits 1–3s and runs 3–5 randomized locked charges; shoot it down any time, but if it survives every charge it self-destructs with a blast slightly bigger than itself at the same damage as a ram; SENTINEL escorts spawn off-screen at -260 and enter the same way)
- Spark = bullet-dodger: blips away from an incoming bolt on a ~2s cooldown (1-shot hull — shoot → blip → shoot again → dead); slow crackle zigzag otherwise
- Tesla = charge-and-lance tower: fast cruise in → stop → 0.9s telegraph → lightning lance down the lane
- Grower = slime blob: HP is its size — swells fast (cap = authored hp, base 200, `GROWER_GROW_TIME` 6s → ~29 HP/s heal on base, ~2× larger body, contact damage grows too), spawns at 12.5% of cap, **shrinks per hit (slimes take 2× damage — each bolt carves 10)**; hp number ticks up while swelling; dies when fully shrunk — keep it trimmed. S8 waves are built around the triad: burst-turrets buffer'd + keep targeting, sparks sweep through, growers arrive mid-wave (never first) as the focus targets
- Shooters fire `EnemyProjectile` (fodder style); gunner = aimed singles, burst_turret = dual-barrel salvos; HD hull + **aiming turret** sprites
- Splitter children are **proximity mines** (`mini`): slow home toward player, explode on contact
- Boss patterns via `Boss.configure_boss`: overseer, warden, harbinger, apex, **nexus** (large dual-gunner mine-layer — no laser/clock), **viscid** (slime split chain 1→2→4), **sentinel** (S9 high-altitude diver carrier — ONE unkillable diver every 2s / 1.4s / 1.0s per phase, aimed bursts + clock rings, TWO escort kamikazes), **omega** (S10 wide mothership — start cannons+lasers; hangars open at 2 kills; hull last-phase barrage at 4 kills but stays immune until all 6 parts are dead; cannons burst 2×5 then pause, lasers rest 5s; tiny lateral rock)
- **Level balance:** `WaveCatalog.gd` (TTK shots × base bolt 5, pressure weights, boss HP) + `SectorKit.gd` (patterns / steps)
- **Pacing caps (hard):** `SectorKit` base_speed ≤ 68 and spawn gap ≥ 0.19 (S5's density) — later sectors add mechanics, never speed/density
- **Mines:** splitters are an S5+ signature (every S5 wave, taught as one carrier in W1) + S6 finale; S1–S4 use shields/gunners as tanks
- Author levels with `var k = WaveCatalog.kit(N)` then `k.wave(...)`, `k.wall/flank/pairs/sweep/wall_mix/v_with_leader/...` — never hand-write HP/speed
- Wave budgets log on sector build (`[WaveBudget]`); targets S1 6–18 / S2 10–24 / S3 14–30 / S4 18–36 / S5 28–66 / S6 32–76 / S7 30–60 / S8 37.4–66 pressure (bands are a heuristic — mix/hazards/shop choices carry the real difficulty)
- **Level tuning rules → `docs/LEVEL_TUNING.md`** (read before retuning any sector): never OPEN a wave with a focus-able kind — start = tanks/diver/fast/drone/zigzag/splitter/spark, mid/end = grower/gunner/burst_turret/tesla/kamikaze; shooters need a fodder buffer group before them (one fodder wall buys ~5s, the turret descent window); grower math is tuned vs the sector's assumed loadout DPS (S8 ≈ 63 raw destroyer-max: 15 dmg × 4.2 rate × 0.7 ≈ 44 effective).
- **2D only** — do not reintroduce a parallel 3D game path
- Roadmap: `ROADMAP.md` (finish track: sprites → balance → review → export → S10 last)
- Sector looks: `NeonBackground.set_sector_theme` — full THEMES table (rails, stars, scroll; procedural only, no BG PNGs)
- HD art: `assets/sprites/` — enemy PNGs under `enemies/`, boss PNGs under `bosses/`, player loadout skins under `player/` — all via `ShipSprites` (missing PNGs fall back to procedural or a `PLACEHOLDER` lookalike silhouette; drop the real PNG at the `DISK` path to promote); bolts/portals/bg/UI via `FxSprites` + `UiChrome`
- Loadouts: `default` (free) + fortress / raider / destroyer — each has its own player sprite

## Hard constraints
- Player free-flight in arena (`Playfield.LEFT/RIGHT/TOP/BOTTOM_BOUND`); WASD + arrows. Auto-shoot **up**.
- Not L/R-locked — full 2D movement so bosses can use clock/radial patterns.
- World origin (0,0) = lane center; keep spawns/walls symmetric.
- Wide playfield (~±300); spawns inside `Playfield.LEFT_BOUND` .. `RIGHT_BOUND`.
- Arcade tempo: dense fodder (1–2 shots) + rare slow tanks; not tiny 2–3 walls.
- In-run upgrades are **physical portals** only (3 gates per pick: left/center/right) — never popup choice menus.
- Loadouts are one-edge/one-cost tradeoffs; apply deltas via `increase_*` (negatives allowed).
- Demo goal: finish LevelRunner steps + defeat boss → **win screen**.
- Between-run meta only: shop / loadout / sector map / boss practice (`scripts/ui/MetaHub.gd` + `GameManager`). Never popup upgrade menus mid-run.
- Esc pauses mid-run (resume / quit to menu / quit game). Title menu has **Quit Game**.
- Boss practice: `LevelRunner.start_boss_practice` — no gold/clears (`GameManager.practice_mode`).

## Sound
- Use `Sfx.play("shoot"|"hit"|"kill"|"hurt"|"portal"|"victory"|"defeat"|"start"|"phase"|"boss_hit"|"laser_charge"|"laser_fire"|"apex_beam"|"plasma"|"death"|"alarm"|"leak"|"heal")`
- Wavs live in `assets/sounds/sfx/` (`Sfx.gd` loads them at runtime)
- Music: multi-track bed in `Main.gd` — `assets/sounds/music/loop_menu.wav` (title/meta), `loop_game.wav` (run; also copied as `loop.wav`), `loop_boss.wav` (boss fight via `set_boss_music()`)
- Perfect loops: build seamless by construction (integer-period tones + wrapped one-shots). No end crossfade / fade-out — Godot `loop_mode` tiles the file forever
- Hurt SFX must stay audible over music (peak ~0.5, volume ~−7 dB). Do not install ultra-quiet “muffled” samples without a volume boost

## Workflow (git + GitHub)
- Remote: `origin` = github.com/TheDude2077/nebulon-strike — `master` is the shipping branch and stays export-ready (`./export.sh` green)
- Small changes (bugfix, balance, audio pick, docs): commit straight on `master`, then `git push`
- Bigger/riskier work: short-lived branch off `master` (`git switch -c feat/my-slug`), commit there, `git push -u origin feat/my-slug`; when done merge back — `git switch master && git merge --no-ff feat/my-slug && git push` — then delete the branch (`git branch -d feat/my-slug && git push origin --delete feat/my-slug`)
- PRs are optional (no CI / no required checks) — a local merge to `master` + push is enough; run `./check.sh` before merging as the pre-merge gate
- When a task batch is done (bugfix, audio pick, balance, feature): **git commit** with a clear message covering what landed; do not leave large uncommitted piles sitting around
- Keep `Main.gd` orchestration-only; content in LevelRunner + entity scenes
- New sectors: copy a `_build_level_0N` skeleton, swap `WaveCatalog.kit(N)`, compose patterns, check `[WaveBudget]` lines for pressure/HP-shots
