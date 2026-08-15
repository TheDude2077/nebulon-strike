extends Node

## Lightweight SFX player.
## Loads via ResourceLoader (export remaps WAV → .sample). Rapid fire uses a
## small voice pool so we never hard-stop the same player.

var _players: Dictionary = {}  # name -> AudioStreamPlayer (single-voice)
var _pools: Dictionary = {}  # name -> Array[AudioStreamPlayer]
var _pool_i: Dictionary = {}  # round-robin index
var _ok: bool = false
var _last_play_ms: Dictionary = {}  # rate-limit map

const SFX_DIR := "res://assets/sounds/sfx/"
const FILES := {
	"shoot": "shoot.wav",
	"hit": "hit.wav",
	"boss_hit": "boss_hit.wav",
	"kill": "kill.wav",
	"hurt": "hurt.wav",
	"portal": "portal.wav",
	"victory": "victory.wav",
	"defeat": "defeat.wav",
	"start": "start.wav",
	"phase": "phase.wav",
	"laser_charge": "laser_charge.wav",
	"laser_fire": "laser_fire.wav",
	"apex_beam": "apex_beam.wav",
	"plasma": "plasma_gun.wav",
	"death": "death.wav",
	"alarm": "alarm.wav",
	"leak": "leak.wav",
	"heal": "heal.wav",
}

## Voices for high-rate SFX (layered soft blips, no restart crackle).
const POOL_SIZE := {
	"shoot": 5,
	"hit": 3,
	"boss_hit": 2,
}

# Minimum ms between restarts of the same one-shot (reduces shoot/hit spam)
const COOLDOWN_MS := {
	"shoot": 50,
	"hit": 40,
	"boss_hit": 50,
}

## Target volumes — equalized so combat bed feels even.
## (Shoot was too quiet; hurt/kill/boss_hit were too hot.)
func _default_volume(key: String) -> float:
	match key:
		"shoot":
			return -10.0
		"hit":
			return -11.0
		"boss_hit":
			return -10.0
		"kill":
			return -10.5
		"hurt":
			return -7.0  # must cut through music; muffled sample is not loud by nature
		"portal":
			return -9.5
		"victory":
			return -7.0
		"defeat":
			return -8.0
		"start":
			return -9.0
		"phase":
			return -10.0
		"laser_charge":
			return -8.5  # rising whine — readable telegraph over music
		"laser_fire":
			return -10.0  # match combat bed (phase / boss_hit); WAV peak-normalized
		"apex_beam":
			return -10.0  # Apex boss + arena barrier beam — same bed as laser_fire
		"plasma":
			return -9.0  # overdrive arc — rare, loud; cut through the bed
		"death":
			return -7.0  # player ship explodes — the biggest moment, must cut through
		"alarm":
			return -8.0  # boss warning klaxon
		"leak":
			return -9.0
		"heal":
			return -8.0
		_:
			return -10.0

func _ready() -> void:
	var loaded := 0
	for key in FILES:
		var path: String = SFX_DIR + FILES[key]
		var stream := _load_wav(path)
		if stream == null:
			push_warning("[Sfx] Failed to load: %s" % path)
			continue
		var n := int(POOL_SIZE.get(key, 1))
		if n > 1:
			var arr: Array = []
			for i in n:
				var p := AudioStreamPlayer.new()
				p.name = "Sfx_%s_%d" % [key, i]
				p.stream = stream
				p.bus = "Master"
				p.volume_db = _default_volume(key)
				add_child(p)
				arr.append(p)
			_pools[key] = arr
			_pool_i[key] = 0
		else:
			var p := AudioStreamPlayer.new()
			p.name = "Sfx_%s" % key
			p.stream = stream
			p.bus = "Master"
			p.volume_db = _default_volume(key)
			add_child(p)
			_players[key] = p
		loaded += 1
	_ok = loaded > 0
	print("[Sfx] Loaded %d/%d sounds" % [loaded, FILES.size()])

func _load_wav(path: String) -> AudioStream:
	# Export remaps res:// WAV → .sample. load_from_file on the remapped path
	# fails silently → no SFX in the Windows .exe. ResourceLoader is correct.
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path, "AudioStream")
		if res is AudioStreamWAV:
			var wav: AudioStreamWAV = (res as AudioStreamWAV).duplicate()
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
			return wav
		if res is AudioStream:
			return res as AudioStream
	# Dev fallback: raw file on disk (editor / missing import).
	if FileAccess.file_exists(path):
		var stream: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
		if stream:
			stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
			return stream
	return null

func play(sfx_name: String, pitch_scale: float = 1.0) -> void:
	var now := Time.get_ticks_msec()
	if COOLDOWN_MS.has(sfx_name):
		var last: int = int(_last_play_ms.get(sfx_name, -99999))
		if now - last < int(COOLDOWN_MS[sfx_name]):
			return
		_last_play_ms[sfx_name] = now

	var pitch := clampf(pitch_scale, 0.5, 2.0)
	if _pools.has(sfx_name):
		var arr: Array = _pools[sfx_name]
		if arr.is_empty():
			return
		var idx: int = int(_pool_i.get(sfx_name, 0)) % arr.size()
		_pool_i[sfx_name] = idx + 1
		var p: AudioStreamPlayer = arr[idx]
		p.pitch_scale = pitch
		if not p.playing:
			p.play()
		else:
			p.stop()
			p.play()
		return

	if not _players.has(sfx_name):
		return
	var single: AudioStreamPlayer = _players[sfx_name]
	single.pitch_scale = pitch
	if single.playing and (sfx_name == "hit" or sfx_name == "boss_hit" or sfx_name == "laser_charge" or sfx_name == "laser_fire"):
		single.stop()
	single.play()


func stop(sfx_name: String) -> void:
	if _pools.has(sfx_name):
		for p in _pools[sfx_name]:
			if p is AudioStreamPlayer and (p as AudioStreamPlayer).playing:
				(p as AudioStreamPlayer).stop()
		return
	if _players.has(sfx_name):
		var single: AudioStreamPlayer = _players[sfx_name]
		if single.playing:
			single.stop()


func is_ready_audio() -> bool:
	return _ok
