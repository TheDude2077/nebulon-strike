extends Area2D

const FxSpritesScr = preload("res://scripts/systems/FxSprites.gd")

## Player bolt: small round cyan pellet.

@export var speed: float = 620.0
@export var damage: float = 5.0
@export var lifetime: float = 0.5

var velocity: Vector2 = Vector2.UP
var _alive: bool = true
var _trail: CPUParticles2D
var _spin: float = 0.0
var _core: Polygon2D
var _glow: Polygon2D
var _plasma_sprite: Sprite2D
var _plasma_glow: Sprite2D
var _radius: float = 3.6
## Hits left before the bolt dies. 0 = die on first hit; -1 = pierce forever.
var pierce_left: int = 0

## Overdrive: neon plasma arc that pierces everything on its column.
func make_plasma() -> void:
	pierce_left = -1
	if visual:
		visual.visible = false
	if glow:
		glow.visible = false
	if core:
		core.visible = false
	if _core:
		_core.queue_free()
		_core = null
	if _glow:
		_glow.queue_free()
		_glow = null
	var tex: Texture2D = FxSpritesScr.get_texture("plasma_arc")
	var sc: float = FxSpritesScr.display_scale("plasma_arc") * 0.7
	_plasma_glow = Sprite2D.new()
	_plasma_glow.texture = tex
	_plasma_glow.scale = Vector2(sc * 1.18, sc * 1.18)
	_plasma_glow.modulate = Color(1.15, 0.45, 1.7, 0.38)
	_plasma_glow.z_index = 1
	add_child(_plasma_glow)
	_plasma_sprite = Sprite2D.new()
	_plasma_sprite.texture = tex
	_plasma_sprite.scale = Vector2(sc, sc)
	_plasma_sprite.z_index = 2
	add_child(_plasma_sprite)
	if _trail:
		_trail.color = Color(0.85, 0.4, 1.8, 0.55)
		_trail.scale_amount_min = 1.2
		_trail.scale_amount_max = 2.6
	_setup_plasma_hitbox()

func _setup_plasma_hitbox() -> void:
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null:
		cs = CollisionShape2D.new()
		add_child(cs)
	var circle := CircleShape2D.new()
	# A bit wider than the 3.2 pellet — still a forward bolt, not a column.
	circle.radius = 7.0
	cs.shape = circle
	cs.position = Vector2.ZERO

@onready var visual: Polygon2D = get_node_or_null("Visual")
@onready var glow: Polygon2D = get_node_or_null("Glow")
@onready var core: Polygon2D = get_node_or_null("Core")

func _ready() -> void:
	add_to_group("player_projectiles")
	z_index = 12
	# Stay off until launch() — Weapon sets global_position after add_child;
	# monitoring at (0,0) would ghost-hit enemies near the arena center.
	monitoring = false
	monitorable = true
	collision_layer = 4
	collision_mask = 2
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)
	_setup_sprite()
	_setup_hitbox()
	_setup_trail()

func _setup_sprite() -> void:
	if visual:
		visual.visible = false
	if glow:
		glow.visible = false
	if core:
		core.visible = false
	# Soft outer glow + bright core (tiny round pellet)
	_glow = Polygon2D.new()
	_glow.z_index = 0
	_glow.color = Color(0.35, 1.1, 1.6, 0.4)
	_glow.polygon = _circle_poly(7.0, 10)
	add_child(_glow)
	_core = Polygon2D.new()
	_core.z_index = 1
	_core.color = Color(0.75, 1.55, 2.0, 1.0)
	_core.polygon = _circle_poly(_radius, 8)
	add_child(_core)

func _circle_poly(r: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n) - PI * 0.5
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts

func _setup_hitbox() -> void:
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null:
		cs = CollisionShape2D.new()
		add_child(cs)
	# Small round pellet — matches visual (scene had a tall 7×18 rect).
	var circle := CircleShape2D.new()
	circle.radius = 3.2
	cs.shape = circle
	cs.position = Vector2.ZERO

