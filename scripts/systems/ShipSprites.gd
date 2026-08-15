extends RefCounted
class_name ShipSprites

## Ship textures: prefer HD PNGs under assets/sprites/, procedural soft fallback.

static var _cache: Dictionary = {}

## Kind → PNG path (painted metal + neon glow set).
const DISK := {
	"player": "res://assets/sprites/player/player.png",  # alias → default
	"player_default": "res://assets/sprites/player/default.png",
	"player_fortress": "res://assets/sprites/player/fortress.png",
	"player_raider": "res://assets/sprites/player/raider.png",
	"player_destroyer": "res://assets/sprites/player/destroyer.png",
	"drone": "res://assets/sprites/enemies/drone.png",
	"fast": "res://assets/sprites/enemies/fast.png",
	"zigzag": "res://assets/sprites/enemies/zigzag.png",
	"shield": "res://assets/sprites/enemies/shield.png",
	"splitter": "res://assets/sprites/enemies/splitter.png",
	"mini": "res://assets/sprites/enemies/mini.png",  # proximity mine art
	"gunner": "res://assets/sprites/enemies/gunner.png",
	"burst_turret": "res://assets/sprites/enemies/burst_turret.png",
	"gunner_turret": "res://assets/sprites/enemies/gunner_turret.png",
	"burst_turret_gun": "res://assets/sprites/enemies/burst_turret_gun.png",
	"spark": "res://assets/sprites/enemies/spark.png",
	"tesla": "res://assets/sprites/enemies/tesla.png",
	"grower": "res://assets/sprites/enemies/grower.png",
	"diver": "res://assets/sprites/enemies/diver.png",
	"kamikaze": "res://assets/sprites/enemies/kamikaze.png",
	"overseer": "res://assets/sprites/bosses/overseer.png",
	"warden": "res://assets/sprites/bosses/warden.png",
	"harbinger": "res://assets/sprites/bosses/harbinger.png",
	"apex": "res://assets/sprites/bosses/apex.png",
	"nexus": "res://assets/sprites/bosses/nexus.png",
	"nexus_turret": "res://assets/sprites/bosses/nexus_turret.png",
	"tyrant": "res://assets/sprites/bosses/tyrant.png",
	"tempest": "res://assets/sprites/bosses/tempest.png",
	"viscid": "res://assets/sprites/bosses/viscid.png",
	"sentinel": "res://assets/sprites/bosses/sentinel.png",
	"omega": "res://assets/sprites/bosses/omega.png",
	"omega_laser": "res://assets/sprites/bosses/omega_laser.png",
	"omega_hangar": "res://assets/sprites/bosses/omega_hangar.png",
	"omega_hangar_open": "res://assets/sprites/bosses/omega_hangar_open.png",
}

## Optional fallbacks if a DISK PNG is missing (lookalike silhouette).
const PLACEHOLDER := {
}

