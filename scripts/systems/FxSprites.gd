extends RefCounted
class_name FxSprites

## Projectiles, portals, small VFX textures — disk PNG first, soft procedural fallback.

static var _cache: Dictionary = {}

const DISK := {
	"player_bolt": "res://assets/sprites/projectiles/player_bolt.png",
	"enemy_bolt": "res://assets/sprites/projectiles/enemy_bolt.png",
	"plasma_arc": "res://assets/sprites/projectiles/plasma_arc.png",
	"portal_gate": "res://assets/sprites/ui/portal_gate.png",
	"panel": "res://assets/sprites/ui/panel.png",
	"debris_a": "res://assets/sprites/hazards/debris_a.png",
	"debris_b": "res://assets/sprites/hazards/debris_b.png",
	"blackhole": "res://assets/sprites/hazards/blackhole.png",
}

static func get_texture(kind: String) -> Texture2D:
	if _cache.has(kind):
		return _cache[kind]
	var tex: Texture2D = _try_load_disk(kind)
	if tex == null:
		match kind:
			"plasma_arc":
				tex = _build_bolt(Color(1.4, 0.4, 1.8), Color(0.6, 1.6, 2.0))
			"enemy_bolt":
				tex = _build_bolt(Color(1.4, 0.35, 0.3), Color(1.6, 0.7, 0.25))
			"portal_gate":
				tex = _build_portal()
			"panel":
				tex = _build_panel()
			"debris_a", "debris_b":
				tex = _build_debris_fallback()
			"blackhole":
				tex = _build_blackhole_fallback()
			_:
				tex = _build_bolt(Color(0.4, 1.4, 2.0), Color(0.7, 1.7, 2.2))
	_cache[kind] = tex
	return tex


static func display_scale(kind: String) -> float:
	match kind:
		"player_bolt":
			return 0.42
		"enemy_bolt":
			return 0.4
		"plasma_arc":
			return 0.78
		"portal_gate":
			return 0.495  # 40% smaller than the 0.825 lock
		"panel":
			return 1.0
		"debris_a", "debris_b":
			return 0.55
		"blackhole":
			return 1.0  # ArenaHazard scales to radius
		_:
			return 0.45


static func _try_load_disk(kind: String) -> Texture2D:
	if not DISK.has(kind):
		return null
	return _load_png_texture(DISK[kind])


## Export packs textures as remapped .ctex, not raw PNG bytes. Opening the
## source path with FileAccess and decoding as PNG fails → procedural fallback
## (why menus/portals/enemy bolts looked broken in the Windows .exe while ship
## art still worked — ShipSprites already had a ResourceLoader fallback).
static func _load_png_texture(path: String) -> Texture2D:
	# 1) Imported texture (works in editor + export).
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path, "Texture2D")
		if res is Texture2D:
			return res as Texture2D
	# 2) Raw PNG buffer (dev: art swap before reimport / missing .godot cache).
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var buf: PackedByteArray = f.get_buffer(f.get_length())
			var img := Image.new()
			var err := img.load_png_from_buffer(buf)
			if err == OK and img.get_width() > 0:
				return ImageTexture.create_from_image(img)
	return null


