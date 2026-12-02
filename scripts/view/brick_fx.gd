class_name BrickFx
extends RefCounted
## 체스 벽돌깨기 손맛 그림: 조각 (파티클) · 떠오르는 글 · 퍼지는 고리 · 룩 금 줄 · 비숍 대각선 줄.
## 좌표 = 판 좌표 (BrickGame). 그릴 때 off 를 더함.
## 12-03: 기물 조각 (도트 그림이 9조각으로 쪼개져 돌며 날아감) · 굵은 충격파 · 번쩍 원 · 가운데 큰 글 (연쇄).
## 렉 줄이기: 종류마다 한도 (넘으면 새 것은 안 만듦 · 글은 오래된 것부터 지움).

const MAX_PARTS := 500
const MAX_CHUNKS := 160
const MAX_POPS := 36
const MAX_RINGS := 48
const MAX_LINES := 80

var parts: Array[Dictionary] = []
var pops: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var lines: Array[Dictionary] = []
var chunks: Array[Dictionary] = []
var banners: Array[Dictionary] = []
var cells: Array[Dictionary] = []  # 칸 번쩍 (터짐 피해 받은 칸)
var rng := RandomNumberGenerator.new()

func burst(pos: Vector2, col: Color, n: int, spd: float, size: float = 4.0) -> void:
	n = mini(n, MAX_PARTS - parts.size())
	for i in n:
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.3, 1.0) * spd
		parts.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * s + Vector2(0, -spd * 0.25),
			"col": col, "life": rng.randf_range(0.35, 0.8), "t": 0.0, "size": rng.randf_range(size * 0.5, size),
			"rot": rng.randf() * TAU})

func pop(pos: Vector2, text: String, col: Color, size: int = 18, life: float = 0.8) -> void:
	if pops.size() >= MAX_POPS:
		pops.pop_front()
	pops.append({"pos": pos, "text": text, "col": col, "size": size, "life": life, "t": 0.0})

## width = 처음 굵기 (충격파는 굵게) · fill = 가운데를 번쩍 채움
func ring(pos: Vector2, col: Color, r1: float, life: float = 0.35, width: float = 3.0, fill: bool = false) -> void:
	if rings.size() >= MAX_RINGS:
		return
	rings.append({"pos": pos, "col": col, "r1": r1, "life": life, "t": 0.0, "w": width, "fill": fill})

## 기물 그림을 3×3 조각으로 쪼개 날림 (scale = 그림 배율, 2×2 기물은 크게)
func shatter(tex: Texture2D, center: Vector2, scale: float, power: float, from: Vector2) -> void:
	var sz := tex.get_size()
	var piece := sz / 3.0
	for y in 3:
		for x in 3:
			if chunks.size() >= MAX_CHUNKS:
				return
			var local := (Vector2(x, y) + Vector2(0.5, 0.5)) * piece - sz * 0.5
			var pos := center + local * scale
			var away := (pos - from).normalized() if pos.distance_to(from) > 1.0 else Vector2.UP
			var vel := (away * rng.randf_range(0.6, 1.0) + Vector2(rng.randf_range(-0.4, 0.4), -0.5)) * power
			chunks.append({"tex": tex, "src": Rect2(Vector2(x, y) * piece, piece), "pos": pos, "vel": vel,
				"rot": 0.0, "spin": rng.randf_range(-14.0, 14.0), "s": scale, "t": 0.0, "life": rng.randf_range(0.5, 0.9)})

## 칸 하나를 번쩍 (터짐 피해): 처음에 꽉 찬 색 → 테두리만 남고 사라짐
func cell(rect: Rect2, col: Color, life: float = 0.35) -> void:
	if cells.size() >= 80:
		return
	cells.append({"rect": rect, "col": col, "life": life, "t": 0.0})

## 가운데 큰 글 (연쇄 · 거대 기물)
func banner(text: String, col: Color, size: int, life: float = 0.9) -> void:
	banners.clear()
	banners.append({"text": text, "col": col, "size": size, "life": life, "t": 0.0})

func line(a: Vector2, b: Vector2, col: Color, width: float, life: float = 0.3) -> void:
	if lines.size() >= MAX_LINES:
		return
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
	for ch in chunks:
		ch.t += dt
		ch.vel.y += 1400.0 * dt
		ch.pos += ch.vel * dt
		ch.rot += ch.spin * dt
	chunks = chunks.filter(func(ch: Dictionary) -> bool: return ch.t < ch.life)
	for ce in cells:
		ce.t += dt
	cells = cells.filter(func(ce: Dictionary) -> bool: return ce.t < ce.life)
	for bn in banners:
		bn.t += dt
	banners = banners.filter(func(bn: Dictionary) -> bool: return bn.t < bn.life)

func draw(c: CanvasItem, off: Vector2, font: Font) -> void:
	for ce in cells:
		var kc: float = 1.0 - ce.t / ce.life
		var r: Rect2 = ce.rect
		r.position += off
		var colc: Color = ce.col
		c.draw_rect(r.grow(2.0 * kc), Color(colc, colc.a * kc * kc * 0.7))
		c.draw_rect(r.grow(-1.0), Color(colc, colc.a * kc), false, 4.0 * kc + 1.0)
	for l in lines:
		var k: float = 1.0 - l.t / l.life
		var col: Color = l.col
		col.a *= k
		c.draw_line(off + l.a, off + l.b, col, l.w * (0.5 + k))
	for r in rings:
		var k2: float = r.t / r.life
		var col2: Color = r.col
		col2.a *= 1.0 - k2
		var rad := lerpf(4.0, r.r1, sqrt(k2))
		if r.fill and k2 < 0.5:
			c.draw_circle(off + r.pos, rad, Color(col2, col2.a * (0.5 - k2)))
		c.draw_arc(off + r.pos, rad, 0.0, TAU, 40, col2, r.w * (1.0 - k2) + 1.0)
	for p in parts:
		var k3: float = 1.0 - p.t / p.life
		var col3: Color = p.col
		col3.a *= minf(1.0, k3 * 2.0)
		var s: float = p.size * (0.4 + 0.6 * k3)
		c.draw_set_transform(off + p.pos, p.rot, Vector2.ONE)
		c.draw_rect(Rect2(-s * 0.5, -s * 0.5, s, s), col3)
	for ch in chunks:
		var k5: float = 1.0 - ch.t / ch.life
		var size: Vector2 = ch.src.size * ch.s
		c.draw_set_transform(off + ch.pos, ch.rot, Vector2.ONE)
		c.draw_texture_rect_region(ch.tex, Rect2(-size * 0.5, size), ch.src, Color(1, 1, 1, minf(1.0, k5 * 2.5)))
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

## 가운데 큰 글은 판 가운데에 (판 너비 w · 높이 h)
func draw_banner(c: CanvasItem, off: Vector2, w: float, h: float, font: Font) -> void:
	for bn in banners:
		var k: float = bn.t / bn.life
		var sc: float = 1.0 + 1.2 * maxf(0.0, 1.0 - k * 7.0)
		var sz := int(bn.size * sc)
		var col: Color = bn.col
		col.a *= 1.0 - maxf(0.0, (k - 0.6) / 0.4)
		var tw := font.get_string_size(bn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var at := off + Vector2(w * 0.5 - tw * 0.5, h * 0.42 - 30.0 * k)
		c.draw_string_outline(font, at, bn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 12, Color(0, 0, 0, col.a))
		c.draw_string(font, at, bn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