func _setup_trail() -> void:
	_trail = CPUParticles2D.new()
	_trail.emitting = true
	_trail.amount = 6
	_trail.lifetime = 0.12
	_trail.local_coords = false
	_trail.direction = Vector2(0, 1)
	_trail.spread = 18.0
	_trail.initial_velocity_min = 8.0
	_trail.initial_velocity_max = 22.0
	_trail.scale_amount_min = 0.6
	_trail.scale_amount_max = 1.4
	_trail.color = Color(0.4, 1.15, 1.7, 0.55)
	add_child(_trail)

func launch(direction: Vector2, new_speed: float, new_damage: float, new_lifetime: float = 0.5, arm_delay: float = 0.0) -> void:
	velocity = direction.normalized() * new_speed
	speed = new_speed
	damage = new_damage
	lifetime = new_lifetime
	if arm_delay > 0.0:
		# Spawn grace: heavy shots (overdrive) can't die inside an enemy
		# overlapping the muzzle on the first frames.
		monitoring = false
		get_tree().create_timer(arm_delay, false).timeout.connect(func():
			if is_instance_valid(self):
				monitoring = true
		)
	else:
		# Arm collision only after spawner placed us (avoids origin ghost hits).
		set_deferred("monitoring", true)
	# Lifetime timer starts here so it matches upgraded reach.
	get_tree().create_timer(lifetime, false).timeout.connect(_expire)

func _physics_process(delta: float) -> void:
	if not _alive:
		return
	position += velocity * delta
	_spin += delta * 22.0
	if _plasma_sprite:
		var s := 1.0 + 0.06 * sin(_spin)
		_plasma_sprite.scale = Vector2(
			FxSpritesScr.display_scale("plasma_arc") * 0.7 * s,
			FxSpritesScr.display_scale("plasma_arc") * 0.7 * s
		)
	if _plasma_glow:
		_plasma_glow.modulate.a = 0.28 + 0.14 * sin(_spin * 1.4)
	if _core:
		var s := 1.0 + 0.08 * sin(_spin)
		_core.scale = Vector2(s, s)
	if _glow:
		_glow.modulate.a = 0.3 + 0.15 * sin(_spin * 1.4)
		_glow.scale = Vector2(1.05 + 0.08 * sin(_spin), 1.05 + 0.08 * cos(_spin))

func _on_body_entered(body: Node) -> void:
	if not _alive:
		return
	if body.is_in_group("pass_through"):
		return  # ghost enemies (diver): bolts fly straight through, no clink
	if body.is_in_group("enemies") and body.has_method("take_damage"):
		body.take_damage(damage)
		_hit_fx()
		if pierce_left != 0:
			if pierce_left > 0:
				pierce_left -= 1
			return
		_alive = false
		queue_free()

func _on_area_entered(area: Area2D) -> void:
	if not _alive:
		return
	if area.is_in_group("pass_through"):
		return  # ghost enemies (diver): bolts fly straight through, no clink
	if area.is_in_group("enemies") and area.has_method("take_damage"):
		area.take_damage(damage)
		_hit_fx()
		if pierce_left != 0:
			if pierce_left > 0:
				pierce_left -= 1
			return
		_alive = false
		queue_free()
	elif area.is_in_group("destructible") and area.has_method("collect"):
		area.collect()
		_hit_fx()
		if pierce_left != 0:
			if pierce_left > 0:
				pierce_left -= 1
			return
		_alive = false
		queue_free()

func _hit_fx() -> void:
	var world := get_parent()
	if world == null:
		return
	var p := CPUParticles2D.new()
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = GameManager.fx_amount(10)
	p.lifetime = 0.18
	p.direction = Vector2(0, -1)
	p.spread = 160.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 100.0
	p.gravity = Vector2(0, 80)
	p.scale_amount_min = 0.8
	p.scale_amount_max = 2.0
	p.color = Color(0.55, 1.45, 2.0)
	world.add_child(p)
	p.global_position = global_position
	p.finished.connect(p.queue_free)

func _expire() -> void:
	if is_instance_valid(self):
		queue_free()
