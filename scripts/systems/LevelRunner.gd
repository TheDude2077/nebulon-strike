extends Node

## Plays authored sectors: waves → portals → boss (or endless Overtime).
##
## Level authoring uses WaveCatalog.SectorKit — HP and speeds come from the kind
## catalog (shots-to-kill × base bolt). Patterns only need kind + count + lane.
##
##   var k = WaveCatalog.kit(2)
##   k.wave("WAVE 1", k.wall("drone", 6) + k.before_tank() + k.pairs("shield", 1))
##
## On build, each wave logs: enemy count, HP-shots, pressure, ~clear time.
## Toggle WaveCatalog.log_budgets = false to silence.

const WaveCatalog = preload("res://scripts/systems/WaveCatalog.gd")
const ArenaHazardScr = preload("res://scripts/systems/ArenaHazard.gd")
const SectorKitScr = preload("res://scripts/systems/SectorKit.gd")
const CampaignScr = preload("res://scripts/systems/Campaign.gd")

signal step_started(index: int, total: int, label: String)
signal level_failed

@export var enemy_scene: PackedScene
@export var boss_scene: PackedScene
@export var portal_scene: PackedScene

## Symmetric spawn band — lives in Playfield (Playfield.LANE_MIN/Playfield.LANE_MAX), scaled to the arena.

var world: Node2D
var player: Node2D
var _running: bool = false
var _step_index: int = 0
var _alive_enemies: int = 0
var _waiting_for_clear: bool = false
var _portal_pending: bool = false
var _boss_active: bool = false
var _boss_defeated: bool = false
var _sector_id: String = "sector_1"
var _overtime_wave: int = 0
## Generation token — incremented on start/stop so a stale coroutine from a
## previous run cannot keep spawning after Retry.
var _run_id: int = 0

var steps: Array = []

func _ready() -> void:
	# Explicit — parent Main is ALWAYS for pause UI; we must freeze with the tree.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# Do not build a sector here: wave authoring prints [WaveBudget] lines, and
	# start_level() / start_boss_practice() rebuild steps for the real run.

func start_level(world_node: Node2D, player_node: Node2D, sector_id: String = "") -> void:
	world = world_node
	player = player_node
	_sector_id = sector_id if sector_id != "" else GameManager.selected_sector
	if _sector_id == "":
		_sector_id = "sector_1"
	_run_id += 1
	_running = true
	_step_index = 0
	_alive_enemies = 0
	_waiting_for_clear = false
	_portal_pending = false
	_boss_active = false
	_boss_defeated = false
	_overtime_wave = 0
	_build_sector(_sector_id)
	_clear_entities()
	_run_next_step()

## Skip waves — jump straight to a boss fight (Boss Practice menu).
func start_boss_practice(world_node: Node2D, player_node: Node2D, boss_id: String) -> void:
	world = world_node
	player = player_node
	_sector_id = "practice"
	_run_id += 1
	_running = true
	_step_index = 0
	_alive_enemies = 0
	_waiting_for_clear = false
	_portal_pending = false
	_boss_active = false
	_boss_defeated = false
	_overtime_wave = 0
	var bid := boss_id.to_lower()
	if not WaveCatalog.BOSS.has(bid):
		bid = "overseer"
	var bname := WaveCatalog.boss_label(bid)
	steps = [
		{"type": "intro", "label": "BOSS PRACTICE", "delay": 0.7},
		{"type": "delay", "label": "WARNING — %s" % bname, "delay": 0.9},
		{
			"type": "boss",
			"label": "BOSS — %s" % bname,
			"hp": WaveCatalog.boss_hp(bid),
			"name": bname,
		},
	]
	_clear_entities()
	_run_next_step()

func stop_level() -> void:
	_run_id += 1
	_running = false
	_waiting_for_clear = false
	_portal_pending = false
	_boss_active = false
	_clear_entities()

func _is_current(id: int) -> bool:
	return _running and GameManager.is_running and id == _run_id

func register_spawned_enemy(enemy: Node) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	_alive_enemies += 1
	if enemy.has_signal("died") and not enemy.died.is_connected(_on_enemy_gone):
		enemy.died.connect(_on_enemy_gone)

func _build_sector(id: String) -> void:
	steps = CampaignScr.steps_for(id)


func _await_seconds(seconds: float) -> bool:
	var id := _run_id
	if seconds <= 0.0:
		return _is_current(id)
	await get_tree().create_timer(seconds, false).timeout
	return _is_current(id)

