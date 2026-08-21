# Nebulon Strike

Family-friendly **2D free-flight arena shooter**.

Fly the full arena (**WASD / arrows**). Shooting is automatic (nose-up).  
Walk into physical portals to upgrade. Clear waves. Defeat sector bosses.

## Status

**Playable full campaign: Sectors 1–10 + Overtime.** See [ROADMAP.md](./ROADMAP.md).

Engine: **Godot 4.6** (2D only).  
Export: [docs/EXPORT.md](./docs/EXPORT.md) · Share notes: [docs/SHIPPING.md](./docs/SHIPPING.md).

## Quick start

**Linux / WSL**

```bash
./play          # launch
./play --clean  # clear Godot cache, then launch
./check.sh      # headless load validation
```

**Windows** (with Godot next to the repo)

```bat
play.bat
play.bat --clean
```

**Release binary** (no Godot needed for players)

```bash
./export.sh     # → build/windows/NebulonStrike.exe + build/linux/NebulonStrike.x86_64
./export.sh linux   # Linux binary only (windows for .exe only)
```

Godot 4.6.3 expected at `../godot/`:
- Linux: `Godot_v4.6.3-stable_linux.x86_64`
- Windows: `Godot_v4.6.3-stable_win64_console.exe` (+ GUI twin)

Override with `GODOT_PATH` if needed.

## Controls

| Input | Action |
|-------|--------|
| A / ← | Move left |
| D / → | Move right |
| W / ↑ | Move up |
| S / ↓ | Move down |
| Esc | Pause |
| 1 / LMB | Overdrive (if unlocked) |
| 2 / RMB | Shield (if unlocked) |

## Docs

- [AGENTS.md](./AGENTS.md) — constraints for AI / contributors  
- [ROADMAP.md](./ROADMAP.md) — finish track  
- [docs/LEVEL_TUNING.md](./docs/LEVEL_TUNING.md) — wave authoring  
- [docs/DEBUGGING.md](./docs/DEBUGGING.md) — headless runtime probes  
- [assets/sprites/README.md](./assets/sprites/README.md) — sprite layout  

## License

Hobby project for now.
