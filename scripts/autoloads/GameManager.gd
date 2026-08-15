extends Node

## Nebulon Strike — run state, scoring, meta (shop / loadout / sectors).

signal run_started
signal run_ended(won: bool)
signal player_died
signal player_won
signal health_changed(current: float, maximum: float)
signal wave_changed(index: int, total: int, label: String)
signal meta_changed

var is_running: bool = false
var run_won: bool = false
## True when launched from Boss Practice (no sector clear / reduced rewards).
var practice_mode: bool = false
## Survives end_run so end-screen Retry / Menu know what you just played.
var last_run_practice: bool = false
var last_practice_boss: String = "overseer"
## Boss death / victory FX — player takes no damage until run ends.
var outro_active: bool = false
var score: int = 0
var enemies_killed: int = 0
var upgrades_taken: int = 0
## Set true when one portal in a pair is claimed; reset when a new pair spawns
var portal_choice_taken: bool = false

# Light meta
var gold: int = 0
var permanent_damage_mult: float = 1.0
var permanent_fire_rate_mult: float = 1.0
var permanent_max_health: int = 0
var permanent_move_speed: float = 0.0
var best_score: int = 0
var sectors_cleared: int = 0
## Which story sectors have been cleared (linear route unlock). Count is
## derived from this list — re-clearing a sector never unlocks the next one.
var cleared_sectors: Array = []
## Difficulty setting: 0 = EASY (150 HP, weaker bosses), 1 = NORMAL (100 HP),
## 2 = HARD (50 HP, tougher bosses). Cycles via the title-menu button.
var difficulty: int = 1
const DIFFICULTY_NAMES := ["EASY", "NORMAL", "HARD"]

## Selected sector id for next run
var selected_sector: String = "sector_1"
## Equipped loadout id
var selected_loadout: String = "default"
## Unlocked loadout ids
var unlocked_loadouts: Array = ["default"]
## Shop purchase levels (0 = not bought)
var shop_levels: Dictionary = {
	"damage": 0,
	"fire_rate": 0,
	"health": 0,
	"speed": 0,
	"autorepair": 0,
	"plasma_arc": 0,
	"shield": 0,
}

## 3 pilot save slots (PLAYER1–3). Active slot holds all meta progress.
const MAX_SLOTS := 3
const DEFAULT_SLOT_NAMES := ["PLAYER1", "PLAYER2", "PLAYER3"]
const PROFILES_PATH := "user://nebulon_strike_profiles.cfg"
const LEGACY_SAVE_PATH := "user://nebulon_strike_save.cfg"
## Per-slot path: user://nebulon_strike_slot_0.cfg …
const SLOT_PATH_FMT := "user://nebulon_strike_slot_%d.cfg"

## Currently loaded pilot (-1 = none selected).
var active_slot: int = -1
var profile_name: String = ""
## Index of used flags + names (loaded from profiles.cfg).
var _slot_used: Array = [false, false, false]
var _slot_names: Array = ["PLAYER1", "PLAYER2", "PLAYER3"]
## Last pilot from profiles.cfg — used on boot before a slot is loaded.
var _preferred_slot: int = -1

## Particle / draw budget amount (desktop full juice).
func fx_amount(base: int) -> int:
	return base

## Permanent shop catalog — cost scales with next level
const SHOP_CATALOG := {
	"damage": {
		"name": "DAMAGE CORE",
		"max_level": 5,
		"base_cost": 25,
		"per_level": 0.12,
		"costs": [25, 40, 55, 70, 85],
		"bonuses": ["+12% DMG", "+24% DMG", "+36% DMG", "+48% DMG", "+60% DMG"],
	},
	"fire_rate": {
		"name": "REACTOR",
		"max_level": 4,
		"base_cost": 20,
		"per_level": 0.05,
		"costs": [20, 30, 35, 40],
		"bonuses": ["+5% rate", "+10% rate", "+15% rate", "+20% rate"],
	},
	"health": {
		"name": "HULL PLATING",
		"max_level": 5,
		"base_cost": 35,
		"per_level": 12.0,
		"bonuses": ["+12 HP", "+24 HP", "+36 HP", "+48 HP", "+60 HP"],
	},
	"speed": {
		"name": "THRUSTERS",
		"max_level": 5,
		"base_cost": 30,
		"per_level": 10.0,
		"bonuses": ["+10 speed", "+20 speed", "+30 speed", "+40 speed", "+50 speed"],
	},
	"autorepair": {
		"name": "AUTOREPAIR",
		"max_level": 3,
		"base_cost": 40,
		"per_level": 2.0,
		"bonuses": ["+2 HP", "+4 HP", "+6 HP"],
	},
	"plasma_arc": {
		"name": "PLASMA ARC",
		"max_level": 3,
		"base_cost": 60,
		"per_level": 5.0,
		"bonuses": ["15 dmg", "20 dmg", "25 dmg"],
	},
	"shield": {
		"name": "SHIELD BUBBLE",
		"max_level": 3,
		"base_cost": 50,
		"per_level": 2.0,
		"bonuses": ["14s cd", "12s cd", "10s cd"],
	},
}