## Compact scales so more ships fit the wide playfield.
static func display_scale(kind: String) -> float:
	match kind:
		"player", "player_default", "player_fortress", "player_raider", "player_destroyer":
			return 0.48
		"drone":
			return 0.75  # +30% — medium fodder (~1.6× player canvas)
		"fast":
			return 0.55  # player-sized dart (small)
		"mini":
			return 0.38  # proximity mine (from splitter)
		"spark":
			return 0.48  # ion-storm crackle dart (same silhouette scale as zigzag)
		"tesla":
			return 0.50  # −30% — coil cruiser, medium (~1.7× player)
		"splitter":
			return 0.68  # larger mine-layer carrier (dual mini pods)
		"shield":
			return 0.46  # battle-cruiser tank (a bit larger than the half-size pass)
		"gunner":
			return 0.35  # gunboat, empty socket (192px art, ~half prior on-screen)
		"burst_turret":
			return 0.56  # +50% — dual-turret fort (~2× player)
		"gunner_turret":
			return 0.28  # smaller mount on the gunboat
		"burst_turret_gun":
			return 0.38  # compact dual gun on the large fort hull
		"nexus_turret":
			return 0.62  # matches baked orange guns on nexus.png
		"overseer", "warden", "harbinger":
			return 0.78  # large — at least 2× player
		"apex":
			return 0.89  # 168px art → ~150px on-screen
		"nexus":
			return 0.88  # large mine-layer mothership (256px art)
		"tyrant":
			return 0.92  # gravity flagship (256px art, slightly larger than Nexus)
		"tempest":
			return 0.78  # ion-storm cruiser (between Apex and Nexus)
		"grower":
			return 0.6   # slime blob — small at spawn, swells over time
		"viscid":
			return 0.86  # slime queen (big slime; children scale via SLIME_SCALE)
		"diver":
			return 0.5  # S9 dive missile
		"kamikaze":
			return 0.58  # S9 spinning saw — larger than mini (0.38)
		"sentinel":
			return 0.84  # S9 high-wing dive-missile carrier
		"omega":
			return 0.92  # 512×288 wide mothership ≈ 470px on-screen
		"omega_laser":
			return 0.48  # circular lens emitter on the wing
		"omega_hangar", "omega_hangar_open":
			return 0.50  # shutter plate over the bay
		_:
			return 0.52


## Loadout id → ship sprite kind (fallback player = default).
static func player_kind_for_loadout(loadout_id: String) -> String:
	match str(loadout_id):
		"fortress":
			return "player_fortress"
		"raider":
			return "player_raider"
		"destroyer":
			return "player_destroyer"
		_:
			return "player_default"


static func get_texture(kind: String) -> Texture2D:
	# Live combat ids resolve through WaveCatalog (kind → sprite key → DISK).
	var key := kind
	if WaveCatalog.has_kind(kind) or WaveCatalog.has_boss(kind):
		key = WaveCatalog.sprite_id(kind)
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = _try_load_disk(key)
	if tex == null and PLACEHOLDER.has(key):
		# Placeholder art: reuse a lookalike silhouette until the real PNG lands.
		tex = _try_load_disk(PLACEHOLDER[key])
	if tex == null and key.begins_with("player_"):
		# Fallback chain: specific loadout → generic player → procedural
		tex = _try_load_disk("player")
	if tex == null:
		if not DISK.has(key) and not PLACEHOLDER.has(key) and not key.begins_with("player_"):
			push_error("[ShipSprites] unknown kind '%s' — procedural drone fallback" % kind)
		else:
			push_warning("[ShipSprites] missing PNG for '%s' — using procedural fallback" % kind)
		match key:
			"player", "player_default", "player_fortress", "player_raider", "player_destroyer":
				tex = _build_player()
			"fast":
				tex = _build_enemy(Color(1.05, 0.55, 0.18), Color(1.4, 0.9, 0.3), "fast")
			"zigzag":
				tex = _build_enemy(Color(0.35, 0.85, 1.15), Color(0.7, 1.3, 1.5), "zigzag")
			"shield":
				tex = _build_enemy(Color(0.4, 0.65, 1.2), Color(0.6, 1.1, 1.5), "shield")
			"splitter":
				tex = _build_enemy(Color(0.85, 0.3, 1.05), Color(1.2, 0.55, 1.4), "splitter")
			"mini":
				tex = _build_enemy(Color(1.05, 0.4, 0.85), Color(1.4, 0.7, 1.1), "mini")
			"spark":
				tex = _build_enemy(Color(0.45, 0.85, 1.5), Color(1.0, 1.5, 1.8), "spark")
			"tesla":
				tex = _build_enemy(Color(0.25, 0.45, 0.9), Color(0.7, 1.3, 1.8), "tesla")
			"gunner":
				tex = _build_enemy(Color(1.05, 0.4, 0.22), Color(1.55, 0.95, 0.35), "gunner")
			"burst_turret":
				tex = _build_enemy(Color(1.15, 0.5, 0.18), Color(1.6, 1.05, 0.4), "burst_turret")
			"overseer":
				tex = _build_boss(Color(0.95, 0.18, 0.32), Color(1.5, 0.7, 0.25), "overseer")
			"warden":
				tex = _build_boss(Color(0.55, 0.22, 0.95), Color(0.9, 0.5, 1.4), "warden")
			"harbinger":
				tex = _build_boss(Color(0.12, 0.9, 0.7), Color(0.45, 1.4, 1.15), "harbinger")
			"apex":
				tex = _build_boss(Color(1.0, 0.38, 0.15), Color(1.5, 0.85, 0.35), "apex")
			"nexus":
				tex = _build_boss(Color(0.75, 0.35, 1.1), Color(1.4, 0.55, 1.5), "nexus")
			"tyrant":
				tex = _build_boss(Color(0.72, 0.45, 1.15), Color(1.1, 0.65, 1.5), "tyrant")
			"tempest":
				tex = _build_boss(Color(0.4, 0.8, 1.5), Color(0.8, 1.4, 1.9), "tempest")
			"grower":
				tex = _build_enemy(Color(0.55, 1.2, 0.35), Color(0.95, 1.6, 0.65), "grower")
			"viscid":
				tex = _build_boss(Color(0.45, 1.15, 0.4), Color(1.2, 0.65, 1.35), "viscid")
			"diver":
				tex = _build_enemy(Color(0.5, 0.4, 1.5), Color(1.0, 0.75, 1.9), "diver")
			"kamikaze":
				tex = _build_enemy(Color(1.3, 0.4, 1.0), Color(1.6, 0.8, 1.35), "kamikaze")
			_:  # drone
				tex = _build_enemy(Color(0.98, 0.22, 0.38), Color(1.4, 0.85, 0.35), "drone")
	_cache[key] = tex
	return tex


