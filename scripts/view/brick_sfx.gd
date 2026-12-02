class_name BrickSfx
extends Node
## 체스 벽돌깨기 효과음 (파일 없이 그 자리에서 만듦). 콤보가 오를수록 pitch 를 올려 부름.

var _players: Array[AudioStreamPlayer] = []
var _cache := {}
const RATE := 22050

func _ready() -> void:
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.volume_db = -9.0
		add_child(p)
		_players.append(p)

func play(kind: String, pitch: float = 1.0, vol: float = 0.0) -> void:
	if not _cache.has(kind):
		_cache[kind] = _make(kind)
	for p in _players:
		if not p.playing:
			p.stream = _cache[kind]
			p.pitch_scale = clampf(pitch, 0.3, 4.0)
			p.volume_db = -9.0 + vol
			p.play()
			return

func _make(kind: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var dur: float = {"hit": 0.07, "break": 0.16, "paddle": 0.09, "wall": 0.04, "check": 0.5, "promote": 0.45,
		"king": 0.3, "win": 1.1, "jump": 0.18, "shard": 0.05, "mate": 1.0, "crack": 0.28, "burst": 0.22,
		"stung": 0.25, "launch": 0.1, "pick": 0.05}.get(kind, 0.08)
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := t / dur
		var env := 1.0 - x
		var v := 0.0
		match kind:
			"hit":
				v = signf(sin(TAU * 660.0 * t)) * 0.4 * env * env
			"break":
				ph += TAU * lerpf(520.0, 140.0, x) / RATE
				v = (signf(sin(ph)) * 0.45 + rng.randf_range(-0.45, 0.45) * env) * env
			"paddle":
				ph += TAU * lerpf(260.0, 180.0, x) / RATE
				v = sin(ph) * 0.8 * env
			"wall":
				v = sin(TAU * 1200.0 * t) * 0.25 * env * env
			"shard":
				v = signf(sin(TAU * 1500.0 * t)) * 0.18 * env
			"pick":
				v = sin(TAU * 900.0 * t) * 0.3 * env
			"launch":
				ph += TAU * lerpf(300.0, 700.0, x) / RATE
				v = signf(sin(ph)) * 0.25 * env
			"jump":
				ph += TAU * lerpf(400.0, 1400.0, x) / RATE
				v = sin(ph) * 0.4 * env
			"crack":
				v = (rng.randf_range(-1.0, 1.0) * 0.6 + signf(sin(TAU * 90.0 * t)) * 0.4) * env * env
			"burst":
				ph += TAU * lerpf(900.0, 300.0, x) / RATE
				v = (signf(sin(ph)) * 0.3 + rng.randf_range(-0.3, 0.3)) * env
			"stung":
				v = signf(sin(TAU * 140.0 * t)) * 0.35 * (1.0 if fmod(t, 0.06) < 0.03 else 0.0) * env
			"king":
				ph += TAU * lerpf(160.0, 55.0, x) / RATE
				v = (sin(ph) * 0.9 + rng.randf_range(-0.3, 0.3) * env) * env
			"check":
				var f := 440.0 if x < 0.4 else 330.0
				v = signf(sin(TAU * f * t)) * 0.3 * env
			"mate":
				ph += TAU * lerpf(330.0, 80.0, x) / RATE
				v = signf(sin(ph)) * 0.35 * env
			"promote":
				var notes := [523.0, 659.0, 784.0, 1047.0]
				var f2: float = notes[mini(3, int(x * 4.0))]
				v = signf(sin(TAU * f2 * t)) * 0.28 * (1.0 - fmod(x * 4.0, 1.0) * 0.5)
			"win":
				var notes2 := [523.0, 659.0, 784.0, 1047.0, 784.0, 1047.0]
				var f3: float = notes2[mini(5, int(x * 6.0))]
				v = (signf(sin(TAU * f3 * t)) * 0.25 + sin(TAU * f3 * 0.5 * t) * 0.2) * minf(1.0, env * 2.0)
		var s := int(clampf(v, -1.0, 1.0) * 30000.0)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