func _clear_entities() -> void:
	if world == null:
		return
	for child in world.get_children():
		if child.is_in_group("enemies") or child.is_in_group("powerup_gates") \
				or child.is_in_group("destructible") or child.is_in_group("enemy_projectiles") \
				or child.is_in_group("player_projectiles") or child.is_in_group("hazards") \
				or child.is_in_group("persistent_hazards") \
				or child.is_in_group("player_afterimages"):
			child.queue_free()

func _run_next_step() -> void:
	var id := _run_id
	if not _is_current(id):
		return
	if _step_index >= steps.size():
		_finish_win()
		return

	var step: Dictionary = steps[_step_index]
	var label := str(step.get("label", "STEP"))
	step_started.emit(_step_index + 1, steps.size(), label)
	GameManager.wave_changed.emit(_step_index + 1, steps.size(), label)

	match str(step.get("type", "")):
		"intro", "delay":
			var d := float(step.get("delay", 1.0))
			if str(step.get("label", "")).begins_with("WARNING"):
				Sfx.play("alarm")
			if not await _await_seconds(d):
				return
			_step_index += 1
			_run_next_step()
		"wave":
			await _do_wave(step)
			if not _is_current(id):
				return
			_step_index += 1
			_run_next_step()
		"persistent_hazard":
			_spawn_hazard(step, true)
			_step_index += 1
			_run_next_step()
		"portal":
			await _do_portals(step)
			if not _is_current(id):
				return
			_step_index += 1
			_run_next_step()
		"boss":
			await _spawn_boss(step)
		"endless":
			await _run_overtime()
		_:
			_step_index += 1
			_run_next_step()

func _do_wave(step: Dictionary) -> void:
	var gap := float(step.get("gap", 0.5))
	var spread := bool(step.get("spread", false))
	var units: Array = step.get("units", [])

	if units.is_empty():
		units = _legacy_units(step)

	_alive_enemies = 0
	_waiting_for_clear = true
	var id := _run_id

	var count := units.size()
	for i in count:
		if not _is_current(id):
			return
		var spec: Dictionary = units[i]
		if spec.has("_pause"):
			if not await _await_seconds(float(spec["_pause"])):
				return
			continue

		if spec.has("hazard"):
			_spawn_hazard(spec)
			var hazard_next_is_pause := i + 1 < count and units[i + 1] is Dictionary and (units[i + 1] as Dictionary).has("_pause")
			if not hazard_next_is_pause:
				if not await _await_seconds(gap):
					return
			continue

		var enemy: Node = _make_enemy_from_spec(spec)
		if enemy == null:
			continue
		var x: float = float(spec.get("x", _pick_x(i, count, spread)))
		x = clampf(x, Playfield.LEFT_BOUND + 16.0, Playfield.RIGHT_BOUND - 16.0)
		var spawn_y := Playfield.SPAWN_Y + float(spec.get("y", 0.0))
		# Pre-place BEFORE add_child. Entering at (0,0) sits on the auto-fire column
		# and ghost-hits bolts that pass through the arena center (common when idle).
		if enemy is Node2D:
			(enemy as Node2D).position = Vector2(x, spawn_y)
		# Must enter tree before setup_kind so @onready visuals exist
		world.add_child(enemy)
		_configure_enemy(enemy, spec)
		if enemy is Node2D:
			(enemy as Node2D).global_position = Vector2(x, spawn_y)
		if "kind" in enemy and str(enemy.get("kind")) == "zigzag":
			if "_base_x" in enemy:
				enemy.set("_base_x", x)
		if "kind" in enemy and str(enemy.get("kind")) == "tesla":
			if "_spawn_y_offset" in enemy:
				enemy.set("_spawn_y_offset", spawn_y - Playfield.SPAWN_Y)
		_alive_enemies += 1
		if enemy.has_signal("died"):
			enemy.died.connect(_on_enemy_gone)

		# Skip extra gap when the next entry is an authored pause
		var next_is_pause := i + 1 < count and units[i + 1] is Dictionary and (units[i + 1] as Dictionary).has("_pause")
		if not next_is_pause:
			if not await _await_seconds(gap):
				return

	while _is_current(id) and _alive_enemies > 0:
		await get_tree().process_frame

	_waiting_for_clear = false
	if not _is_current(id):
		return
	if not await _await_seconds(0.55):
		return
	# Hazards are wave-local — sweep them so the arena resets for the next step.
	_clear_hazards()
	# AUTOREPAIR shop line: a little HP back between waves, never during one.
	_apply_autorepair()