## Accepts either a kind (DISK lookup) or a raw PNG path (placeholder reuse).
static func _try_load_disk(kind_or_path: String) -> Texture2D:
	if DISK.has(kind_or_path):
		return _load_png_texture(DISK[kind_or_path])
	return _load_png_texture(kind_or_path)


## Export packs textures as remapped .ctex. Prefer ResourceLoader (export-safe);
## buffer-decode PNG only as a dev fallback when imports are missing/stale.
static func _load_png_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path, "Texture2D")
		if res is Texture2D:
			return res as Texture2D
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var buf: PackedByteArray = f.get_buffer(f.get_length())
			var img := Image.new()
			var err := OK
			if path.ends_with(".png") or path.ends_with(".PNG"):
				err = img.load_png_from_buffer(buf)
			elif path.ends_with(".jpg") or path.ends_with(".jpeg") or path.ends_with(".JPG"):
				err = img.load_jpg_from_buffer(buf)
			else:
				err = img.load_png_from_buffer(buf)
			if err == OK and img.get_width() > 0:
				return ImageTexture.create_from_image(img)
	return null


static func _imported_ctex_path(png_path: String) -> String:
	# Kept for any call sites; loading now uses ResourceLoader directly.
	var import_path := png_path + ".import"
	if not FileAccess.file_exists(import_path):
		return ""
	var f := FileAccess.open(import_path, FileAccess.READ)
	if f == null:
		return ""
	var text := f.get_as_text()
	# path="res://.godot/imported/....ctex"
	var key := "path=\""
	var i := text.find(key)
	if i < 0:
		return ""
	i += key.length()
	var j := text.find("\"", i)
	if j < 0:
		return ""
	return text.substr(i, j - i)


