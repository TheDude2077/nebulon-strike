extends Node

## Single tuning surface for player defaults — change values HERE only.
## Enemy HP is derived from BASE_DAMAGE (WaveCatalog shots-to-kill), so
## retuning damage re-derives every enemy/boss HP automatically.

# ---------------------------------------------------------------------------
# Player ship
# ---------------------------------------------------------------------------
const PLAYER_MOVE_SPEED: float = 260.0
const BASE_MAX_HEALTH: float = 100.0
const EASY_MAX_HEALTH: float = 150.0
const HARD_MAX_HEALTH: float = 50.0

# ---------------------------------------------------------------------------
# Main cannon (Weapon) — base stats
# ---------------------------------------------------------------------------
const BASE_DAMAGE: float = 5.0
const BASE_FIRE_RATE: float = 5.0
## Fixed bolt speed — no upgrade touches it.
const BOLT_SPEED: float = 600.0
## Bolt lifetime in seconds; reach = lifetime × BOLT_SPEED (~300 px).
const BASE_REACH: float = 0.5
## Hard cap for the REACH upgrade (never binds at 3 picks: 0.95s).
const MAX_REACH: float = 1.25
## Defensive cap for projectile speed (nothing raises it today).
const MAX_BOLT_SPEED: float = 900.0

# ---------------------------------------------------------------------------
# REACH portal upgrade
# ---------------------------------------------------------------------------
const REACH_PER_UPGRADE: float = 0.15
const MAX_REACH_UPGRADES: int = 3
