extends Area2D

## Hostile bolt fired by bosses and shooting fodder (gunner / burst turret).

const FxSpritesScr = preload("res://scripts/systems/FxSprites.gd")

@export var speed: float = 200.0
@export var damage: float = 12.0
@export var lifetime: float = 4.0

var velocity: Vector2 = Vector2(0, 200)
var _alive: bool = true
var _armed: bool = false
var _trail: CPUParticles2D
var _sprite: Sprite2D
var _glow: Sprite2D
var _bolt_scale: float = 0.4
var _tint: Color = Color(1.0, 1.0, 1.0)
var _hit_size: Vector2 = Vector2(14, 22)
# Electric bolt zigzag: lateral sine around the travel axis, amplitude grows
# with distance so the fan "expands like a cone".
var _dir: Vector2 = Vector2(0, 1)
var _zig_rate: float = 0.0
var _zig_amp: float = 0.0
var _zig_t: float = 0.0
var _zig_travel: float = 0.0
var _zig_base: Vector2 = Vector2.ZERO

func _ready() -> void:
	add_to_group("enemy_projectiles")
	z_index = 20
	monitorable = true
	monitoring = false
	collision_layer = 16
	collision_mask = 1
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_setup_sprite()
	_build_shape()
	_setup_trail()

## Optional style: "boss" (default), "fodder" (smaller / shorter gunner pellets).
func set_style(style: String) -> void:
	match style:
		"fodder":
			_bolt_scale = FxSpritesScr.display_scale("enemy_bolt") * 0.72
			lifetime = 3.2
			_hit_size = Vector2(10, 16)
			_tint = Color(1.0, 1.0, 1.0)
		"electric":
			# TEMPEST ion bolts: electric-blue crackle, slightly shorter life.
			_bolt_scale = FxSpritesScr.display_scale("enemy_bolt") * 1.05
			lifetime = 3.4
			_hit_size = Vector2(12, 20)
			_tint = Color(0.5, 1.25, 1.7)
		_:
			_bolt_scale = FxSpritesScr.display_scale("enemy_bolt")
			lifetime = 4.0
			_hit_size = Vector2(14, 22)
			_tint = Color(1.0, 1.0, 1.0)
	if _sprite:
		_sprite.scale = Vector2(_bolt_scale, _bolt_scale)
	if _glow:
		_glow.scale = Vector2(_bolt_scale * 1.3, _bolt_scale * 1.3)
		_glow.modulate = Color(_tint.r, _tint.g, _tint.b, 0.4)
	if _trail:
		_trail.color = Color(_tint.r, _tint.g, _tint.b, 0.7)
	_apply_hitbox()

## Electric bolt: lateral zigzag around the travel axis. Amplitude grows with
## travel distance (cone expansion); pass rate in Hz and base amp in px.
func set_zigzag(rate: float, amp: float) -> void:
	_zig_rate = maxf(rate, 0.0)
	_zig_amp = maxf(amp, 0.0)
	_zig_t = randf() * TAU

func launch(direction: Vector2, new_speed: float, new_damage: float, new_lifetime: float = -1.0) -> void:
	if direction.length_squared() < 0.0001:
		direction = Vector2.DOWN
	_dir = direction.normalized()
	velocity = _dir * new_speed
	speed = new_speed
	damage = new_damage
	_zig_base = position
	if new_lifetime > 0.0:
		lifetime = new_lifetime
	rotation = velocity.angle() + PI * 0.5  # tip follows velocity
	if _sprite:
		_sprite.modulate = Color(_tint.r, _tint.g, _tint.b, 1.0)
	if _glow:
		_glow.modulate = Color(_tint.r, _tint.g, _tint.b, 0.4)
	call_deferred("_arm")
	get_tree().create_timer(lifetime, false).timeout.connect(_expire)

func _arm() -> void:
	if not is_instance_valid(self):
		return
	_armed = true
	set_deferred("monitoring", true)

func _setup_sprite() -> void:
	# Hide any legacy polygon children from scene
	for child in get_children():
		if child is Polygon2D:
			child.visible = false
	_bolt_scale = FxSpritesScr.display_scale("enemy_bolt")
	var tex: Texture2D = FxSpritesScr.get_texture("enemy_bolt")
	_glow = Sprite2D.new()
	_glow.texture = tex
	_glow.scale = Vector2(_bolt_scale * 1.3, _bolt_scale * 1.3)
	_glow.modulate = Color(1.0, 1.0, 1.0, 0.4)
	_glow.z_index = 0
	add_child(_glow)
	_sprite = Sprite2D.new()
	_sprite.texture = tex
	_sprite.scale = Vector2(_bolt_scale, _bolt_scale)
	_sprite.z_index = 1
	add_child(_sprite)

func _setup_trail() -> void:
	_trail = CPUParticles2D.new()
	_trail.emitting = true
	_trail.amount = 12
	_trail.lifetime = 0.22
	_trail.local_coords = false
	_trail.direction = Vector2(0, -1)
	_trail.spread = 14.0
	_trail.initial_velocity_min = 8.0
	_trail.initial_velocity_max = 28.0
	_trail.scale_amount_min = 1.2
	_trail.scale_amount_max = 2.8
	_trail.color = Color(1.4, 0.45, 0.2, 0.7)
	add_child(_trail)

func _physics_process(delta: float) -> void:
	if not _alive:
		return
	# Zigzag bolts: advance along the travel axis, sway on the perpendicular.
	if _zig_rate > 0.0:
		_zig_t += delta * _zig_rate
		_zig_travel += speed * delta
		_zig_base += velocity * delta
		# Amplitude grows with travel so the fan expands like a cone.
		var amp := _zig_amp * minf(1.0 + _zig_travel * 0.012, 3.2)
		var perp := Vector2(-_dir.y, _dir.x)
		position = _zig_base + perp * sin(_zig_t) * amp
	else:
		position += velocity * delta
	rotation = velocity.angle() + PI * 0.5
	if _sprite:
		_sprite.scale = Vector2(_bolt_scale, _bolt_scale)
	if _glow:
		_glow.modulate = Color(_tint.r, _tint.g, _tint.b, 0.4)
		_glow.scale = Vector2(_bolt_scale * 1.35, _bolt_scale * 1.4)
	if global_position.y > Playfield.LEAK_Y + 120.0 \
			or global_position.y < Playfield.TOP_BOUND - 120.0 \
			or global_position.x < Playfield.LEFT_BOUND - 80.0 \
			or global_position.x > Playfield.RIGHT_BOUND + 80.0:
		queue_free()

func _on_body_entered(body: Node) -> void:
	if not _alive or not _armed:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage)
		_alive = false
		_burst()
		queue_free()

func _burst() -> void:
	var world := get_parent()
	if world == null:
		return
	var p := CPUParticles2D.new()
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = GameManager.fx_amount(14)
	p.lifetime = 0.28
	p.spread = 180.0
	p.initial_velocity_min = 35.0
	p.initial_velocity_max = 120.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.8
	p.color = Color(1.5, 0.55, 0.2)
	world.add_child(p)
	p.global_position = global_position
	p.finished.connect(p.queue_free)

func _build_shape() -> void:
	if has_node("CollisionShape2D"):
		_apply_hitbox()
		return
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = _hit_size
	cs.shape = rect
	add_child(cs)

func _apply_hitbox() -> void:
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null:
		return
	var rect := RectangleShape2D.new()
	rect.size = _hit_size
	cs.shape = rect

func _expire() -> void:
	if is_instance_valid(self):
		queue_free()