func _apply_autorepair() -> void:
	if player == null or not is_instance_valid(player) or not GameManager.is_running:
		return
	var heal_n := GameManager.autorepair_per_wave()
	if heal_n <= 0:
		return
	if "is_dead" in player and player.is_dead:
		return
	if player.has_method("heal"):
		player.heal(float(heal_n))
		var main := get_tree().current_scene
		if main and main.has_method("spawn_float_text"):
			main.spawn_float_text(player.global_position + Vector2(0, -30), "REPAIR +%d" % heal_n, Color(0.5, 1.2, 0.7))

func _clear_hazards() -> void:
	for n in get_tree().get_nodes_in_group("hazards"):
		if is_instance_valid(n) and not n.is_in_group("persistent_hazards"):
			n.queue_free()

## Persistent hazards (sector-long black holes / debris fields) — removed on boss start.
func _clear_persistent_hazards() -> void:
	for n in get_tree().get_nodes_in_group("persistent_hazards"):
		if is_instance_valid(n):
			n.queue_free()

func _spawn_hazard(spec: Dictionary, persistent: bool = false) -> Node:
	if world == null:
		return null
	var hazard: Node = ArenaHazardScr.new()
	if hazard == null:
		return null
	var htype := str(spec.get("hazard", "debris"))
	var x := clampf(float(spec.get("x", 0.0)), Playfield.LEFT_BOUND + 24.0, Playfield.RIGHT_BOUND - 24.0)
	var params := {
		"x_drift": float(spec.get("x_drift", 0.0)),
		"speed": float(spec.get("speed", 90.0)),
		"size": float(spec.get("size", 1.0)),
		"y": float(spec.get("y", Playfield.SPAWN_Y if htype in ["debris", "apex_laser"] else 40.0)),
		"radius": float(spec.get("radius", 130.0)),
		"strength": float(spec.get("strength", 360.0)),
		"interval": float(spec.get("interval", 1.8)),
		"persistent": persistent,
		"dx": float(spec.get("dx", 1.0)),
		"dy": float(spec.get("dy", 0.25)),
		"drift": float(spec.get("drift", 55.0)),
	}
	# Only forward when authored — ArenaHazard treats a missing key as its default.
	if spec.has("cap"):
		params["cap"] = float(spec["cap"])
	if spec.has("duration"):
		params["duration"] = float(spec["duration"])
	var hpos := Vector2(x, float(params["y"]))
	if hazard is Node2D:
		(hazard as Node2D).position = hpos
	world.add_child(hazard)
	if hazard.has_method("setup"):
		hazard.setup(htype, params)
	if hazard is Node2D:
		(hazard as Node2D).global_position = hpos
	return hazard

func _legacy_units(step: Dictionary) -> Array:
	## Fallback for old {count, hp, speed} wave dicts — prefer kit patterns.
	var k = WaveCatalog.kit(1)
	var count := int(step.get("count", 3))
	var fast_chance := float(step.get("fast_chance", 0.0))
	var out: Array = []
	for _i in count:
		if fast_chance > 0.0 and randf() < fast_chance:
			out.append(k.unit("fast", randf_range(Playfield.LANE_MIN, Playfield.LANE_MAX)))
		else:
			out.append(k.unit("drone", randf_range(Playfield.LANE_MIN, Playfield.LANE_MAX)))
	return out

func _run_overtime() -> void:
	_overtime_wave = 0
	var id := _run_id
	while _is_current(id):
		_overtime_wave += 1
		var label := "OT WAVE %d" % _overtime_wave
		step_started.emit(_overtime_wave, 0, label)
		GameManager.wave_changed.emit(_overtime_wave, 0, label)
		GameManager.score += 5

		var units := _overtime_units(_overtime_wave)
		# OT sector ramps gap to the game's density floor (0.19 = S5 max).
		var ot_gap := maxf(0.19, 0.48 - _overtime_wave * 0.018)
		await _do_wave({
			"units": units,
			"gap": ot_gap,
			"spread": _overtime_wave % 2 == 0,
			"label": label,
		})
		if not _is_current(id):
			return

		if _overtime_wave % 3 == 0:
			await _do_portals({"label": "CHOOSE UPGRADE"})
			if not _is_current(id):
				return

func _overtime_units(wave: int) -> Array:
	return CampaignScr.overtime_units(wave)


