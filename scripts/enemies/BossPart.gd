extends Area2D

## Destructible Omega hardpoint. Player bolts hit via area_entered (layer 2).

signal destroyed(part_id: String)

var part_id: String = ""
var max_health: float = 100.0
var health: float = 100.0
var is_dead: bool = false
var armed: bool = false
var _hp_lbl: Label
var _hp_bg: Polygon2D
var _hp_fill: Polygon2D
var _overlay_scale: float = 1.0
var _flash_tw: Tween
const WRECK := Color(0.28, 0.26, 0.24, 0.85)


func attach_overlay(tex: Texture2D, sc: float) -> void:
	if tex == null:
		return
	_overlay_scale = sc
	var spr := get_node_or_null("Overlay") as Sprite2D
	if spr == null:
		spr = Sprite2D.new()
		spr.name = "Overlay"
		spr.centered = true
		spr.z_index = 2
		add_child(spr)
	spr.texture = tex
	spr.scale = Vector2(sc, sc)


func set_overlay(tex: Texture2D) -> void:
	if tex == null:
		return
	var spr := get_node_or_null("Overlay") as Sprite2D
	if spr:
		spr.texture = tex
	else:
		attach_overlay(tex, _overlay_scale)


func setup(id: String, hp: float, hit_size: Vector2) -> void:
	part_id = id
	max_health = hp
	health = hp
	is_dead = false
	armed = false
	name = "OmegaPart_%s" % id
	add_to_group("enemies")
	add_to_group("boss")
	z_index = 3
	monitorable = false
	monitoring = false
	collision_layer = 2
	collision_mask = 0
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null:
		cs = CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		add_child(cs)
	var rect := RectangleShape2D.new()
	rect.size = hit_size
	cs.shape = rect
	cs.disabled = true
	_ensure_hud()
	_refresh_hud()


func _ensure_hud() -> void:
	if _hp_lbl != null:
		return
	_hp_bg = Polygon2D.new()
	_hp_bg.z_index = 12
	_hp_bg.color = Color(0.04, 0.02, 0.05, 0.85)
	_hp_bg.polygon = PackedVector2Array([-22, -28, 22, -28, 22, -22, -22, -22])
	add_child(_hp_bg)
	_hp_fill = Polygon2D.new()
	_hp_fill.z_index = 13
	_hp_fill.color = Color(1.2, 0.4, 0.25, 0.95)
	add_child(_hp_fill)
	_hp_lbl = Label.new()
	_hp_lbl.z_index = 14
	_hp_lbl.position = Vector2(-20, -42)
	_hp_lbl.size = Vector2(40, 16)
	_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_lbl.add_theme_font_size_override("font_size", 11)
	_hp_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.05))
	_hp_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.06))
	_hp_lbl.add_theme_constant_override("outline_size", 4)
	add_child(_hp_lbl)


func set_armed(on: bool) -> void:
	armed = on and not is_dead
	set_deferred("monitorable", armed)
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs:
		cs.set_deferred("disabled", not armed)
	_refresh_hud()


func take_damage(amount: float) -> void:
	if is_dead or not armed or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	Sfx.play("boss_hit", randf_range(0.95, 1.1))
	if _flash_tw:
		_flash_tw.kill()
	modulate = Color(2.0, 1.6, 1.3)
	_flash_tw = create_tween()
	_flash_tw.tween_property(self, "modulate", Color.WHITE, 0.08)
	_refresh_hud()
	if health <= 0.0:
		_die()


func reset_hp() -> void:
	health = max_health
	is_dead = false
	modulate = Color.WHITE
	visible = true
	_refresh_hud()


func _refresh_hud() -> void:
	var show := armed and not is_dead
	if _hp_lbl:
		_hp_lbl.visible = show
		_hp_lbl.text = str(maxi(0, int(ceil(health))))
	if _hp_bg:
		_hp_bg.visible = show
	if _hp_fill:
		_hp_fill.visible = show
		var ratio := clampf(health / maxf(max_health, 1.0), 0.0, 1.0)
		var w := 40.0 * ratio
		_hp_fill.polygon = PackedVector2Array([
			-20, -27, -20 + w, -27, -20 + w, -23, -20, -23
		])


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	armed = false
	set_deferred("monitorable", false)
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs:
		cs.set_deferred("disabled", true)
	if _flash_tw:
		_flash_tw.kill()
	modulate = WRECK
	_refresh_hud()
	destroyed.emit(part_id)