## Four clear ship roles (one edge + one cost). Deltas at run start.
## Base weapon: 5 dmg / 5 rate · base hull 100 · base move 260.
## DPS multipliers keep every loadout ≈ equal DPS at ANY shop level
## (flat deltas would drift apart as shop +1 dmg/level × 6 and +5%/level × 4
## grow the base). Max-shop: 11 dmg (×2.2) × 6 rate (×1.2) = 66 raw.
const LOADOUTS := {
	## Default — Default unlock.
	"default": {
		"name": "DEFAULT",
		"desc": "",
		"unlock_gold": 0,
		"unlock_clears": 0,
		"dmg_mult": 1.0,
		"rate_mult": 1.0,
		"health": 0.0,
		"speed": 0.0,
		"range": 0.0,
	},
	## Tank — soak hits, slower dodge.
	"fortress": {
		"name": "FORTRESS",
		"desc": "+80 HP / -80 SPEED",
		"unlock_gold": 100,
		"unlock_clears": 0,
		"dmg_mult": 1.0,
		"rate_mult": 1.0,
		"health": 80.0,
		"speed": -80.0,
		"range": 0.0,
	},
	## Interceptor — fast fire, light bolts, nimble (≈2.5% below base DPS).
	"raider": {
		"name": "RAIDER",
		"desc": "+30% RATE / -25% DMG / +100 SPEED",
		"unlock_gold": 100,
		"unlock_clears": 1,
		"dmg_mult": 0.75,
		"rate_mult": 1.30,
		"health": 0.0,
		"speed": 100.0,
		"range": 0.0,
	},
	## Heavy cannon — chunkier hits, slower spray (≈2% below base DPS).
	"destroyer": {
		"name": "DESTROYER",
		"desc": "+40% DMG / -30% RATE",
		"unlock_gold": 200,
		"unlock_clears": 1,
		"dmg_mult": 1.40,
		"rate_mult": 0.70,
		"health": 0.0,
		"speed": 0.0,
		"range": 0.0,
	},
}

## Sector map entries — name + boss only (flavor lives in waves / art).
const SECTORS := {
	"sector_1": {
		"name": "THE APPROACH",
		"boss": "Overseer",
		"unlock_clears": 0,
		"order": 0,
		"music_pitch": 1.0,
		"music_db": -9.0,
	},
	"sector_2": {
		"name": "DEEP GRID",
		"boss": "Warden",
		"unlock_clears": 1,
		"order": 1,
		"music_pitch": 0.97,
		"music_db": -9.2,
	},
	"sector_3": {
		"name": "ASTEROID BELT",
		"boss": "Harbinger",
		"unlock_clears": 2,
		"order": 2,
		"music_pitch": 1.03,
		"music_db": -8.8,
	},
	"sector_4": {
		"name": "CORE BREACH",
		"boss": "Apex",
		"unlock_clears": 3,
		"order": 3,
		"music_pitch": 1.05,
		"music_db": -8.5,
	},
	"sector_5": {
		"name": "SINGULARITY",
		"boss": "Nexus",
		"unlock_clears": 4,
		"order": 4,
		"music_pitch": 0.94,
		"music_db": -8.7,
	},
	"sector_6": {
		"name": "BLACK HOLE",
		"boss": "Tyrant",
		"unlock_clears": 5,
		"order": 5,
		"music_pitch": 0.9,
		"music_db": -8.6,
	},
	"sector_7": {
		"name": "ION STORM",
		"boss": "Tempest",
		"unlock_clears": 6,
		"order": 6,
		"music_pitch": 0.92,
		"music_db": -8.5,
	},
	"sector_8": {
		"name": "THE SLIME PIT",
		"boss": "Viscid",
		"unlock_clears": 7,
		"order": 7,
		"music_pitch": 1.06,
		"music_db": -8.4,
	},
	"sector_9": {
		"name": "ABYSS",
		"boss": "Sentinel",
		"unlock_clears": 8,
		"order": 8,
		"music_pitch": 0.95,
		"music_db": -8.2,
	},
	"sector_10": {
		"name": "OMEGA CORE",
		"boss": "Omega",
		"unlock_clears": 9,
		"order": 9,
		"music_pitch": 1.0,
		"music_db": -8.0,
	},
	"overtime": {
		"name": "OVERTIME",
		"boss": "",
		"unlock_clears": 1,
		"order": 10,
		"music_pitch": 1.08,
		"music_db": -8.4,
	},
}

