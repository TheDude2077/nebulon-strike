# Nebulon Strike — Roadmap

**Campaign S1–S10 + overtime is playable.** Art sizes and architecture cleanup are locked. What remains is share polish.

---

## Left before “done”

1. **Sector 10 playtest** — Omega is a layered parts fight (cannons+lasers start; hangars open at 2 kills; hull fires at 4 but is immune until all 6 parts are dead). Play waves + the boss and only retune if a cadence feels empty or unfair. Divers are parked as an extra hangar attack if mines are too easy. Log changes in `docs/LEVEL_TUNING.md`.
2. **Windows share build** — `./export.sh` → zip `build/windows` → host on itch.io (downloadable `.exe` only).
3. **One clean-PC check** — keyboard, save/meta (`%APPDATA%\NebulonStrike\`), fullscreen, SmartScreen note.

That’s the ship list. Everything else below is parked.

---

## Parked (not required to ship)

- Family rebalance of S2/S5 / shop costs / portal amounts (already playtested)
- SectorKit pair/V/flank distances vs the 70% arena
- Leftover identity art (spark / grower / diver / kamikaze / late bosses) — replace a live PNG only if it still looks wrong
- New kinds, portals, hazards, music

---

## How we work

- `./play` to run · `./check.sh` to load-check · `game.log` after play
- Windows export only (`docs/EXPORT.md`)
- Author waves with `WaveCatalog.kit(N)` + `SectorKit`
