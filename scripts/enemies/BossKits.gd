extends RefCounted
class_name BossKits

const _Kit := preload("res://scripts/enemies/BossKit.gd")


static func make(id: String):
	match id:
		"warden":
			return WardenKit.new()
		"harbinger":
			return HarbingerKit.new()
		"apex":
			return ApexKit.new()
		"nexus":
			return NexusKit.new()
		"tyrant":
			return TyrantKit.new()
		"tempest":
			return TempestKit.new()
		"viscid":
			return ViscidKit.new()
		"sentinel":
			return SentinelKit.new()
		"omega":
			return OmegaKit.new()
		_:
			return OverseerKit.new()


class OverseerKit extends _Kit:
	pass


class WardenKit extends _Kit:
	func move(host: CharacterBody2D, delta: float) -> void:
		host._move_warden(delta)

	func tick(host: CharacterBody2D, _delta: float) -> void:
		host._fire_warden()


class HarbingerKit extends _Kit:
	func move(host: CharacterBody2D, delta: float) -> void:
		host._move_harbinger(delta)

	func tick(host: CharacterBody2D, _delta: float) -> void:
		host._fire_harbinger_rotation()
		host._fire_cd = host._fire_interval() + (0.5 if host._harbinger_cycle == 2 else 0.0)


class ApexKit extends _Kit:
	func move(host: CharacterBody2D, delta: float) -> void:
		host._move_apex(delta)

	func tick(host: CharacterBody2D, _delta: float) -> void:
		host._fire_apex_rotation()
		host._fire_cd = host._fire_interval()

	func after_move(host: CharacterBody2D, delta: float) -> void:
		host._update_laser(delta)
		if host._can_fight:
			host._laser_cd -= delta
			if not host._laser_charging and host._laser_left <= 0.0 and host._laser_cd <= 0.0:
				host._begin_laser_charge()

	func arena_bottom(_host: CharacterBody2D) -> float:
		return 80.0


class NexusKit extends _Kit:
	func move(host: CharacterBody2D, delta: float) -> void:
		host._move_nexus(delta)

	func tick(host: CharacterBody2D, delta: float) -> void:
		host._update_nexus_combat(delta)

	func after_move(host: CharacterBody2D, _delta: float) -> void:
		host._aim_nexus_turrets()

	func owns_combat_clock() -> bool:
		return true

	func arena_margin() -> float:
		return 70.0

	func arena_bottom(_host: CharacterBody2D) -> float:
		return 40.0


class TyrantKit extends _Kit:
	func move(host: CharacterBody2D, delta: float) -> void:
		host._move_tyrant(delta)

	func tick(host: CharacterBody2D, delta: float) -> void:
		host._update_tyrant_combat(delta)

	func owns_combat_clock() -> bool:
		return true

	func arena_margin() -> float:
		return 70.0

	func arena_bottom(_host: CharacterBody2D) -> float:
		return 40.0


class TempestKit extends _Kit:
	func move(host: CharacterBody2D, delta: float) -> void:
		host._move_tempest(delta)

	func tick(host: CharacterBody2D, delta: float) -> void:
		host._update_tempest_combat(delta)

	func owns_combat_clock() -> bool:
		return true

	func arena_bottom(host: CharacterBody2D) -> float:
		if host._ram_phase >= 2:
			return Playfield.BOTTOM_BOUND + 60.0
		return 80.0


class ViscidKit extends _Kit:
	func move(host: CharacterBody2D, delta: float) -> void:
		host._move_viscid(delta)

	func tick(host: CharacterBody2D, delta: float) -> void:
		host._update_viscid_combat(delta)

	func owns_combat_clock() -> bool:
		return true


class SentinelKit extends _Kit:
	func move(host: CharacterBody2D, delta: float) -> void:
		host._move_sentinel(delta)

	func tick(host: CharacterBody2D, delta: float) -> void:
		host._update_sentinel_combat(delta)

	func owns_combat_clock() -> bool:
		return true

	func arena_margin() -> float:
		return 90.0

	func arena_bottom(_host: CharacterBody2D) -> float:
		return -40.0


class OmegaKit extends _Kit:
	func move(host: CharacterBody2D, delta: float) -> void:
		host._move_omega(delta)

	func tick(host: CharacterBody2D, delta: float) -> void:
		host._update_omega_combat(delta)

	func owns_combat_clock() -> bool:
		return true

	func arena_margin() -> float:
		return 220.0

	func arena_bottom(_host: CharacterBody2D) -> float:
		return -20.0
