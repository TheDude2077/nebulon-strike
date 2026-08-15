extends RefCounted
class_name EnemyKits

## Factory: kind id → kit instance.
const _Kit := preload("res://scripts/enemies/EnemyKit.gd")
const CombatFxScr := preload("res://scripts/systems/CombatFx.gd")
const ShipSpritesScr := preload("res://scripts/systems/ShipSprites.gd")


static func make(kind: String):
	match kind:
		"zigzag":
			return ZigzagKit.new()
		"shield":
			return ShieldKit.new()
		"splitter":
			return SplitterKit.new()
		"mini":
			return MineKit.new()
		"gunner":
			return GunnerKit.new()
		"burst_turret":
			return BurstKit.new()
		"spark":
			return SparkKit.new()
		"tesla":
			return TeslaKit.new()
		"grower":
			return GrowerKit.new()
		"diver":
			return DiverKit.new()
		"kamikaze":
			return KamikazeKit.new()
		_:
			return FodderKit.new()


class FodderKit extends _Kit:
	pass


class ZigzagKit extends _Kit:
	var zig_t: float = 0.0
	var zig_amp: float = 90.0
	var zig_rate: float = 2.8

	func setup(_host: CharacterBody2D, _hp: float, _spd: float) -> void:
		zig_t = randf() * TAU
		zig_amp = randf_range(70.0, 120.0)
		zig_rate = randf_range(2.4, 3.4)

	func physics(host: CharacterBody2D, delta: float) -> void:
		zig_t += delta * zig_rate
		var target_x: float = host._base_x + sin(zig_t) * zig_amp
		target_x = clampf(target_x, Playfield.LEFT_BOUND + 12.0, Playfield.RIGHT_BOUND - 12.0)
		host.global_position.x = move_toward(host.global_position.x, target_x, absf(host.speed) * 1.1 * delta)
		host.global_position.y += host.speed * delta


class ShieldKit extends _Kit:
	func setup(host: CharacterBody2D, _hp: float, _spd: float) -> void:
		host.max_shield = maxf(18.0, host.health * 0.7)
		host.shield_hp = host.max_shield


class SplitterKit extends _Kit:
	func setup(host: CharacterBody2D, _hp: float, _spd: float) -> void:
		host.splits_into = 2


class MineKit extends _Kit:
	var home_speed: float = 38.0
	var explode_r: float = 28.0

	func setup(host: CharacterBody2D, _hp: float, spd: float) -> void:
		host.is_split_child = true
		host.is_mine = true
		host.splits_into = 0
		host.damage_to_player = 16.0
		host.enemy_color = Color(1.1, 0.35, 0.95)
		home_speed = maxf(28.0, host.speed if host.speed > 0.0 else 36.0)
		explode_r = 28.0
		if spd <= 0.0:
			host.speed = 36.0
			home_speed = host.speed

	func physics(host: CharacterBody2D, _delta: float) -> void:
		var p := host.get_tree().get_first_node_in_group("player") as Node2D
		var dir := Vector2.DOWN
		if p and is_instance_valid(p):
			var dead := "is_dead" in p and bool(p.is_dead)
			if not dead:
				var to_p := p.global_position - host.global_position
				var dist := to_p.length()
				if dist < explode_r:
					host._explode_mine(p)
					return
				if dist > 2.0:
					dir = to_p / dist
		host.velocity = dir * home_speed + Vector2(0.0, home_speed * 0.22)
		host.move_and_slide()
		host.global_position.x = clampf(
			host.global_position.x, Playfield.LEFT_BOUND + 10.0, Playfield.RIGHT_BOUND - 10.0
		)

	func glow_color(_host: CharacterBody2D, glow_a: float) -> Color:
		return Color(1.5, 0.55, 1.35, glow_a)

	func spin(_host: CharacterBody2D, pulse: float) -> float:
		return pulse * 0.55

	func scale_mul(host: CharacterBody2D) -> float:
		return 1.0 + 0.03 * sin(host._pulse * 3.5)


class GunnerKit extends _Kit:
	func setup(host: CharacterBody2D, _hp: float, spd: float) -> void:
		host._can_shoot = true
		host._shot_interval = randf_range(1.85, 2.25)
		host._shot_cd = randf_range(0.85, 1.25)
		host._shot_damage = 9.0
		host._shot_speed = 165.0
		host._turret_offset = Vector2.ZERO
		host._turret_barrel_len = 16.0
		host.enemy_color = Color(1.05, 0.45, 0.25)
		if spd <= 0.0:
			host.speed = 48.0
			host._cruise_speed = host.speed

	func physics(host: CharacterBody2D, delta: float) -> void:
		super.physics(host, delta)
		host._update_gunner_shots(delta)
		host._aim_turret_visual()

	func turret_kind() -> String:
		return "gunner_turret"

	func can_shoot() -> bool:
		return true

	func glow_color(_host: CharacterBody2D, glow_a: float) -> Color:
		return Color(1.35, 0.85, 0.45, glow_a)