func _ready() -> void:
	_slot_used = [false, false, false]
	_slot_names = DEFAULT_SLOT_NAMES.duplicate()
	_migrate_legacy_user_save()
	_load_profiles_index()
	_apply_fresh_meta()
	# Boot into last pilot (or PLAYER1) so title is not always blocked by SELECT PILOT.
	try_restore_active_profile()

func get_starting_max_health() -> float:
	match difficulty:
		0:
			return Balance.EASY_MAX_HEALTH
		2:
			return Balance.HARD_MAX_HEALTH
	return Balance.BASE_MAX_HEALTH

func get_boss_hp_scale() -> float:
	match difficulty:
		0:
			return 0.78
		2:
			return 1.15
	return 1.0

func difficulty_name() -> String:
	return DIFFICULTY_NAMES[clampi(difficulty, 0, 2)]

func start_run(player: Node = null, weapon: Node = null, practice: bool = false, practice_boss: String = "") -> void:
	is_running = true
	run_won = false
	practice_mode = practice
	last_run_practice = practice
	if practice and practice_boss != "":
		last_practice_boss = practice_boss.to_lower()
	outro_active = false
	score = 0
	enemies_killed = 0
	upgrades_taken = 0
	portal_choice_taken = false
	apply_meta_to_player(player, weapon)
	run_started.emit()

func end_run(won: bool = false) -> void:
	if not is_running:
		return
	is_running = false
	run_won = won
	outro_active = false
	if practice_mode:
		# Practice: no gold / clears / best — just exit cleanly
		# Keep last_run_practice / last_practice_boss for Retry.
		practice_mode = false
		meta_changed.emit()
		run_ended.emit(won)
		return
	if won:
		score += 500
		gold += 25 + enemies_killed
		# Story sector clears unlock map nodes (linear route)
		if selected_sector.begins_with("sector_"):
			if not selected_sector in cleared_sectors:
				cleared_sectors.append(selected_sector)
			sectors_cleared = cleared_sectors.size()
		player_won.emit()
	else:
		# Participation gold — overtime pays NOTHING (pure survival score).
		var pay := enemies_killed
		if selected_sector == "overtime":
			pay = 0
		gold += pay
		player_died.emit()
	if score > best_score:
		best_score = score
	save_game()
	meta_changed.emit()
	run_ended.emit(won)

func register_kill(points: int = 10) -> void:
	if not is_running:
		return
	enemies_killed += 1
	score += points

func register_upgrade() -> void:
	if not is_running:
		return
	upgrades_taken += 1
	score += 15

func apply_meta_to_player(player: Node, weapon: Node) -> void:
	_sync_permanents_from_shop()
	if player and player.has_method("apply_permanent_upgrades"):
		player.apply_permanent_upgrades(permanent_max_health)
	if player and player.has_method("increase_move_speed") and permanent_move_speed > 0.0:
		player.increase_move_speed(permanent_move_speed)
	if weapon and weapon.has_method("apply_shop_multipliers"):
		weapon.apply_shop_multipliers(permanent_damage_mult, permanent_fire_rate_mult)
	_apply_loadout(player, weapon)