static func get_shield_ring() -> Texture2D:
	## Full-body energy bubble around the shield tank (not the crescent PNG).
	## Crescent arc sat over the hull; bubble wraps the whole ship.
	if _cache.has("shield_ring"):
		return _cache["shield_ring"]
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(s * 0.5, s * 0.5)
	# Taller oval shell with bright rim + soft interior
	for y in s:
		for x in s:
			var dx := (float(x) - c.x) / 52.0
			var dy := (float(y) - c.y) / 58.0
			var d := sqrt(dx * dx + dy * dy)
			if d > 1.08:
				continue
			var a := 0.0
			if d > 0.82:
				a = clampf((1.05 - d) / 0.23, 0.0, 1.0) * 0.85
			elif d > 0.58:
				a = 0.14 + 0.22 * ((d - 0.58) / 0.24)
			else:
				a = 0.10 * (1.0 - d / 0.58)
			if a > 0.01:
				var col := Color(0.4, 1.05, 1.55, a)
				if d > 0.9:
					col = Color(0.8, 1.45, 1.9, a)
				elif d < 0.35:
					col = Color(0.55, 1.2, 1.7, a * 0.7)
				img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_cache["shield_ring"] = tex
	return tex


static func _build_player() -> Texture2D:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(s * 0.5, s * 0.52)
	_soft_circle(img, c + Vector2(0, 2), 22.0, Color(0.2, 0.7, 1.2, 0.18))
	_soft_tri(img, c + Vector2(-6, 0), c + Vector2(-26, 10), c + Vector2(-8, 12), Color(0.15, 0.45, 1.0, 0.95))
	_soft_tri(img, c + Vector2(6, 0), c + Vector2(26, 10), c + Vector2(8, 12), Color(0.15, 0.45, 1.0, 0.95))
	_soft_circle(img, c + Vector2(-24, 10), 3.5, Color(1.2, 0.35, 0.95, 0.9))
	_soft_circle(img, c + Vector2(24, 10), 3.5, Color(1.2, 0.35, 0.95, 0.9))
	_soft_tri(img, c + Vector2(0, -18), c + Vector2(-12, 12), c + Vector2(12, 12), Color(0.25, 0.85, 1.15, 1.0))
	_soft_circle(img, c + Vector2(0, 2), 8.0, Color(0.15, 0.55, 0.95, 0.85))
	_soft_circle(img, c + Vector2(0, -6), 5.0, Color(0.75, 1.5, 1.8, 0.95))
	_soft_circle(img, c + Vector2(-1, -7), 2.0, Color(1.3, 1.7, 2.0, 0.7))
	_soft_circle(img, c + Vector2(0, -16), 3.0, Color(0.55, 1.3, 1.6, 1.0))
	_soft_circle(img, c + Vector2(-6, 14), 3.5, Color(1.2, 0.6, 0.15, 0.95))
	_soft_circle(img, c + Vector2(6, 14), 3.5, Color(1.2, 0.6, 0.15, 0.95))
	_soft_circle(img, c + Vector2(-6, 17), 2.0, Color(1.4, 0.95, 0.3, 0.7))
	_soft_circle(img, c + Vector2(6, 17), 2.0, Color(1.4, 0.95, 0.3, 0.7))
	return ImageTexture.create_from_image(img)


