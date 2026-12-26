class_name Sfx
## Sounds synthesised in code, so the project ships no audio files yet.

const RATE := 22050
static var _cache := {}

static func stream(kind: String) -> AudioStreamWAV:
	if _cache.has(kind):
		return _cache[kind]
	# [length s, noise mix, tone Hz, decay, volume]
	var p: Array = {
		"shot": [0.35, 0.85, 90.0, 14.0, 1.0], "dry": [0.05, 0.4, 1800.0, 80.0, 0.5],
		"mag": [0.12, 0.5, 320.0, 30.0, 0.7], "step": [0.09, 0.9, 70.0, 45.0, 0.25],
		"hit": [0.15, 0.3, 220.0, 25.0, 0.6], "door": [0.4, 0.6, 110.0, 8.0, 0.4],
		"beep": [0.18, 0.0, 880.0, 9.0, 0.5],
		"zap": [0.25, 0.3, 620.0, 16.0, 0.8], "voice": [0.28, 0.1, 210.0, 7.0, 0.5],
		"alert": [0.7, 0.0, 540.0, 2.5, 0.6],
		"hover": [0.04, 0.0, 1400.0, 60.0, 0.2], "click": [0.09, 0.05, 720.0, 30.0, 0.5],
		"back": [0.1, 0.05, 420.0, 30.0, 0.45], "whoosh": [0.25, 0.9, 60.0, 12.0, 0.18],
		"intro": [2.2, 0.08, 98.0, 1.3, 0.6], "win": [0.9, 0.0, 660.0, 3.0, 0.45],
		"lose": [0.9, 0.1, 147.0, 3.0, 0.55],
	}[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var n := int(p[0] * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		low = lerpf(low, rng.randf_range(-1, 1), 0.45)
		var warp := 1.0 + (0.12 * sin(TAU * 11.0 * t) if kind in ["voice", "alert", "zap"] else 0.0)
		var v: float = (low * p[1] * 1.6 + sin(TAU * p[2] * t * (1.0 - t * 0.5 if kind == "zap" else 1.0) + (warp - 1.0) * 9.0) * (1.0 - p[1])) * exp(-t * p[3]) * p[4]
		data.encode_s16(i * 2, int(clampf(v, -1, 1) * 32000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	_cache[kind] = s
	return s

static func play(parent: Node, kind: String, pos: Vector3) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = stream(kind)
	a.unit_size = 6.0
	Settings.ensure_buses()
	a.bus = "SFX"
	parent.add_child(a)
	a.global_position = pos
	a.finished.connect(a.queue_free)
	a.play()

## Seamless city hum: whole-cycle tones under a slow swell.
static func ambience() -> AudioStreamWAV:
	if _cache.has("ambience"):
		return _cache["ambience"]
	var n := RATE * 4
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var v := sin(TAU * 55.0 * t) * 0.3 + sin(TAU * 82.5 * t) * 0.14 + sin(TAU * 220.25 * t) * 0.05 * (0.5 + 0.5 * sin(TAU * 0.25 * t))
		data.encode_s16(i * 2, int(v * 32000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = n
	_cache["ambience"] = s
	return s