func _apply_loadout(player: Node, weapon: Node) -> void:
	var kit: Dictionary = LOADOUTS.get(selected_loadout, LOADOUTS["default"])
	if player:
		var hp_bonus := float(kit.get("health", 0.0))
		if not is_zero_approx(hp_bonus) and player.has_method("increase_max_health"):
			player.increase_max_health(hp_bonus)
		var spd := float(kit.get("speed", 0.0))
		if not is_zero_approx(spd) and player.has_method("increase_move_speed"):
			player.increase_move_speed(spd)
	if weapon:
		var dmg_mult := float(kit.get("dmg_mult", 1.0))
		var rate_mult := float(kit.get("rate_mult", 1.0))
		if weapon.has_method("apply_loadout_multipliers"):
			weapon.apply_loadout_multipliers(dmg_mult, rate_mult)


func _sync_permanents_from_shop() -> void:
	# DAMAGE CORE compounds ×1.12 per level WITH rounding at each step, so
	# every level is exactly +1 damage: 5 → 6 → 7 → 8 → 9 → 10 (25+40+
	# 55+70+85 = 275g, caps at +60%). REACTOR stays linear 4× +5% (×1.2, 125g).
	# Max-shop DPS: 10 × 6 = 60 raw.
	var dmg := Balance.BASE_DAMAGE
	for i in int(shop_levels.get("damage", 0)):
		dmg = float(roundi(dmg * (1.0 + float(SHOP_CATALOG["damage"]["per_level"]))))
	permanent_damage_mult = dmg / Balance.BASE_DAMAGE
	permanent_fire_rate_mult = 1.0 + float(SHOP_CATALOG["fire_rate"]["per_level"]) * float(int(shop_levels.get("fire_rate", 0)))
	permanent_max_health = int(float(SHOP_CATALOG["health"]["per_level"]) * int(shop_levels.get("health", 0)))
	permanent_move_speed = float(SHOP_CATALOG["speed"]["per_level"]) * float(int(shop_levels.get("speed", 0)))

func shop_level(id: String) -> int:
	return int(shop_levels.get(id, 0))

func shop_max_level(id: String) -> int:
	var cat: Dictionary = SHOP_CATALOG.get(id, {})
	return int(cat.get("max_level", 0))

func shop_cost(id: String) -> int:
	var cat: Dictionary = SHOP_CATALOG.get(id, {})
	if cat.is_empty():
		return 9999
	var lvl := shop_level(id)
	var max_l := int(cat.get("max_level", 0))
	if lvl >= max_l:
		return -1  # maxed
	if cat.has("costs"):
		var costs: Array = cat.get("costs", [])
		if lvl < costs.size():
			return int(costs[lvl])
	var base := int(cat.get("base_cost", 40))
	return base + lvl * 25

func can_buy_shop(id: String) -> bool:
	var cost := shop_cost(id)
	return cost > 0 and gold >= cost

func buy_shop(id: String) -> bool:
	if not SHOP_CATALOG.has(id):
		return false
	var cost := shop_cost(id)
	if cost < 0 or gold < cost:
		return false
	gold -= cost
	shop_levels[id] = shop_level(id) + 1
	_sync_permanents_from_shop()
	save_game()
	meta_changed.emit()
	return true

func is_loadout_unlocked(id: String) -> bool:
	return id in unlocked_loadouts

func can_unlock_loadout(id: String) -> bool:
	if is_loadout_unlocked(id):
		return false
	var kit: Dictionary = LOADOUTS.get(id, {})
	if kit.is_empty():
		return false
	if sectors_cleared < int(kit.get("unlock_clears", 0)):
		return false
	return gold >= int(kit.get("unlock_gold", 0))

func unlock_loadout(id: String) -> bool:
	if is_loadout_unlocked(id):
		return true
	if not can_unlock_loadout(id):
		return false
	var kit: Dictionary = LOADOUTS.get(id, {})
	var price := int(kit.get("unlock_gold", 0))
	if price > 0:
		gold -= price
	unlocked_loadouts.append(id)
	save_game()
	meta_changed.emit()
	return true

func equip_loadout(id: String) -> bool:
	if not is_loadout_unlocked(id):
		return false
	if not LOADOUTS.has(id):
		return false
	selected_loadout = id
	save_game()
	meta_changed.emit()
	return true