static func _build_enemy(body: Color, accent: Color, style: String) -> Texture2D:
	var s := 56
	if style == "splitter":
		s = 72
	elif style == "gunner":
		s = 80
	elif style == "burst_turret":
		s = 96
	elif style == "mini":
		s = 40
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(s * 0.5, s * 0.5)
	var glow_r := s * 0.38
	_soft_circle(img, c, glow_r, Color(body.r, body.g, body.b, 0.2))

	match style:
		"fast":
			_soft_tri(img, c + Vector2(0, 16), c + Vector2(-10, -10), c + Vector2(10, -10), body)
			_soft_tri(img, c + Vector2(0, 16), c + Vector2(-5, 0), c + Vector2(5, 0), accent)
			_soft_circle(img, c + Vector2(0, -4), 4.0, accent)
		"zigzag":
			_soft_tri(img, c + Vector2(0, 12), c + Vector2(-14, 0), c + Vector2(0, -12), body)
			_soft_tri(img, c + Vector2(0, 12), c + Vector2(14, 0), c + Vector2(0, -12), body)
			_soft_circle(img, c, 5.0, accent)
			_soft_circle(img, c + Vector2(-10, -2), 2.5, Color(body.r, body.g, body.b, 0.7))
			_soft_circle(img, c + Vector2(10, -2), 2.5, Color(body.r, body.g, body.b, 0.7))
		"shield":
			_soft_circle(img, c, 14.0, body)
			_soft_circle(img, c + Vector2(0, 2), 10.0, Color(body.r * 0.6, body.g * 0.6, body.b * 0.7, 1.0))
			_soft_circle(img, c + Vector2(0, -8), 7.0, Color(0.5, 0.9, 1.3, 0.75))
			_soft_circle(img, c + Vector2(0, -2), 4.0, accent)
		"splitter":
			_soft_circle(img, c, 20.0, Color(body.r, body.g, body.b, 0.25))
			_soft_circle(img, c, 16.0, body)
			_soft_circle(img, c + Vector2(0, 2), 11.0, Color(body.r * 0.5, body.g * 0.35, body.b * 0.55, 1.0))
			_soft_circle(img, c + Vector2(-8, -4), 5.0, accent)
			_soft_circle(img, c + Vector2(8, -4), 5.0, accent)
			_soft_circle(img, c + Vector2(0, 6), 4.0, Color(1.3, 0.5, 1.2, 0.9))
		"mini":
			_soft_circle(img, c, 10.0, Color(body.r, body.g, body.b, 0.3))
			_soft_circle(img, c, 8.0, body)
			_soft_circle(img, c + Vector2(0, -2), 3.5, accent)
		"spark":
			# Crackle dart: jagged bolt arrow, white-hot core.
			_soft_tri(img, c + Vector2(0, 16), c + Vector2(-12, -12), c + Vector2(12, -12), body)
			_soft_tri(img, c + Vector2(0, 16), c + Vector2(-4, -8), c + Vector2(4, -8), accent)
			_soft_tri(img, c + Vector2(-10, -4), c + Vector2(-20, -14), c + Vector2(-4, -8), Color(body.r * 1.1, body.g * 1.1, body.b, 0.9))
			_soft_tri(img, c + Vector2(10, -4), c + Vector2(20, -14), c + Vector2(4, -8), Color(body.r * 1.1, body.g * 1.1, body.b, 0.9))
			_soft_circle(img, c + Vector2(0, 2), 4.5, accent)
			_soft_circle(img, c + Vector2(0, 0), 2.2, Color(1.6, 1.8, 2.0, 0.95))
		"tesla":
			# Coil tower: stacked cores + glowing charge dome on top.
			_soft_circle(img, c + Vector2(0, 2), 16.0, body)
			_soft_tri(img, c + Vector2(0, 22), c + Vector2(-10, 6), c + Vector2(10, 6), Color(body.r * 0.6, body.g * 0.6, body.b * 0.85, 1.0))
			_soft_tri(img, c + Vector2(-12, -2), c + Vector2(-22, 6), c + Vector2(-8, 4), Color(body.r * 0.85, body.g * 0.85, body.b, 0.95))
			_soft_tri(img, c + Vector2(12, -2), c + Vector2(22, 6), c + Vector2(8, 4), Color(body.r * 0.85, body.g * 0.85, body.b, 0.95))
			_soft_circle(img, c + Vector2(0, -6), 7.0, accent)
			_soft_circle(img, c + Vector2(0, -10), 4.0, Color(1.2, 1.6, 1.9, 0.95))
			_soft_circle(img, c + Vector2(-6, 6), 2.5, Color(accent.r, accent.g, accent.b, 0.8))
			_soft_circle(img, c + Vector2(6, 6), 2.5, Color(accent.r, accent.g, accent.b, 0.8))
		"gunner":
			# Larger blocky hull + bright under-barrel so “this one shoots” reads at a glance.
			_soft_tri(img, c + Vector2(0, 18), c + Vector2(-20, -10), c + Vector2(20, -10), body)
			_soft_circle(img, c + Vector2(0, -2), 11.0, Color(body.r * 0.5, body.g * 0.25, body.b * 0.2, 1.0))
			_soft_circle(img, c + Vector2(0, -5), 6.0, accent)
			_soft_tri(img, c + Vector2(-16, 0), c + Vector2(-30, -14), c + Vector2(-10, -6), Color(body.r * 0.85, body.g * 0.35, body.b * 0.25, 0.95))
			_soft_tri(img, c + Vector2(16, 0), c + Vector2(30, -14), c + Vector2(10, -6), Color(body.r * 0.85, body.g * 0.35, body.b * 0.25, 0.95))
			# Underslung cannon barrel (points “down” toward player)
			_soft_tri(img, c + Vector2(0, 28), c + Vector2(-6, 8), c + Vector2(6, 8), Color(0.35, 0.25, 0.28, 1.0))
			_soft_circle(img, c + Vector2(0, 24), 4.5, Color(1.6, 0.9, 0.35, 1.0))
			_soft_circle(img, c + Vector2(0, 28), 2.6, Color(1.8, 1.4, 0.7, 0.95))
		"burst_turret":
			# Wide chassis + dual muzzles (3-shot fan mid-tier) — reads as a mini fort.
			_soft_circle(img, c, 26.0, Color(body.r, body.g, body.b, 0.22))
			_soft_tri(img, c + Vector2(0, 16), c + Vector2(-26, -12), c + Vector2(26, -12), body)
			_soft_circle(img, c + Vector2(0, 0), 14.0, Color(body.r * 0.45, body.g * 0.22, body.b * 0.15, 1.0))
			_soft_circle(img, c + Vector2(0, -3), 8.0, accent)
			_soft_tri(img, c + Vector2(-11, 30), c + Vector2(-17, 8), c + Vector2(-5, 8), Color(0.3, 0.22, 0.25, 1.0))
			_soft_tri(img, c + Vector2(11, 30), c + Vector2(5, 8), c + Vector2(17, 8), Color(0.3, 0.22, 0.25, 1.0))
			_soft_circle(img, c + Vector2(-11, 26), 4.0, Color(1.55, 0.85, 0.3, 1.0))
			_soft_circle(img, c + Vector2(11, 26), 4.0, Color(1.55, 0.85, 0.3, 1.0))
			_soft_circle(img, c + Vector2(0, 12), 4.0, Color(1.7, 1.2, 0.45, 0.9))
		_:  # drone
			_soft_tri(img, c + Vector2(0, 14), c + Vector2(-12, -8), c + Vector2(12, -8), body)
			_soft_circle(img, c + Vector2(0, -2), 7.0, Color(body.r * 0.55, body.g * 0.25, body.b * 0.3, 1.0))
			_soft_circle(img, c + Vector2(0, -4), 4.0, accent)
			_soft_tri(img, c + Vector2(-10, -2), c + Vector2(-18, -12), c + Vector2(-6, -6), Color(body.r * 0.9, body.g * 0.4, body.b * 0.4, 0.95))
			_soft_tri(img, c + Vector2(10, -2), c + Vector2(18, -12), c + Vector2(6, -6), Color(body.r * 0.9, body.g * 0.4, body.b * 0.4, 0.95))

	return ImageTexture.create_from_image(img)


