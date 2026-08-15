extends RefCounted
class_name EnemyKit

## Per-kind brain. BasicEnemy is the hull (stats, sprites, hit, leak, death).
## Selected in setup_kind — one scene, swappable kit. No extra .tscn files.


func setup(_host: CharacterBody2D, _hp: float, _spd: float) -> void:
	pass


func physics(host: CharacterBody2D, _delta: float) -> void:
	host.velocity = Vector2(0.0, host.speed)
	host.move_and_slide()


func animate(_host: CharacterBody2D, _pulse: float) -> void:
	pass


func turret_kind() -> String:
	return ""


func can_shoot() -> bool:
	return false


func scale_mul(_host: CharacterBody2D) -> float:
	return 1.0


func glow_color(_host: CharacterBody2D, glow_a: float) -> Color:
	return Color(1.15, 1.15, 1.35, glow_a)


func spin(_host: CharacterBody2D, _pulse: float) -> float:
	return 0.0


func owns_rotation() -> bool:
	return false