func is_sector_unlocked(id: String) -> bool:
	var sec: Dictionary = SECTORS.get(id, {})
	if sec.is_empty():
		return false
	# Linear route: clear the previous sector to open the next one. Clearing
	# the same sector twice never advances the route.
	if id == "overtime":
		return sectors_cleared >= int(sec.get("unlock_clears", 0))
	var order := int(sec.get("order", 0))
	if order <= 0:
		return true  # sector_1 is always open
	return ("sector_%d" % order) in cleared_sectors

## Debug / cheat: mark every story sector cleared so the whole map is open.
func unlock_all_sectors() -> void:
	for id in SECTORS:
		if id.begins_with("sector_") and not id in cleared_sectors:
			cleared_sectors.append(id)
	sectors_cleared = cleared_sectors.size()

func select_sector(id: String) -> bool:
	if not is_sector_unlocked(id):
		return false
	if not SECTORS.has(id):
		return false
	selected_sector = id
	save_game()
	meta_changed.emit()
	return true

func get_sector_list() -> Array:
	var ids: Array = SECTORS.keys()
	ids.sort_custom(func(a, b):
		return int(SECTORS[a].get("order", 0)) < int(SECTORS[b].get("order", 0))
	)
	return ids

func get_loadout_list() -> Array:
	return ["default", "fortress", "raider", "destroyer"]

func get_shop_list() -> Array:
	return ["damage", "fire_rate", "health", "speed", "autorepair", "plasma_arc", "shield"]

## HP restored after each cleared wave (AUTOREPAIR shop line; 0 = off).
func autorepair_per_wave() -> int:
	return int(float(SHOP_CATALOG["autorepair"]["per_level"]) * int(shop_levels.get("autorepair", 0)))

func slot_path(index: int) -> String:
	return SLOT_PATH_FMT % clampi(index, 0, MAX_SLOTS - 1)


func has_active_profile() -> bool:
	return active_slot >= 0 and active_slot < MAX_SLOTS and bool(_slot_used[active_slot])


func is_slot_used(index: int) -> bool:
	if index < 0 or index >= MAX_SLOTS:
		return false
	return bool(_slot_used[index])


func slot_display_name(index: int) -> String:
	if index < 0 or index >= MAX_SLOTS:
		return "PLAYER?"
	return str(_slot_names[index])


## Summaries for the pilot-select UI. Peeks each used slot file for gold/score/clears.
func get_slot_summaries() -> Array:
	var out: Array = []
	for i in MAX_SLOTS:
		var used := bool(_slot_used[i])
		var entry := {
			"index": i,
			"name": str(_slot_names[i]),
			"used": used,
			"gold": 0,
			"best_score": 0,
			"sectors_cleared": 0,
		}
		if used:
			var cfg := ConfigFile.new()
			if cfg.load(slot_path(i)) == OK:
				entry["gold"] = int(cfg.get_value("meta", "gold", 0))
				entry["best_score"] = int(cfg.get_value("meta", "best_score", 0))
				var cleared = cfg.get_value("meta", "cleared_sectors", [])
				if cleared is Array and not cleared.is_empty():
					entry["sectors_cleared"] = cleared.size()
				else:
					entry["sectors_cleared"] = int(cfg.get_value("meta", "sectors_cleared", 0))
		out.append(entry)
	return out


## Load an occupied slot into runtime. Empty slots must use create_slot().
func select_slot(index: int) -> bool:
	if index < 0 or index >= MAX_SLOTS:
		return false
	if not bool(_slot_used[index]):
		return false
	if not _load_slot_file(index):
		# Corrupt / missing file — treat as empty so the player can recreate.
		_slot_used[index] = false
		_save_profiles_index()
		return false
	active_slot = index
	profile_name = str(_slot_names[index])
	_save_profiles_index()
	meta_changed.emit()
	return true


## Start a fresh save in an empty (or force-overwrite) slot.
func create_slot(index: int) -> bool:
	if index < 0 or index >= MAX_SLOTS:
		return false
	_apply_fresh_meta()
	active_slot = index
	profile_name = str(_slot_names[index])
	_slot_used[index] = true
	save_game()
	_save_profiles_index()
	meta_changed.emit()
	return true


