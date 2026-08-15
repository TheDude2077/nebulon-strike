extends RefCounted
class_name CombatFx

## Shared combat helpers. Enemy bolts and bolt-dodge used to be copy-pasted
## in BasicEnemy, Boss, and (for the pre-place + launch dance) Weapon.

const ENEMY_PROJ_SCENE := preload("res://scenes/projectiles/EnemyProjectile.tscn")


## Spawn a hostile bolt already at `origin` (never flashes at 0,0).
## `style`: "" (boss default), "fodder", or "electric".
## Returns the projectile, or null if the world/scene is missing.
static func spawn_enemy_bolt(
		world: Node,
		origin: Vector2,
		dir: Vector2,
		spd: float,
		dmg: float,
		style: String = "",
		lifetime: float = -1.0
) -> Node2D:
	if world == null:
		return null
	var proj := ENEMY_PROJ_SCENE.instantiate() as Node2D
	if proj == null:
		return null
	if world is Node2D:
		proj.position = (world as Node2D).to_local(origin)
	else:
		proj.position = origin
	world.add_child(proj)
	proj.global_position = origin
	if not style.is_empty() and proj.has_method("set_style"):
		proj.call("set_style", style)
	if proj.has_method("launch"):
		if lifetime > 0.0:
			proj.call("launch", dir, spd, dmg, lifetime)
		else:
			proj.call("launch", dir, spd, dmg)
	return proj


## First player bolt heading at `host` within `range_px`, or null.
static func incoming_bolt_at(host: Node2D, range_px: float) -> Node2D:
	if host == null or not is_instance_valid(host):
		return null
	var tree := host.get_tree()
	if tree == null:
		return null
	for b in tree.get_nodes_in_group("player_projectiles"):
		if not is_instance_valid(b) or not (b is Node2D):
			continue
		var n := b as Node2D
		var to_me := host.global_position - n.global_position
		var dist := to_me.length()
		if dist > range_px or dist < 1.0:
			continue
		if not ("velocity" in n):
			continue
		var vel: Vector2 = n.get("velocity")
		if vel.length_squared() < 0.0001:
			continue
		if vel.normalized().dot(to_me / dist) < 0.6:
			continue
		return n
	return null


## Lane to slide into so `bolt` misses `host`. Clamped to the arena.
static func dodge_x_from_bolt(
		host: Node2D,
		bolt: Node2D,
		slide_min: float,
		slide_max: float,
		pad: float,
		min_sep: float
) -> float:
	var bolt_x := bolt.global_position.x
	var side := 1.0 if host.global_position.x >= bolt_x else -1.0
	var want := clampf(
		host.global_position.x + side * randf_range(slide_min, slide_max),
		Playfield.LEFT_BOUND + pad, Playfield.RIGHT_BOUND - pad
	)
	if absf(want - bolt_x) < min_sep:
		want = clampf(
			host.global_position.x - side * randf_range(slide_min, slide_max),
			Playfield.LEFT_BOUND + pad, Playfield.RIGHT_BOUND - pad
		)
	return want


## Body-check the player (shield-piercing). Returns true if a hit landed.
static func try_ram_player(host: Node2D, radius: float, dmg: float, knock: float = 0.0) -> bool:
	if host == null or not is_instance_valid(host) or GameManager.outro_active:
		return false
	var tree := host.get_tree()
	if tree == null:
		return false
	var p := tree.get_first_node_in_group("player") as Node2D
	if p == null or not is_instance_valid(p):
		return false
	if "is_dead" in p and bool(p.is_dead):
		return false
	if host.global_position.distance_to(p.global_position) >= radius:
		return false
	if p.has_method("take_damage"):
		p.take_damage(dmg, true)
	if knock > 0.0 and p.has_method("apply_external_force"):
		var bump := (p.global_position - host.global_position).normalized()
		if bump.length_squared() < 0.1:
			bump = Vector2.DOWN
		p.apply_external_force(bump * knock)
	return true