class BurstKit extends _Kit:
	func setup(host: CharacterBody2D, _hp: float, spd: float) -> void:
		host._can_shoot = true
		host._shot_interval = 0.0
		host._shot_cd = 0.0
		host._shot_damage = 8.0
		host._shot_speed = 155.0
		host._move_phase_t = randf_range(0.9, 1.35)
		host._turret_paused = false
		host._turret_offset = Vector2.ZERO
		host._turret_barrel_len = 20.0
		host.enemy_color = Color(1.15, 0.55, 0.2)
		if spd <= 0.0:
			host.speed = 42.0
			host._cruise_speed = host.speed

	func physics(host: CharacterBody2D, delta: float) -> void:
		host._update_burst_turret(delta)
		host._aim_turret_visual()

	func turret_kind() -> String:
		return "burst_turret_gun"

	func can_shoot() -> bool:
		return true

	func glow_color(_host: CharacterBody2D, glow_a: float) -> Color:
		return Color(1.35, 0.85, 0.45, glow_a)


class SparkKit extends _Kit:
	var zig_t: float = 0.0
	var zig_amp: float = 70.0
	var zig_rate: float = 3.8
	var blip_cd: float = 0.0
	var blip_x: float = 0.0
	var blip_until: float = 0.0

	func setup(host: CharacterBody2D, _hp: float, _spd: float) -> void:
		zig_amp = randf_range(55.0, 95.0)
		zig_rate = randf_range(3.4, 4.4)
		blip_cd = 0.0
		blip_until = 0.0
		host.enemy_color = Color(0.45, 0.85, 1.5)

	func physics(host: CharacterBody2D, delta: float) -> void:
		blip_until -= delta
		if blip_until > 0.0:
			host.global_position.x = move_toward(host.global_position.x, blip_x, 950.0 * delta)
		else:
			zig_t += delta * zig_rate
			var target_x: float = host._base_x + sin(zig_t) * zig_amp
			target_x = clampf(target_x, Playfield.LEFT_BOUND + 12.0, Playfield.RIGHT_BOUND - 12.0)
			host.global_position.x = move_toward(host.global_position.x, target_x, absf(host.speed) * 0.9 * delta)
		host.global_position.y += host.speed * delta
		blip_cd -= delta
		if blip_cd <= 0.0 and blip_until <= 0.0:
			var bolt := CombatFxScr.incoming_bolt_at(host, 120.0)
			if bolt:
				blip_cd = 2.0
				blip_x = CombatFxScr.dodge_x_from_bolt(host, bolt, 150.0, 210.0, 12.0, 120.0)
				blip_until = 0.11
				Sfx.play("hit", 0.6)


class TeslaKit extends _Kit:
	func setup(host: CharacterBody2D, _hp: float, spd: float) -> void:
		host._can_shoot = true
		host._shot_damage = 12.0
		host._tesla_state = "cruise"
		host._tesla_t = 0.0
		host.enemy_color = Color(0.25, 0.45, 0.9)
		if spd <= 0.0:
			host.speed = 30.0
			host._cruise_speed = host.speed

	func physics(host: CharacterBody2D, delta: float) -> void:
		host._update_tesla(delta)

	func glow_color(host: CharacterBody2D, glow_a: float) -> Color:
		var charge_k := 0.0
		if host._tesla_state == "charge":
			charge_k = 1.0 - (host._tesla_t / 0.9)
		elif host._tesla_state == "fire":
			charge_k = 1.0
		var a := 0.3 + 0.3 * charge_k + 0.14 * sin(host._pulse * 6.0)
		return Color(0.6, 1.25, 1.8, a)