static func _build_boss(body: Color, accent: Color, style: String) -> Texture2D:
	var s := 96
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(s * 0.5, s * 0.52)
	_soft_circle(img, c, 36.0, Color(body.r, body.g, body.b, 0.18))

	match style:
		"warden":
			_soft_circle(img, c, 26.0, body)
			_soft_circle(img, c + Vector2(0, 4), 18.0, Color(body.r * 0.45, body.g * 0.3, body.b * 0.55, 1.0))
			_soft_circle(img, c + Vector2(-24, 4), 10.0, Color(body.r * 0.8, body.g * 0.5, body.b * 0.9, 0.95))
			_soft_circle(img, c + Vector2(24, 4), 10.0, Color(body.r * 0.8, body.g * 0.5, body.b * 0.9, 0.95))
			_soft_circle(img, c + Vector2(0, -2), 10.0, accent)
			_soft_circle(img, c + Vector2(0, -4), 5.0, Color(1.4, 1.0, 1.6, 0.85))
			_soft_tri(img, c + Vector2(-12, -14), c + Vector2(-28, -32), c + Vector2(-4, -18), Color(body.r * 1.1, body.g * 0.6, body.b, 0.95))
			_soft_tri(img, c + Vector2(12, -14), c + Vector2(28, -32), c + Vector2(4, -18), Color(body.r * 1.1, body.g * 0.6, body.b, 0.95))
		"harbinger":
			_soft_tri(img, c + Vector2(0, 28), c + Vector2(-20, -16), c + Vector2(20, -16), body)
			_soft_tri(img, c + Vector2(0, 28), c + Vector2(-10, 0), c + Vector2(10, 0), Color(body.r * 0.5, body.g * 0.7, body.b * 0.6, 1.0))
			_soft_circle(img, c + Vector2(0, -4), 9.0, accent)
			_soft_circle(img, c + Vector2(0, -6), 4.0, Color(0.8, 1.6, 1.4, 0.9))
			_soft_tri(img, c + Vector2(-14, 0), c + Vector2(-32, 12), c + Vector2(-10, 10), Color(body.r * 0.7, body.g, body.b * 0.8, 0.9))
			_soft_tri(img, c + Vector2(14, 0), c + Vector2(32, 12), c + Vector2(10, 10), Color(body.r * 0.7, body.g, body.b * 0.8, 0.9))
		"tempest":
			# Ion-storm cruiser: swept hull + crackling prongs around a core.
			_soft_circle(img, c, 30.0, Color(body.r, body.g, body.b, 0.2))
			_soft_tri(img, c + Vector2(0, 26), c + Vector2(-26, -14), c + Vector2(26, -14), body)
			_soft_tri(img, c + Vector2(0, 26), c + Vector2(-14, -6), c + Vector2(14, -6), Color(body.r * 0.45, body.g * 0.6, body.b * 0.85, 1.0))
			_soft_circle(img, c + Vector2(0, -4), 11.0, accent)
			_soft_circle(img, c + Vector2(0, -6), 6.0, Color(1.4, 1.7, 2.0, 0.95))
			_soft_tri(img, c + Vector2(-16, -6), c + Vector2(-36, -24), c + Vector2(-8, -12), Color(body.r * 1.1, body.g * 1.15, body.b, 0.9))
			_soft_tri(img, c + Vector2(16, -6), c + Vector2(36, -24), c + Vector2(8, -12), Color(body.r * 1.1, body.g * 1.15, body.b, 0.9))
			_soft_circle(img, c + Vector2(-22, 8), 4.0, Color(0.9, 1.3, 1.6, 0.9))
			_soft_circle(img, c + Vector2(22, 8), 4.0, Color(0.9, 1.3, 1.6, 0.9))
		_:  # overseer / apex fallback
			_soft_circle(img, c, 24.0, Color(body.r, body.g, body.b, 0.3))
			_soft_tri(img, c + Vector2(0, 22), c + Vector2(-22, -10), c + Vector2(22, -10), body)
			_soft_circle(img, c + Vector2(0, 0), 12.0, Color(body.r * 0.4, body.g * 0.15, body.b * 0.2, 1.0))
			_soft_circle(img, c + Vector2(0, -2), 9.0, accent)
			_soft_circle(img, c + Vector2(0, -4), 4.0, Color(1.6, 1.1, 0.4, 0.85))
			_soft_tri(img, c + Vector2(-14, -12), c + Vector2(-30, -30), c + Vector2(-6, -16), Color(1.1, 0.35, 0.2, 0.95))
			_soft_tri(img, c + Vector2(14, -12), c + Vector2(30, -30), c + Vector2(6, -16), Color(1.1, 0.35, 0.2, 0.95))
			_soft_circle(img, c + Vector2(-16, 10), 4.0, Color(0.6, 0.15, 0.2, 1.0))
			_soft_circle(img, c + Vector2(16, 10), 4.0, Color(0.6, 0.15, 0.2, 1.0))

	return ImageTexture.create_from_image(img)