## Wipe a slot permanently. Clears runtime if it was the active pilot.
func delete_slot(index: int) -> void:
	if index < 0 or index >= MAX_SLOTS:
		return
	var path := slot_path(index)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_slot_used[index] = false
	_slot_names[index] = DEFAULT_SLOT_NAMES[index]
	if active_slot == index:
		active_slot = -1
		profile_name = ""
		_apply_fresh_meta()
	if _preferred_slot == index:
		_preferred_slot = -1
	_save_profiles_index()
	meta_changed.emit()


## Leave the active pilot without deleting (return to profile select).
## Does not rewrite the profiles index — last pilot stays preferred for next boot.
func clear_active_profile() -> void:
	active_slot = -1
	profile_name = ""
	_apply_fresh_meta()
	meta_changed.emit()


## Boot / first-run: load last used pilot, else PLAYER1, else first used, else create PLAYER1.
## Returns true when a profile is active afterward.
func try_restore_active_profile() -> bool:
	if has_active_profile():
		return true
	var preferred := _preferred_slot
	if preferred >= 0 and preferred < MAX_SLOTS and bool(_slot_used[preferred]):
		if select_slot(preferred):
			return true
	# Explicit PLAYER1 default (slot 0).
	if bool(_slot_used[0]):
		if select_slot(0):
			return true
	for i in MAX_SLOTS:
		if bool(_slot_used[i]) and select_slot(i):
			return true
	# Fresh install / all empty — start PLAYER1 without forcing the picker.
	return create_slot(0)


func save_game() -> void:
	if active_slot < 0 or active_slot >= MAX_SLOTS:
		return
	var config := ConfigFile.new()
	_write_meta_to_config(config)
	config.save(slot_path(active_slot))
	_slot_used[active_slot] = true
	_save_profiles_index()


## Load active slot (or re-load after external change). Prefer select_slot().
func load_game() -> void:
	if active_slot < 0 or active_slot >= MAX_SLOTS:
		return
	if not bool(_slot_used[active_slot]):
		return
	_load_slot_file(active_slot)


## Debug / tests: wipe active pilot progress in place (slot stays used).
func reset_all_progress() -> void:
	if active_slot < 0:
		_apply_fresh_meta()
		meta_changed.emit()
		return
	var name_keep := profile_name
	_apply_fresh_meta()
	profile_name = name_keep
	save_game()
	meta_changed.emit()


func _apply_fresh_meta() -> void:
	gold = 0
	permanent_max_health = 0
	permanent_move_speed = 0.0
	best_score = 0
	sectors_cleared = 0
	cleared_sectors = []
	difficulty = 1
	selected_sector = "sector_1"
	selected_loadout = "default"
	unlocked_loadouts = ["default"]
	shop_levels = {
		"damage": 0, "fire_rate": 0, "health": 0, "speed": 0,
		"autorepair": 0, "plasma_arc": 0, "shield": 0,
	}
	_sync_permanents_from_shop()


func _write_meta_to_config(config: ConfigFile) -> void:
	config.set_value("meta", "gold", gold)
	config.set_value("meta", "permanent_max_health", permanent_max_health)
	config.set_value("meta", "permanent_move_speed", permanent_move_speed)
	config.set_value("meta", "best_score", best_score)
	config.set_value("meta", "sectors_cleared", sectors_cleared)
	config.set_value("meta", "cleared_sectors", cleared_sectors)
	config.set_value("meta", "difficulty", difficulty)
	config.set_value("meta", "selected_sector", selected_sector)
	config.set_value("meta", "selected_loadout", selected_loadout)
	config.set_value("meta", "unlocked_loadouts", unlocked_loadouts)
	config.set_value("meta", "shop_damage", int(shop_levels.get("damage", 0)))
	config.set_value("meta", "shop_fire_rate", int(shop_levels.get("fire_rate", 0)))
	config.set_value("meta", "shop_health", int(shop_levels.get("health", 0)))
	config.set_value("meta", "shop_speed", int(shop_levels.get("speed", 0)))
	config.set_value("meta", "shop_autorepair", int(shop_levels.get("autorepair", 0)))
	config.set_value("meta", "shop_plasma_arc", int(shop_levels.get("plasma_arc", 0)))
	config.set_value("meta", "shop_shield", int(shop_levels.get("shield", 0)))
	config.set_value("meta", "profile_name", profile_name)


