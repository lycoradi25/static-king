class_name Sfx
extends Node
## 효과음을 그 자리에서 만들어 냄 (파일 없음). 낡은 TV 스피커 느낌: 낮은 비트 · 잡음.

var _players: Array[AudioStreamPlayer] = []
var _cache := {}
const RATE := 22050

func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)

func play(kind: String, pitch: float = 1.0) -> void:
	if not _cache.has(kind):
		_cache[kind] = _make(kind)
	for p in _players:
		if not p.playing:
			p.stream = _cache[kind]
			p.pitch_scale = pitch
			p.play()
			return

func _make(kind: String) -> AudioStreamWAV:
	var data := PackedByteArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var dur := 0.08
	match kind:
		"static": dur = 0.45
		"capture": dur = 0.16
		"coin": dur = 0.18
		"win": dur = 0.7
		"lose": dur = 0.9
		"check": dur = 0.22
		"charm": dur = 0.26
	var n := int(RATE * dur)
	data.resize(n * 2)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := 1.0 - float(i) / n
		var v := 0.0
		match kind:
			"click":
				v = sin(TAU * 900.0 * t) * env * env
			"move":
				v = (sin(TAU * 180.0 * t) * 0.7 + rng.randf_range(-0.3, 0.3)) * env * env * env
			"capture":
				ph += TAU * lerp(220.0, 70.0, t / dur) / RATE
				v = (signf(sin(ph)) * 0.5 + rng.randf_range(-0.4, 0.4)) * env * env
			"coin":
				var f := 1320.0 if t < 0.07 else 1760.0
				v = signf(sin(TAU * f * t)) * 0.35 * env
			"static":
				v = rng.randf_range(-1.0, 1.0) * 0.55 * (0.6 + 0.4 * sin(t * 90.0)) * env
			"check":
				v = signf(sin(TAU * 440.0 * t)) * 0.3 * (1.0 if fmod(t, 0.1) < 0.06 else 0.0) * env
			"win":
				var notes := [523.0, 659.0, 784.0, 1046.0]
				var f2: float = notes[min(int(t / 0.15), 3)]
				v = signf(sin(TAU * f2 * t)) * 0.3 * env
			"charm":
				# 부적: 짧고 밝은 종 (기본음 + 5도 위 + 높은 반짝임)
				var e2 := env * env * env
				v = (sin(TAU * 1046.0 * t) * 0.45 + sin(TAU * 1568.0 * t) * 0.25 + signf(sin(TAU * 2093.0 * t)) * 0.08 * (1.0 if t < 0.03 else 0.0)) * e2
			"lose":
				ph += TAU * lerp(300.0, 40.0, t / dur) / RATE
				v = (sin(ph) * 0.6 + rng.randf_range(-0.35, 0.35)) * env
		var s := int(clampf(v, -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, s)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