func _make_enemy_from_spec(_spec: Dictionary) -> Node:
	if enemy_scene == null:
		return null
	return enemy_scene.instantiate()

func _configure_enemy(enemy: Node, spec: Dictionary) -> void:
	if enemy == null:
		return
	var kind := str(spec.get("kind", "drone"))
	if not WaveCatalog.has_kind(kind):
		push_error("LevelRunner: unknown kind '%s' — refusing spawn" % kind)
		enemy.queue_free()
		return
	# Prefer authored hp/speed; fall back to catalog if missing
	var hp := float(spec.get("hp", WaveCatalog.hp_for(kind)))
	var spd := float(spec.get("speed", WaveCatalog.kit(1).speed_of(kind)))
	if enemy.has_method("setup_kind"):
		enemy.setup_kind(kind, hp, spd)
	elif enemy.has_method("setup"):
		enemy.setup(hp, spd)

func _pick_x(i: int, count: int, spread: bool) -> float:
	if spread:
		var side := -1.0 if i % 2 == 0 else 1.0
		var lo := Playfield.LANE_MAX * 0.24
		var hi := Playfield.LANE_MAX * 0.88
		return side * randf_range(lo, hi)
	var t := 0.0 if count <= 1 else float(i) / float(count - 1)
	return lerpf(Playfield.LANE_MIN, Playfield.LANE_MAX, t) + randf_range(-20.0, 20.0)

func _on_enemy_gone() -> void:
	_alive_enemies = maxi(0, _alive_enemies - 1)

# =============================================================================
# Portals & boss
# =============================================================================

func _do_portals(step: Dictionary) -> void:
	if portal_scene == null:
		return

	_portal_pending = true
	GameManager.portal_choice_taken = false

	# Prefer left/center/right (3-way); choices[]; or legacy left/right pair.
	var types: Array = []
	if step.has("choices") and step["choices"] is Array:
		for t in step["choices"]:
			types.append(str(t))
	elif step.has("center") or step.has("mid"):
		types = [
			str(step.get("left", "damage")),
			str(step.get("center", step.get("mid", "fire_rate"))),
			str(step.get("right", "health")),
		]
	elif step.has("left") or step.has("right"):
		types = [str(step.get("left", "damage")), str(step.get("right", "fire_rate"))]
	# No authored picks → fully random trio.
	if types.is_empty():
		types = SectorKitScr.random_portal_trio()
	if types.size() > 3:
		types = types.slice(0, 3)

	types = _sanitize_portal_types(types)

	# Symmetric X lanes inside wide bounds (3-wide for choice clarity)
	var xs: Array = [-Playfield.LANE_MAX * 0.72, 0.0, Playfield.LANE_MAX * 0.72]
	if types.size() == 2:
		xs = [-Playfield.LANE_MAX * 0.6, Playfield.LANE_MAX * 0.6]
	elif types.size() == 1:
		xs = [0.0]

	var gates: Array = []
	for i in types.size():
		var gate: Node2D = portal_scene.instantiate()
		var gx := float(xs[i])
		gate.position = Vector2(gx, Playfield.PORTAL_Y)
		world.add_child(gate)
		gate.global_position = Vector2(gx, Playfield.PORTAL_Y)
		if gate.has_method("configure"):
			gate.configure(str(types[i]))
		gates.append(gate)

	var chosen := false
	var on_collect := func(_t: String):
		chosen = true
		GameManager.portal_choice_taken = true
		Sfx.play("portal")
	for gate in gates:
		if gate.has_signal("collected"):
			gate.collected.connect(on_collect)

	var timeout := 8.0
	var id := _run_id
	while _is_current(id) and not chosen and timeout > 0.0:
		timeout -= get_process_delta_time()
		if GameManager.portal_choice_taken:
			chosen = true
			break
		var any_alive := false
		for gate in gates:
			if is_instance_valid(gate):
				any_alive = true
				break
		if not any_alive:
			break
		await get_tree().process_frame

	for gate in gates:
		if is_instance_valid(gate):
			gate.queue_free()

	_portal_pending = false
	if not _is_current(id):
		return
	if not await _await_seconds(0.4):
		return