func _load_slot_file(index: int) -> bool:
	var config := ConfigFile.new()
	if config.load(slot_path(index)) != OK:
		return false
	_read_meta_from_config(config)
	profile_name = str(_slot_names[index])
	return true


func _read_meta_from_config(config: ConfigFile) -> void:
	gold = int(config.get_value("meta", "gold", 0))
	permanent_max_health = int(config.get_value("meta", "permanent_max_health", 0))
	permanent_move_speed = float(config.get_value("meta", "permanent_move_speed", 0.0))
	best_score = int(config.get_value("meta", "best_score", 0))
	sectors_cleared = int(config.get_value("meta", "sectors_cleared", 0))
	var cleared = config.get_value("meta", "cleared_sectors", [])
	if cleared is Array:
		cleared_sectors = cleared.duplicate()
	else:
		cleared_sectors = []
	# Migration: old saves only had a clear count — backfill the route so
	# previously earned unlocks survive.
	if cleared_sectors.is_empty():
		for i in sectors_cleared:
			var sid := "sector_%d" % (i + 1)
			if SECTORS.has(sid):
				cleared_sectors.append(sid)
	sectors_cleared = cleared_sectors.size()
	difficulty = int(config.get_value("meta", "difficulty", 1))
	# Migration: pre-3-level saves stored a bool easy_mode.
	var old_easy := bool(config.get_value("meta", "easy_mode", false))
	if old_easy and not config.has_section_key("meta", "difficulty"):
		difficulty = 0
	difficulty = clampi(difficulty, 0, 2)
	selected_sector = str(config.get_value("meta", "selected_sector", "sector_1"))
	selected_loadout = str(config.get_value("meta", "selected_loadout", "default"))
	var unlocked = config.get_value("meta", "unlocked_loadouts", ["default"])
	if unlocked is Array:
		unlocked_loadouts = unlocked.duplicate()
	else:
		unlocked_loadouts = ["default"]
	if not "default" in unlocked_loadouts:
		unlocked_loadouts.append("default")
	shop_levels = {
		"damage": int(config.get_value("meta", "shop_damage", 0)),
		"fire_rate": int(config.get_value("meta", "shop_fire_rate", 0)),
		"health": int(config.get_value("meta", "shop_health", 0)),
		"speed": int(config.get_value("meta", "shop_speed", 0)),
		"autorepair": int(config.get_value("meta", "shop_autorepair", 0)),
		"plasma_arc": int(config.get_value("meta", "shop_plasma_arc", 0)),
		"shield": int(config.get_value("meta", "shop_shield", 0)),
	}
	# Migrate legacy permanent_* into shop levels if shops empty but permanents set
	var legacy_dmg := int(config.get_value("meta", "permanent_damage", 0))
	var legacy_rate := float(config.get_value("meta", "permanent_fire_rate", 0.0))
	if shop_level("damage") == 0 and legacy_dmg > 0:
		shop_levels["damage"] = mini(legacy_dmg, shop_max_level("damage"))
	if shop_level("fire_rate") == 0 and legacy_rate > 0.0:
		shop_levels["fire_rate"] = mini(int(round(legacy_rate / 0.15)), shop_max_level("fire_rate"))
	if shop_level("health") == 0 and permanent_max_health > 0:
		shop_levels["health"] = mini(int(permanent_max_health / 12), shop_max_level("health"))
	if shop_level("speed") == 0 and permanent_move_speed > 0.0:
		shop_levels["speed"] = mini(int(round(permanent_move_speed / 10.0)), shop_max_level("speed"))
	_sync_permanents_from_shop()
	if not SECTORS.has(selected_sector):
		selected_sector = "sector_1"
	if not is_sector_unlocked(selected_sector):
		selected_sector = "sector_1"
	if not LOADOUTS.has(selected_loadout) or not is_loadout_unlocked(selected_loadout):
		selected_loadout = "default"