# --- Low-level soft draw helpers (procedural fallback) -----------------------

static func _soft_circle(img: Image, center: Vector2, radius: float, color: Color) -> void:
	var r := int(ceil(radius + 1.5))
	var x0 := maxi(0, int(center.x) - r)
	var y0 := maxi(0, int(center.y) - r)
	var x1 := mini(img.get_width() - 1, int(center.x) + r)
	var y1 := mini(img.get_height() - 1, int(center.y) + r)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center)
			var a := clampf(1.0 - (d - radius + 1.2) / 1.6, 0.0, 1.0)
			if a <= 0.0:
				continue
			var col := color
			col.a *= a
			_blend(img, x, y, col)


static func _ring(img: Image, center: Vector2, radius: float, thickness: float, color: Color) -> void:
	var r := int(ceil(radius + thickness + 1.5))
	var x0 := maxi(0, int(center.x) - r)
	var y0 := maxi(0, int(center.y) - r)
	var x1 := mini(img.get_width() - 1, int(center.x) + r)
	var y1 := mini(img.get_height() - 1, int(center.y) + r)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center)
			var dist_from_ring := absf(d - radius)
			var a := clampf(1.0 - dist_from_ring / thickness, 0.0, 1.0)
			if a <= 0.0:
				continue
			var col := color
			col.a *= a
			_blend(img, x, y, col)