class GrowerKit extends _Kit:
	const SPAWN_FRAC := 0.125
	const GROW_TIME := 6.0
	const SCALE_FLOOR := 0.55
	const SCALE_MAX := 1.9
	var scale_k: float = 1.0
	var label_t: float = 0.0

	func setup(host: CharacterBody2D, hp: float, _spd: float) -> void:
		host.max_health = maxf(200.0, hp)
		host.health = maxf(1.0, host.max_health * SPAWN_FRAC)
		scale_k = lerpf(SCALE_FLOOR, SCALE_MAX, host.health / host.max_health)
		host.enemy_color = Color(0.55, 1.2, 0.35)

	func physics(host: CharacterBody2D, delta: float) -> void:
		if host.health < host.max_health:
			host.health = minf(
				host.max_health,
				host.health + host.max_health * (1.0 - SPAWN_FRAC) / GROW_TIME * delta
			)
		var k := clampf(host.health / host.max_health, 0.0, 1.0)
		scale_k = lerpf(SCALE_FLOOR, SCALE_MAX, k)
		host._fit_hitbox_to_sprite(ShipSpritesScr.display_scale("grower") * scale_k)
		label_t += delta
		if label_t >= 0.2:
			label_t = 0.0
			host._update_hp_label()
		host.velocity = Vector2(0.0, host.speed)
		host.move_and_slide()

	func scale_mul(_host: CharacterBody2D) -> float:
		return scale_k * (1.0 + 0.05 * sin(_host._pulse * 5.0))

	func glow_color(_host: CharacterBody2D, glow_a: float) -> Color:
		return Color(0.6, 1.4, 0.55, glow_a)


class DiverKit extends _Kit:
	const WAIT_MAX := 1.6
	const DIVE_SPEED := 460.0
	const TELEGRAPH_AMP := 5.0
	const LOCK_TIME := 0.45
	const EXIT_MARGIN := 60.0
	var state: String = "descend"
	var t: float = 0.0
	var hold_y: float = -120.0
	var dir: Vector2 = Vector2.DOWN
	var hit_cd: float = 0.0

	func setup(host: CharacterBody2D, _hp: float, _spd: float) -> void:
		host.z_index = 10
		state = "descend"
		t = 0.0
		hold_y = randf_range(-150.0, -105.0)
		dir = Vector2.DOWN
		host.health = 0.0
		host.max_health = 0.0
		host.add_to_group("pass_through")
		host._no_leak_damage = true
		host.damage_to_player = 22.0
		host.enemy_color = Color(0.55, 0.45, 1.5)

	func physics(host: CharacterBody2D, delta: float) -> void:
		match state:
			"descend":
				host.velocity = Vector2(0.0, host.speed)
				host.move_and_slide()
				if host.global_position.y >= hold_y:
					state = "wait"
					t = randf_range(0.6, WAIT_MAX)
					host.velocity = Vector2.ZERO
			"wait":
				host.velocity = Vector2.ZERO
				t -= delta
				host.global_position.y = hold_y + sin(t * 3.5) * TELEGRAPH_AMP
				if t <= 0.0:
					state = "aim"
					t = LOCK_TIME
					var p := host.get_tree().get_first_node_in_group("player") as Node2D
					var aim := Vector2(host.global_position.x, Playfield.PLAYER_Y)
					if p and is_instance_valid(p) and not GameManager.outro_active:
						aim = p.global_position
					dir = (aim - host.global_position).normalized()
					if dir.length_squared() < 0.0001:
						dir = Vector2.DOWN
					Sfx.play("phase", 0.8)
			"aim":
				host.velocity = Vector2.ZERO
				t -= delta
				var target_rot := Vector2.DOWN.angle_to(dir)
				if host._sprite:
					host._sprite.rotation = lerp_angle(host._sprite.rotation, target_rot, 1.0 - pow(0.0001, delta))
					host._sprite.modulate = Color(2.6, 1.9, 2.9) if int(t * 14.0) % 2 == 0 else Color.WHITE
				if t <= 0.0:
					state = "dash"
					if host._sprite:
						host._sprite.rotation = target_rot
						host._sprite.modulate = Color.WHITE
					Sfx.play("shoot", 0.75)
			"dash":
				host.velocity = dir * DIVE_SPEED
				host.global_position += host.velocity * delta
				if hit_cd <= 0.0 and CombatFxScr.try_ram_player(host, 34.0, host.damage_to_player):
					hit_cd = 0.5
					Sfx.play("hurt", 0.9)
				if absf(host.global_position.x) > Playfield.RIGHT_BOUND + EXIT_MARGIN \
						or host.global_position.y > Playfield.BOTTOM_BOUND + EXIT_MARGIN \
						or host.global_position.y < Playfield.TOP_BOUND - EXIT_MARGIN:
					host._die(true)
					return
		if hit_cd > 0.0:
			hit_cd -= delta
		elif state in ["descend", "wait", "aim"] and CombatFxScr.try_ram_player(host, 30.0, host.damage_to_player):
			hit_cd = 0.5
			Sfx.play("hurt", 0.9)

	func owns_rotation() -> bool:
		return true