func _load_profiles_index() -> void:
	_slot_used = [false, false, false]
	_slot_names = DEFAULT_SLOT_NAMES.duplicate()
	_preferred_slot = -1
	var cfg := ConfigFile.new()
	if cfg.load(PROFILES_PATH) != OK:
		# Also mark slots used if files exist (index missing but data present).
		for i in MAX_SLOTS:
			if FileAccess.file_exists(slot_path(i)):
				_slot_used[i] = true
		# Prefer PLAYER1 when only recovering files.
		if bool(_slot_used[0]):
			_preferred_slot = 0
		else:
			for i in MAX_SLOTS:
				if bool(_slot_used[i]):
					_preferred_slot = i
					break
		return
	_preferred_slot = int(cfg.get_value("profiles", "active_slot", -1))
	for i in MAX_SLOTS:
		var key := "slot_%d" % i
		_slot_used[i] = bool(cfg.get_value("profiles", key + "_used", false))
		var n := str(cfg.get_value("profiles", key + "_name", DEFAULT_SLOT_NAMES[i]))
		if n.strip_edges() == "":
			n = DEFAULT_SLOT_NAMES[i]
		_slot_names[i] = n
		# File present but index says empty → recover
		if not _slot_used[i] and FileAccess.file_exists(slot_path(i)):
			_slot_used[i] = true
		# Index says used but no file → empty
		if _slot_used[i] and not FileAccess.file_exists(slot_path(i)):
			_slot_used[i] = false
	# Stale preferred (deleted) — fall back next in try_restore.
	if _preferred_slot >= 0 and _preferred_slot < MAX_SLOTS and not bool(_slot_used[_preferred_slot]):
		_preferred_slot = -1


func _save_profiles_index() -> void:
	var cfg := ConfigFile.new()
	# Keep last real pilot as preferred when temporarily cleared for SWITCH PILOT.
	var store_slot := active_slot
	if store_slot < 0:
		store_slot = _preferred_slot
	cfg.set_value("profiles", "active_slot", store_slot)
	if active_slot >= 0:
		_preferred_slot = active_slot
	for i in MAX_SLOTS:
		var key := "slot_%d" % i
		cfg.set_value("profiles", key + "_used", bool(_slot_used[i]))
		cfg.set_value("profiles", key + "_name", str(_slot_names[i]))
	cfg.save(PROFILES_PATH)


## One-shot: legacy single save + pre-rename paths → slot 0 (PLAYER1).
func _migrate_legacy_user_save() -> void:
	if FileAccess.file_exists(PROFILES_PATH):
		return
	for i in MAX_SLOTS:
		if FileAccess.file_exists(slot_path(i)):
			return

	var source_path := ""
	if FileAccess.file_exists(LEGACY_SAVE_PATH):
		source_path = LEGACY_SAVE_PATH
	else:
		var candidates: PackedStringArray = []
		var old_custom := OS.get_environment("APPDATA")
		if old_custom != "":
			candidates.append(old_custom.path_join("NeonStride/neon_stride_save.cfg"))
			candidates.append(old_custom.path_join("NebulonStrike/neon_stride_save.cfg"))
			candidates.append(old_custom.path_join("NebulonStrike/nebulon_strike_save.cfg"))
		var appdata := OS.get_environment("APPDATA")
		if appdata != "":
			candidates.append(appdata.path_join("Godot/app_userdata/Neon Stride/neon_stride_save.cfg"))
		var home := OS.get_environment("HOME")
		if home != "":
			candidates.append(home.path_join(".local/share/godot/app_userdata/Neon Stride/neon_stride_save.cfg"))
			# Linux custom user dir
			candidates.append(home.path_join(".local/share/NebulonStrike/nebulon_strike_save.cfg"))
		for legacy in candidates:
			if legacy != "" and FileAccess.file_exists(legacy):
				source_path = legacy
				break

	if source_path == "":
		return

	var src := FileAccess.open(source_path, FileAccess.READ)
	if src == null:
		return
	var bytes: PackedByteArray = src.get_buffer(src.get_length())
	src.close()
	var dst_path := slot_path(0)
	var dst := FileAccess.open(dst_path, FileAccess.WRITE)
	if dst == null:
		return
	dst.store_buffer(bytes)
	dst.close()

	_slot_used = [true, false, false]
	_slot_names = DEFAULT_SLOT_NAMES.duplicate()
	_preferred_slot = 0  # boot into migrated PLAYER1
	active_slot = -1
	_save_profiles_index()
	# Drop old single-file so we don't re-migrate / double-read.
	if source_path == LEGACY_SAVE_PATH and FileAccess.file_exists(LEGACY_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LEGACY_SAVE_PATH))
	print("[GameManager] Migrated legacy save → ", dst_path)