static func _soft_tri(img: Image, a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	var min_x := maxi(0, int(floor(minf(a.x, minf(b.x, c.x))) - 1))
	var max_x := mini(img.get_width() - 1, int(ceil(maxf(a.x, maxf(b.x, c.x))) + 1))
	var min_y := maxi(0, int(floor(minf(a.y, minf(b.y, c.y))) - 1))
	var max_y := mini(img.get_height() - 1, int(ceil(maxf(a.y, maxf(b.y, c.y))) + 1))
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var d := _signed_dist_tri(p, a, b, c)
			var a_edge := clampf(0.85 - d, 0.0, 1.0)
			if a_edge <= 0.0:
				continue
			var col := color
			col.a *= a_edge
			_blend(img, x, y, col)


static func _signed_dist_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> float:
	var ab := b - a
	var bc := c - b
	var ca := a - c
	var ap := p - a
	var bp := p - b
	var cp := p - c
	var c0 := ab.x * ap.y - ab.y * ap.x
	var c1 := bc.x * bp.y - bc.y * bp.x
	var c2 := ca.x * cp.y - ca.y * cp.x
	var inside := (c0 >= 0.0 and c1 >= 0.0 and c2 >= 0.0) or (c0 <= 0.0 and c1 <= 0.0 and c2 <= 0.0)
	var d0 := _dist_to_segment(p, a, b)
	var d1 := _dist_to_segment(p, b, c)
	var d2 := _dist_to_segment(p, c, a)
	var edge := minf(d0, minf(d1, d2))
	return -edge if inside else edge


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _blend(img: Image, x: int, y: int, col: Color) -> void:
	var dst := img.get_pixel(x, y)
	var out_a := col.a + dst.a * (1.0 - col.a)
	if out_a <= 0.001:
		return
	var out := Color(
		(col.r * col.a + dst.r * dst.a * (1.0 - col.a)) / out_a,
		(col.g * col.a + dst.g * dst.a * (1.0 - col.a)) / out_a,
		(col.b * col.a + dst.b * dst.a * (1.0 - col.a)) / out_a,
		out_a
	)
	img.set_pixel(x, y, out)