func _sanitize_portal_types(types: Array) -> Array:
	## Retire old ids, re-roll maxed REACH lanes, and always return 3 unique
	## options (legacy dicts may contain duplicates).
	if player == null:
		return types
	var weapon: Node = player.get_node_or_null("Weapon")
	var range_maxed: bool = false
	if weapon != null and weapon.has_method("is_range_maxed"):
		range_maxed = weapon.is_range_maxed()
	var pool := ["damage", "fire_rate", "health", "speed", "range"]
	var used := {}
	var out: Array = []
	for i in types.size():
		var t := str(types[i])
		if t == "pierce":
			t = "health"
		if (t == "range" and range_maxed) or used.has(t):
			t = ""
		if t == "":
			var alts: Array = []
			for alt in pool:
				if not (alt == "range" and range_maxed) and not used.has(alt):
					alts.append(alt)
			if alts.is_empty():
				alts = pool.duplicate()
			t = alts.pick_random()
		used[t] = true
		out.append(t)
	return out

func _spawn_boss(step: Dictionary) -> void:
	if boss_scene == null:
		_finish_win()
		return

	_boss_active = true
	_boss_defeated = false
	_alive_enemies = 1

	# Switch to boss bed (Main handles missing tracks gracefully).
	var main := get_tree().current_scene
	if main and main.has_method("set_boss_music"):
		main.set_boss_music()

	# Sector-long hazards step aside — boss fights stay readable.
	_clear_persistent_hazards()

	for child in world.get_children():
		if child.is_in_group("enemy_projectiles") or child.is_in_group("enemies"):
			if not child.is_in_group("boss"):
				child.queue_free()

	var boss: Node2D = boss_scene.instantiate()
	var spawn_y := -190.0
	if "SPAWN_Y" in boss:
		spawn_y = float(boss.get("SPAWN_Y"))
	# Pre-place — same origin ghost-hit risk as fodder if added at (0,0).
	boss.position = Vector2(0.0, spawn_y)
	world.add_child(boss)
	boss.global_position = Vector2(0.0, spawn_y)

	var bname := str(step.get("name", "OVERSEER"))
	var bid := bname.to_lower()
	if not WaveCatalog.has_boss(bid):
		push_error("LevelRunner: unknown boss '%s'" % bid)
		bid = "overseer"
		bname = "OVERSEER"
	# Configure pattern/theme before setup so labels are correct
	if boss.has_method("configure_boss"):
		boss.configure_boss(bid)
	elif boss.has_method("set_boss_name"):
		boss.set_boss_name(bname)

	var hp := float(step.get("hp", WaveCatalog.boss_hp(bname))) * GameManager.get_boss_hp_scale()
	if boss.has_method("setup"):
		boss.setup(hp)
	if boss.has_method("set_boss_name"):
		boss.set_boss_name(bname)

	if boss.has_signal("phase_changed"):
		boss.phase_changed.connect(_on_boss_phase.bind(bname.to_lower()))

	var id := _run_id
	while _is_current(id):
		if not is_instance_valid(boss):
			_boss_defeated = true
			break
		if "is_dead" in boss and boss.is_dead:
			_boss_defeated = true
			# Stay on this frame until multi-bang death FX finishes (or boss frees).
			while is_instance_valid(boss) and _is_current(id):
				if "death_fx_done" in boss and boss.death_fx_done:
					break
				await get_tree().process_frame
			break
		await get_tree().process_frame

	_boss_active = false
	_alive_enemies = 0

	if not _is_current(id):
		return

	if _boss_defeated or not is_instance_valid(boss):
		# Sweep any stragglers that spawned during the last frames.
		_detonate_remaining_mines()
		Sfx.play("victory")
		if main and main.has_method("flash_level_cleared"):
			main.flash_level_cleared()
		elif main and main.has_method("_flash_banner"):
			main._flash_banner("LEVEL CLEARED", 1.8)
		# Hold the clear banner 1–2s after explosions / boss gone, then end screen.
		if not await _await_seconds(1.6):
			return
		_finish_win()
	else:
		_finish_win()

func _on_boss_phase(phase: int, boss_id: String) -> void:
	var main := get_tree().current_scene
	if main and main.has_method("on_boss_phase"):
		main.on_boss_phase(phase, boss_id)


func _detonate_remaining_mines() -> void:
	if world == null:
		return
	for n in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(n) or n.is_in_group("boss"):
			continue
		if n.has_method("detonate_cinematic"):
			n.detonate_cinematic()
		else:
			n.queue_free()
	# Clear enemy bolts so the outro isn't still spraying the player.
	for n in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(n):
			n.queue_free()


func _finish_win() -> void:
	if not GameManager.is_running:
		return
	_running = false
	GameManager.end_run(true)