class KamikazeKit extends _Kit:
	const HOVER_Y := -110.0
	const CRUISE := 220.0
	const TELEGRAPH := 0.45
	const CHARGE_SPEED := 430.0
	const PASS_Y := 60.0
	const HP := 25.0
	const BLAST_R := 48.0
	var state: String = "enter"
	var t: float = 0.0
	var aim: Vector2 = Vector2.ZERO
	var dir: Vector2 = Vector2.DOWN
	var home_x: float = 0.0
	var charges: int = 0
	var life: float = 0.0

	func setup(host: CharacterBody2D, hp: float, _spd: float) -> void:
		state = "enter"
		charges = randi_range(3, 5)
		home_x = host.global_position.x
		if hp <= 0.0:
			host.health = HP
			host.max_health = HP
		host.damage_to_player = 24.0
		host._no_leak_damage = true
		host.enemy_color = Color(1.35, 1.0, 0.35)

	func physics(host: CharacterBody2D, delta: float) -> void:
		life += delta
		var p := host.get_tree().get_first_node_in_group("player") as Node2D
		var p_dead := false
		if p and is_instance_valid(p):
			p_dead = bool(p.get("is_dead")) if "is_dead" in p else false
		match state:
			"enter":
				host.velocity = Vector2(0.0, host._cruise_speed)
				if host.global_position.y >= HOVER_Y:
					state = "wait"
					t = randf_range(1.0, 3.0)
			"wait":
				var home := Vector2(home_x, HOVER_Y + sin(life * 2.1) * 10.0)
				var to_home := home - host.global_position
				host.velocity = (to_home.normalized() if to_home.length_squared() > 1.0 else Vector2.ZERO) * CRUISE
				t -= delta
				if t <= 0.0:
					state = "telegraph"
					t = TELEGRAPH
					aim = Vector2(host.global_position.x, Playfield.PLAYER_Y)
					if p and is_instance_valid(p) and not p_dead:
						aim = p.global_position
					if host._sprite:
						host._sprite.modulate = Color(2.4, 2.0, 0.7)
					Sfx.play("phase", 0.8)
			"telegraph":
				host.velocity = Vector2.ZERO
				t -= delta
				if host._sprite:
					host._sprite.modulate = Color(2.4, 2.0, 0.7) if int(t * 14.0) % 2 == 0 else Color.WHITE
				if t <= 0.0:
					state = "charge"
					var descending := aim.y - host.global_position.y >= 0.0
					var pass_y := aim.y + (PASS_Y if descending else -PASS_Y)
					t = maxf(absf(pass_y - host.global_position.y) / CHARGE_SPEED, 0.3)
					dir = (aim - host.global_position).normalized()
					if descending:
						if dir.y < 0.05:
							dir.y = 0.05
					else:
						if dir.y > -0.05:
							dir.y = -0.05
					dir = dir.normalized()
					Sfx.play("shoot", 0.75)
			"charge":
				host.velocity = dir * CHARGE_SPEED
				t -= delta
				var done := t <= 0.0
				if not done and dir.y > 0.0 and host.global_position.y >= aim.y + PASS_Y:
					done = true
				if not done and dir.y < 0.0 and host.global_position.y <= aim.y - PASS_Y:
					done = true
				if done:
					if host._sprite:
						host._sprite.modulate = Color.WHITE
					charges -= 1
					if charges <= 0:
						host._kamikaze_blowup()
						return
					state = "wait"
					t = randf_range(0.8, 1.6)
		host.move_and_slide()
		host.global_position.x = clampf(host.global_position.x, Playfield.LEFT_BOUND + 12.0, Playfield.RIGHT_BOUND - 12.0)
		if state != "enter":
			host.global_position.y = clampf(
				host.global_position.y, Playfield.TOP_BOUND + 30.0, Playfield.BOTTOM_BOUND + 40.0
			)
		if state == "charge" and p and is_instance_valid(p) and not p_dead \
				and not GameManager.outro_active \
				and host.global_position.distance_to(p.global_position) < 30.0:
			host._explode_mine(p)
			return

	func glow_color(_host: CharacterBody2D, glow_a: float) -> Color:
		return Color(1.45, 1.1, 0.35, glow_a)

	func spin(_host: CharacterBody2D, pulse: float) -> float:
		return pulse * 4.2
