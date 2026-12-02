class_name BrickFx
extends RefCounted
## 체스 벽돌깨기 손맛 그림: 조각 (파티클) · 떠오르는 글 · 퍼지는 고리 · 룩 금 줄 · 비숍 대각선 줄.
## 좌표 = 판 좌표 (BrickGame). 그릴 때 off 를 더함.

var parts: Array[Dictionary] = []
var pops: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var lines: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

func burst(pos: Vector2, col: Color, n: int, spd: float, size: float = 4.0) -> void:
	for i in n:
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.3, 1.0) * spd
		parts.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * s + Vector2(0, -spd * 0.25),
			"col": col, "life": rng.randf_range(0.35, 0.8), "t": 0.0, "size": rng.randf_range(size * 0.5, size),
			"rot": rng.randf() * TAU})

func pop(pos: Vector2, text: String, col: Color, size: int = 18, life: float = 0.8) -> void:
	pops.append({"pos": pos, "text": text, "col": col, "size": size, "life": life, "t": 0.0})

func ring(pos: Vector2, col: Color, r1: float, life: float = 0.35) -> void:
	rings.append({"pos": pos, "col": col, "r1": r1, "life": life, "t": 0.0})

func line(a: Vector2, b: Vector2, col: Color, width: float, life: float = 0.3) -> void:
	lines.append({"a": a, "b": b, "col": col, "w": width, "life": life, "t": 0.0})

func update(dt: float) -> void:
	for p in parts:
		p.t += dt
		p.vel.y += 900.0 * dt
		p.vel *= 0.985
		p.pos += p.vel * dt
		p.rot += dt * 8.0
	parts = parts.filter(func(p: Dictionary) -> bool: return p.t < p.life)
	for p in pops:
		p.t += dt
		p.pos.y -= 40.0 * dt
	pops = pops.filter(func(p: Dictionary) -> bool: return p.t < p.life)
	for r in rings:
		r.t += dt
	rings = rings.filter(func(r: Dictionary) -> bool: return r.t < r.life)
	for l in lines:
		l.t += dt
	lines = lines.filter(func(l: Dictionary) -> bool: return l.t < l.life)

func draw(c: CanvasItem, off: Vector2, font: Font) -> void:
	for l in lines:
		var k: float = 1.0 - l.t / l.life
		var col: Color = l.col
		col.a *= k
		c.draw_line(off + l.a, off + l.b, col, l.w * (0.5 + k))
	for r in rings:
		var k2: float = r.t / r.life
		var col2: Color = r.col
		col2.a *= 1.0 - k2
		c.draw_arc(off + r.pos, lerpf(4.0, r.r1, sqrt(k2)), 0.0, TAU, 32, col2, 3.0 * (1.0 - k2) + 1.0)
	for p in parts:
		var k3: float = 1.0 - p.t / p.life
		var col3: Color = p.col
		col3.a *= minf(1.0, k3 * 2.0)
		var s: float = p.size * (0.4 + 0.6 * k3)
		c.draw_set_transform(off + p.pos, p.rot, Vector2.ONE)
		c.draw_rect(Rect2(-s * 0.5, -s * 0.5, s, s), col3)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for p in pops:
		var k4: float = p.t / p.life
		var col4: Color = p.col
		col4.a *= 1.0 - k4 * k4
		var sc: float = 1.0 + 0.6 * maxf(0.0, 1.0 - k4 * 6.0)
		var sz := int(p.size * sc)
		var w := font.get_string_size(p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var at: Vector2 = off + p.pos - Vector2(w * 0.5, 0)
		c.draw_string_outline(font, at, p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 6, Color(0, 0, 0, col4.a))
		c.draw_string(font, at, p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col4)
