extends RefCounted
class_name BossKit

## Per-boss brain. Boss.gd is the hull (stats, sprites, hit, leak, death, bolts).


func setup(_host: CharacterBody2D) -> void:
	pass


func move(host: CharacterBody2D, delta: float) -> void:
	host._move_overseer(delta)


func tick(host: CharacterBody2D, _delta: float) -> void:
	host._fire_cd -= _delta
	if host._fire_cd <= 0.0:
		host._fire_overseer()
		host._fire_cd = host._fire_interval()


func after_move(_host: CharacterBody2D, _delta: float) -> void:
	pass


func arena_margin() -> float:
	return 35.0


func arena_bottom(_host: CharacterBody2D) -> float:
	return 80.0


func on_phase(_host: CharacterBody2D, _phase: int) -> void:
	pass


## True = kit ticks every frame (nexus/tyrant/…). False = hull waits on _fire_cd.
func owns_combat_clock() -> bool:
	return false