static func _build_bolt(core: Color, glow: Color) -> Texture2D:
	var img := Image.create(48, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := 24.0
	for y in 64:
		for x in 48:
			var dx := (float(x) - cx) / 10.0
			var ny := (float(y) - 8.0) / 48.0
			# Teardrop: wide mid, tip at top
			var half_w := 0.35 + 0.55 * clampf(ny * 1.4, 0.0, 1.0) * (1.0 - ny * 0.55)
			var d := absf(dx) / maxf(half_w, 0.05)
			if d < 1.0 and ny >= 0.0 and ny <= 1.05:
				var edge := 1.0 - d
				var a := clampf(edge * 1.4, 0.0, 1.0)
				var c := core.lerp(glow, 1.0 - edge)
				c.a = a
				if ny < 0.12:
					c = Color(1.4, 1.6, 1.8, a)
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _build_portal() -> Texture2D:
	var img := Image.create(128, 80, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := 64.0
	var cy := 40.0
	for y in 80:
		for x in 128:
			var nx := absf(float(x) - cx) / 54.0
			var ny := absf(float(y) - cy) / 30.0
			# Rounded hex-ish ring
			var m := maxf(nx, ny * 0.85 + nx * 0.15)
			if m > 0.72 and m < 1.05:
				var a := 1.0 - absf(m - 0.88) / 0.2
				a = clampf(a, 0.0, 1.0)
				var c := Color(0.35, 0.95, 1.3, a)
				if m > 0.9:
					c = Color(0.2, 0.35, 0.5, a * 0.9)
				img.set_pixel(x, y, c)
			elif m < 0.72:
				img.set_pixel(x, y, Color(0.03, 0.05, 0.1, 0.85 * (1.0 - m * 0.3)))
	return ImageTexture.create_from_image(img)


static func _build_panel() -> Texture2D:
	## Fallback if panel.png missing — simple frame + title band.
	var img := Image.create(512, 384, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 384:
		for x in 512:
			var edge := mini(mini(x, 511 - x), mini(y, 383 - y))
			var in_title := y > 28 and y < 90 and x > 40 and x < 472
			if edge < 4:
				img.set_pixel(x, y, Color(0.35, 1.1, 1.4, 0.95))
			elif edge < 12:
				img.set_pixel(x, y, Color(0.08, 0.14, 0.22, 0.92))
			elif edge < 22:
				img.set_pixel(x, y, Color(0.04, 0.07, 0.12, 0.9))
			elif in_title:
				img.set_pixel(x, y, Color(0.05, 0.09, 0.14, 0.88))
			else:
				img.set_pixel(x, y, Color(0.02, 0.04, 0.08, 0.84))
	return ImageTexture.create_from_image(img)


static func _build_debris_fallback() -> Texture2D:
	var s := 96
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(s * 0.5, s * 0.5)
	var rim := Color(0.55, 0.85, 1.15, 1.0)
	var body := Color(0.46, 0.48, 0.56, 1.0)
	var dark := Color(0.26, 0.28, 0.36, 1.0)
	_soft_circle(img, c + Vector2(-10, -6), 28.0, rim)
	_soft_circle(img, c + Vector2(12, -8), 24.0, rim)
	_soft_circle(img, c + Vector2(-2, 14), 22.0, rim)
	_soft_circle(img, c + Vector2(-10, -6), 25.0, body)
	_soft_circle(img, c + Vector2(12, -8), 21.0, body)
	_soft_circle(img, c + Vector2(-2, 14), 19.0, body)
	_soft_circle(img, c + Vector2(0, 4), 14.0, dark)
	return ImageTexture.create_from_image(img)


static func _build_blackhole_fallback() -> Texture2D:
	var s := 160
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := s * 0.5
	for y in range(s):
		for x in range(s):
			var dx := float(x) - c
			var dy := float(y) - c
			var d := Vector2(dx, dy).length()
			var a := 0.0
			var col := Color(0.02, 0.02, 0.06, 1.0)
			if d < 14.0:
				a = 1.0 if d <= 10.0 else 1.0 - (d - 10.0) / 4.0
			elif d < 21.0:
				a = 0.55 + 0.45 * sin((d - 14.0) / 7.0 * PI)
				col = Color(0.78, 0.94, 1.1, 1.0)
			elif d < 60.0:
				var t := (d - 21.0) / 39.0
				a = clampf((0.5 * pow(1.0 - t, 1.6) + 0.06) * (1.0 + 0.5 * (dx / maxf(d, 1.0))), 0.0, 0.95)
				col = Color(0.95, 0.98, 1.05, 1.0).lerp(Color(0.35, 0.55, 0.95, 1.0), t)
			elif d < 78.0:
				a = 0.05 * (78.0 - d) / 18.0
				col = Color(0.35, 0.55, 0.95, 1.0)
			if a > 0.0:
				col.a = a
				img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _soft_circle(img: Image, center: Vector2, radius: float, color: Color) -> void:
	var r := int(ceil(radius + 1.5))
	var x0 := maxi(0, int(center.x) - r)
	var y0 := maxi(0, int(center.y) - r)
	var x1 := mini(img.get_width() - 1, int(center.x) + r)
	var y1 := mini(img.get_height() - 1, int(center.y) + r)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x - center.x, y - center.y).length()
			if d > radius:
				continue
			var a := clampf(1.0 - d / (radius + 1.0), 0.0, 1.0)
			var px := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(
				lerpf(px.r, color.r, a),
				lerpf(px.g, color.g, a),
				lerpf(px.b, color.b, a),
				clampf(px.a + color.a * a, 0.0, 1.0)
			))
