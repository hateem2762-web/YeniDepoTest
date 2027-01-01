extends Node
## Procedurally synthesizes all zombie-mode sound effects at runtime as
## AudioStreamWAV resources. No external audio assets / imports required.

var _cache: Dictionary = {}
var _initialized: bool = false

const MIX_RATE := 22050


func _ready():
	build_all()


func build_all():
	if _initialized:
		return
	_initialized = true
	_cache["pistol"] = _gunshot(0.26, 26.0, 95.0, 135.0, 0.85, 1337)
	_cache["shotgun"] = _gunshot(0.52, 11.0, 190.0, 82.0, 1.0, 7331)
	_cache["rifle"] = _gunshot(0.19, 42.0, 140.0, 165.0, 0.72, 4242)
	_cache["dry_fire"] = _click(0.055, 2600.0, 0.35, 99)
	_cache["reload"] = _reload(0.24, 555)
	_cache["flesh_hit"] = _flesh_hit(false, 88)
	_cache["headshot"] = _flesh_hit(true, 177)
	_cache["zombie_growl"] = _zombie_voice(0.85, 92.0, 0.65, 2024)
	_cache["zombie_screech"] = _zombie_voice(0.55, 175.0, 1.0, 808)
	_cache["zombie_death"] = _zombie_voice(1.1, 74.0, 0.85, 616)
	_cache["player_hurt"] = _player_hurt(919)
	_cache["wave_horn"] = _horn(1.6, 313)
	_cache["ambient"] = _ambient(4.0)
	_cache["pickup"] = _pickup(0.25)


func get_sound(key: String) -> AudioStreamWAV:
	if !_initialized:
		build_all()
	return _cache.get(key, null)


func play_2d(key: String, volume_db: float = 0.0, pitch: float = 1.0):
	var stream := get_sound(key)
	if !stream:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.autoplay = true
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.current_scene:
		tree.current_scene.add_child(player)
		player.finished.connect(player.queue_free)
	else:
		player.queue_free()


func play_3d(key: String, world_pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0):
	var stream := get_sound(key)
	if !stream:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.unit_size = 4.0
	player.max_distance = 60.0
	player.autoplay = true
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.current_scene:
		tree.current_scene.add_child(player)
		player.global_position = world_pos
		player.finished.connect(player.queue_free)
	else:
		player.queue_free()


func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


## Sharp transient crack + filtered noise body + low-end thump.
func _gunshot(duration: float, body_decay: float, lowpass: float, thump_hz: float, volume: float, seed: int) -> AudioStreamWAV:
	var n := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var lp := 0.0
	var lp2 := 0.0
	for i in range(n):
		var t := float(i) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, clampf(lowpass / 22050.0 * 6.0, 0.02, 0.9))
		lp2 = lerpf(lp2, lp, 0.25)
		var crack := noise * exp(-t * 110.0) * 0.9
		var body := lp2 * exp(-t * body_decay) * 0.95
		var thump := sin(TAU * thump_hz * t * (1.0 - 0.35 * t / duration)) * exp(-t * 18.0) * 0.45
		# Short room reflection tail
		var tail := 0.0
		if t > 0.055:
			tail = lp2 * exp(-(t - 0.055) * (body_decay * 0.8)) * 0.22
		samples[i] = (crack + body + thump + tail) * volume
	return _to_wav(samples)


func _click(duration: float, freq: float, volume: float, seed: int) -> AudioStreamWAV:
	var n := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in range(n):
		var t := float(i) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var metallic := sin(TAU * freq * t) + 0.5 * sin(TAU * freq * 1.63 * t)
		samples[i] = (noise * 0.5 + metallic * 0.5) * exp(-t * 120.0) * volume
	return _to_wav(samples)


func _reload(duration: float, seed: int) -> AudioStreamWAV:
	var n := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in range(n):
		var t := float(i) / MIX_RATE
		var s := 0.0
		# Magazine out / click
		s += (rng.randf_range(-1.0, 1.0) * 0.5 + sin(TAU * 1900.0 * t) * 0.5) * exp(-t * 90.0) * 0.35
		# Magazine in + slide rack
		if t > 0.10:
			var t2 := t - 0.10
			s += (rng.randf_range(-1.0, 1.0) * 0.6 + sin(TAU * 1200.0 * t2) * 0.4) * exp(-t2 * 70.0) * 0.5
		if t > 0.17:
			var t3 := t - 0.17
			s += sin(TAU * 3100.0 * t3) * exp(-t3 * 130.0) * 0.3
		samples[i] = s
	return _to_wav(samples)


func _flesh_hit(headshot: bool, seed: int) -> AudioStreamWAV:
	var duration := 0.16 if headshot else 0.13
	var n := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var lp := 0.0
	for i in range(n):
		var t := float(i) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.22)
		var thud := sin(TAU * (130.0 if headshot else 85.0) * t) * exp(-t * 32.0) * 0.55
		var splat := lp * exp(-t * (28.0 if headshot else 38.0)) * 0.65
		var crack := noise * exp(-t * 160.0) * (0.45 if headshot else 0.12)
		samples[i] = (thud + splat + crack) * 0.85
	return _to_wav(samples)


func _zombie_voice(duration: float, base_freq: float, volume: float, seed: int) -> AudioStreamWAV:
	var n := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var phase := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / MIX_RATE
		var progress := t / duration
		var env := sin(PI * progress) * (0.75 + 0.25 * sin(TAU * 6.0 * t))
		var f := base_freq * (1.0 + 0.16 * sin(TAU * 4.5 * t) - 0.22 * progress)
		phase += TAU * f / MIX_RATE
		var raw := sin(phase) * 0.5 + sin(phase * 2.01) * 0.28 + sin(phase * 3.03) * 0.14
		# Throaty rasp
		var rasp := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, rasp, 0.12)
		samples[i] = clampf((raw * 0.8 + lp * 0.35) * env * volume, -1.0, 1.0)
	return _to_wav(samples)


func _player_hurt(seed: int) -> AudioStreamWAV:
	var samples := _zombie_voice(0.42, 130.0, 0.8, seed)
	return samples


func _horn(duration: float, seed: int) -> AudioStreamWAV:
	var n := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in range(n):
		var t := float(i) / MIX_RATE
		var env := minf(t / 0.18, 1.0) * exp(-maxf(t - 0.5, 0.0) * 2.1)
		var drone := sin(TAU * 55.0 * t) * 0.45 + sin(TAU * 82.4 * t) * 0.3 + sin(TAU * 110.3 * t) * 0.15
		var air := rng.randf_range(-1.0, 1.0) * 0.06
		samples[i] = (drone + air) * env * 0.65
	return _to_wav(samples)


func _ambient(duration: float) -> AudioStreamWAV:
	var n := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var lp := 0.0
	for i in range(n):
		var t := float(i) / MIX_RATE
		var p := t / duration
		# Integer-cycle tones over the loop duration for a seamless loop
		var drone := sin(TAU * 55.0 * t) * 0.10 + sin(TAU * 82.5 * t) * 0.055
		var wind := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, wind, 0.008)
		var gust := 0.65 + 0.35 * sin(TAU * p)
		samples[i] = (drone + lp * 0.5 * gust) * 0.55
	var wav := _to_wav(samples)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n - 1
	return wav


func _pickup(duration: float) -> AudioStreamWAV:
	var n := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var t := float(i) / MIX_RATE
		var f := 420.0 + 260.0 * (t / duration)
		samples[i] = (sin(TAU * f * t) * 0.5 + sin(TAU * f * 1.5 * t) * 0.2) * exp(-t * 10.0) * 0.4
	return _to_wav(samples)
