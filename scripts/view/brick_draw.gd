class_name BrickDraw
extends RefCounted
## 체스 벽돌깨기 시범판 그리기 (brick_view.gd 가 부름): 나무 체스판 · 도트 기물 (brick_sprites.gd) · 체력 · 값 · 적 다음 수 미리 보기 · 공 · 조준 (퍼짐) · 양옆 칸 · 끝 화면.

const LIGHT := Color("a88b62")
const DARK := Color("5e4632")
const INK := Color("efe2bf")
const DIM := Color("a39cb8")

static func all(v: BrickView) -> void:
	var g := v.g
	v.draw_rect(Rect2(Vector2.ZERO, v.get_viewport_rect().size), Color("100e14"))
	var off := BrickView.OFF + Vector2(randf_range(-v.shake, v.shake), randf_range(-v.shake, v.shake))
	_board(v, g, off)
	for p in g.pickups:
		_pickup(v, g, off, p)
	for b in g.bricks:
		_brick(v, g, off, b)
	if g.state != "over":
		_preview(v, g, off)
	if g.state == "aim":
		_aim(v, g, off)
	_balls(v, g, off)
	v.fx.draw(v, off, v.font)
	if v.white > 0.0:
		v.draw_rect(Rect2(off, Vector2(g.W, g.H)), Color(1, 0.97, 0.88, 0.45 * minf(v.white, 1.0)))
	v.fx.draw_banner(v, off, g.W, g.H, v.font)
	if v.red > 0.0:
		v.draw_rect(Rect2(off, Vector2(g.W, g.H)), Color(1, 0.1, 0.1, 0.22 * v.red))
	_left(v, g)
	_right(v, g)
	if g.state == "over":
		_end(v, g, off)

static func _board(v: BrickView, g: BrickGame, off: Vector2) -> void:
	# 나무 테 + 칸 이름 (a~g · 11~1)
	v.draw_rect(Rect2(off - Vector2(22, 22), Vector2(g.W + 44, g.H + 44)), Color("2c1f15"))
	v.draw_rect(Rect2(off - Vector2(16, 16), Vector2(g.W + 32, g.H + 32)), Color("4a3422"))
	v.draw_rect(Rect2(off - Vector2(3, 3), Vector2(g.W + 6, g.H + 6)), Color("1a120b"))
	for r in g.rows:
		for c in g.cols:
			var col := LIGHT if (r + c) % 2 == 0 else DARK
			v.draw_rect(Rect2(off + Vector2(c, r) * g.cell, Vector2(g.cell, g.cell)), col)
	for c in g.cols:
		v.draw_string(v.font, off + Vector2((c + 0.5) * g.cell - 4, g.H + 13), "abcdefghijkl"[c], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("c9a978"))
	for r in g.rows:
		v.draw_string(v.font, off + Vector2(-14, (r + 0.5) * g.cell + 4), str(g.rows - r), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("c9a978"))
	# 맨 아래 줄 = 쏘는 곳 (어둡게)
	v.draw_rect(Rect2(off + Vector2(0, (g.rows - 1) * g.cell), Vector2(g.W, g.cell)), Color(0, 0, 0, 0.35))
	v.draw_line(off + Vector2(0, g.floor_y + g.radius), off + Vector2(g.W, g.floor_y + g.radius), Color(1, 1, 1, 0.15), 1.0)
	# 은은한 그늘 (칸마다 아래쪽)
	v.draw_rect(Rect2(off, Vector2(g.W, 6)), Color(0, 0, 0, 0.25))

static func _brick(v: BrickView, g: BrickGame, off: Vector2, b: Dictionary) -> void:
	var r := g.rect_of(b)
	r.position += off
	var foe: bool = b.side == "foe"
	if foe:
		v.draw_rect(r.grow(-2.0), Color(0.75, 0.05, 0.05, 0.28))
		v.draw_rect(r.grow(-2.0), Color(1, 0.25, 0.25, 0.7), false, 2.0)
	var k: float = r.size.x / 60.0  # 칸 60 = 1 (2×2 = 2배)
	if b.w > 1:
		# 거대 기물 = 금테
		v.draw_rect(r.grow(-3.0), Color("ffd34d") if not foe else Color("ff6a3d"), false, 3.0)
	# 그림자
	v.draw_circle(r.get_center() + Vector2(0, 19) * k, 15.0 * k, Color(0, 0, 0, 0.25))
	var pal := "white" if v.flash.has(b.id) else ("foe" if foe else "me")
	var t := BrickSprites.tex(b.kind, pal)
	var s := 3.0 * k
	var size := Vector2(t.get_size()) * s
	var at := r.get_center() - size * 0.5 + Vector2(0, -3)
	v.draw_texture_rect(t, Rect2(at, size), false)
	# 금 (잃은 체력 비율만큼)
	var lost: float = 1.0 - float(b.hp) / b.max
	if lost > 0.0:
		var n := int(ceil(lost * 3.0))
		for i in n:
			var x0 := r.position.x + (16 + i * 12) * k
			v.draw_polyline([Vector2(x0, r.position.y + 10 * k), Vector2(x0 + 5 * k, r.position.y + 24 * k), Vector2(x0 - 2 * k, r.position.y + 32 * k),
				Vector2(x0 + 4 * k, r.position.y + 44 * k)], Color(0, 0, 0, 0.6), 2.0 * k)
	# 체력 (오른쪽 아래) · 값 (왼쪽 위, 내 기물만)
	var hs := str(b.hp)
	var w := v.font.get_string_size(hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var pill := Rect2(r.end.x - w - 9, r.end.y - 17, w + 6, 14)
	v.draw_rect(pill, Color(0, 0, 0, 0.7))
	v.draw_string(v.font, pill.position + Vector2(3, 12), hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ff8a8a") if foe else Color.WHITE)
	var val := int((g.num("money", "value", {}) as Dictionary).get(b.kind, 0)) * (int(g.num("big", "value_mult", 4)) if b.w > 1 else 1)
	v.draw_circle(r.position + Vector2(10, 10), 7.0 if val < 10 else 9.0, Color("8a6a1a"))
	v.draw_circle(r.position + Vector2(10, 10), 5.5 if val < 10 else 7.5, BrickView.MONEY)
	v.draw_string(v.font, r.position + Vector2(7 if val < 10 else 3, 14), str(val), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("3a2a05"))

static func _pickup(v: BrickView, g: BrickGame, off: Vector2, p: Dictionary) -> void:
	var c := off + Vector2((p.c + 0.5) * g.cell, (p.r + 0.5) * g.cell)
	var pul := 1.0 + 0.12 * sin(v._clock * 6.0 + p.c)
	v.draw_circle(c, 15.0 * pul, Color(1, 1, 1, 0.15))
	v.draw_arc(c, 14.0 * pul, 0.0, TAU, 32, Color.WHITE, 3.0)
	v.draw_string(v.font, c + Vector2(-10, 5), "+1", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

static func _balls(v: BrickView, g: BrickGame, off: Vector2) -> void:
	var lp := off + Vector2(g.launch_x, g.floor_y)
	if g.state == "aim" or g.to_fire > 0:
		v.draw_circle(lp, g.radius + 2.0, Color("15121c"))
		v.draw_circle(lp, g.radius, Color("fff7e2"))
		var n := g.ball_count if g.state == "aim" else g.to_fire
		v.draw_string(v.font, lp + Vector2(12, -8), "×%d" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	# 공이 많으면 꼬리 · 빛무리를 빼고 간단히 (렉 줄이기)
	var many := g.balls.size() > 30
	var landed := 0
	for b in g.balls:
		var p: Vector2 = off + b.pos
		if b.done:
			landed += 1
			if not many or landed < 4:
				v.draw_circle(p, g.radius * 0.7, Color(1, 1, 1, 0.35))
			continue
		if not many:
			v.draw_circle(p - b.vel.normalized() * 7.0, g.radius * 0.8, Color(1, 0.95, 0.8, 0.25))
			v.draw_circle(p, g.radius + 3.0, Color(1, 0.95, 0.8, 0.25))
		v.draw_circle(p, g.radius + 1.5, Color("15121c"))
		v.draw_circle(p, g.radius, Color("fff7e2"))

## 조준선 (첫 벽돌 · 벽까지 점선) + 퍼짐 부채꼴 (공이 흩어지는 범위)
static func _aim(v: BrickView, g: BrickGame, off: Vector2) -> void:
	var start := Vector2(g.launch_x, g.floor_y)
	for s in [-g.spread, g.spread]:
		var dd := g.aim_dir(v.aim + s)
		v.draw_line(off + start, off + start + dd * 170.0, Color(1, 1, 1, 0.18), 1.5)
	var d := g.aim_dir(v.aim)
	var p := start
	var hit := p
	for i in 300:
		p += d * 3.0
		if p.x < g.radius or p.x > g.W - g.radius or p.y < g.radius:
			break
		if not g.ball_hit(p).is_empty():
			break
		hit = p
	var len := start.distance_to(hit)
	var t := fmod(v._clock * 60.0, 18.0)
	while t < len:
		v.draw_circle(off + start + d * t, 2.5, Color(1, 1, 1, 0.75))
		t += 18.0
	v.draw_arc(off + hit, g.radius, 0.0, TAU, 20, Color(1, 1, 1, 0.6), 1.5)

static func _text(v: BrickView, at: Vector2, s: String, size: int, col: Color) -> void:
	v.draw_string(v.font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

## 적 기물의 다음 수: 갈 칸에 흐린 그림 + 점선 (잡아먹을 칸은 빨간 X)
static func _preview(v: BrickView, g: BrickGame, off: Vector2) -> void:
	for pl in v.plans:
		var b: Dictionary = pl[0]
		var to: Vector2i = pl[1]
		if not g.alive(b):
			continue
		var cellr := Rect2(off + Vector2(to) * g.cell, Vector2(b.w, b.h) * g.cell).grow(-4.0)
		var bottom: bool = to.y + b.h >= g.rows
		if b.w > 1 and to.y - b.r < b.h:
			# 거대 기물이 제 몸과 겹치게 조금만 움직임 → 새로 들어갈 줄에만 띠 + 아래 화살표 (점선 · 흐린 그림은 안 그림)
			_big_step(v, g, off, b, to, bottom)
			continue
		var a := off + g.rect_of(b).get_center()
		var z := off + (Vector2(to) + Vector2(b.w, b.h) * 0.5) * g.cell
		var d := z - a
		var t := 14.0
		while t < d.length() - 14.0:
			v.draw_circle(a + d.normalized() * t, 2.0, Color(1, 0.3, 0.3, 0.55))
			t += 9.0
		v.draw_rect(cellr, Color(1, 0.2, 0.2, 0.35 if bottom else 0.12))
		v.draw_rect(cellr, Color(1, 0.3, 0.3, 0.6), false, 1.5)
		var tex := BrickSprites.tex(b.kind, "foe")
		var sz := Vector2(tex.get_size()) * 2.0 * float(b.w)
		v.draw_texture_rect(tex, Rect2(cellr.get_center() - sz * 0.5, sz), false, Color(1, 1, 1, 0.35))
		var eats := false
		for dc in b.w:
			for dr in b.h:
				var o := g.brick_at(to.x + dc, to.y + dr)
				eats = eats or (not o.is_empty() and o.side == "me")
		if eats:
			v.draw_line(cellr.position + Vector2(6, 6), cellr.end - Vector2(6, 6), Color("ff3b3b"), 3.0)
			v.draw_line(Vector2(cellr.end.x - 6, cellr.position.y + 6), Vector2(cellr.position.x + 6, cellr.end.y - 6), Color("ff3b3b"), 3.0)

static func _big_step(v: BrickView, g: BrickGame, off: Vector2, b: Dictionary, to: Vector2i, bottom: bool) -> void:
	var y0: int = b.r + b.h
	var band := Rect2(off + Vector2(to.x, y0) * g.cell, Vector2(b.w * g.cell, (to.y + b.h - y0) * g.cell)).grow(-3.0)
	v.draw_rect(band, Color(1, 0.2, 0.2, 0.35 if bottom else 0.16))
	v.draw_rect(band, Color(1, 0.3, 0.3, 0.7), false, 2.0)
	var bob := 3.0 * sin(v._clock * 6.0)
	for dc in b.w:
		var cx: float = band.position.x + (dc + 0.5) * g.cell
		var cy := band.position.y + band.size.y * 0.5 + bob
		v.draw_colored_polygon(PackedVector2Array([Vector2(cx - 12, cy - 7), Vector2(cx + 12, cy - 7), Vector2(cx, cy + 9)]), Color(1, 0.35, 0.35, 0.8))
		var o := g.brick_at(to.x + dc, y0)
		if not o.is_empty() and o.side == "me":
			var cr := Rect2(off + Vector2(to.x + dc, y0) * g.cell, Vector2(g.cell, g.cell)).grow(-8.0)
			v.draw_line(cr.position, cr.end, Color("ff3b3b"), 3.0)
			v.draw_line(Vector2(cr.end.x, cr.position.y), Vector2(cr.position.x, cr.end.y), Color("ff3b3b"), 3.0)

static func _left(v: BrickView, g: BrickGame) -> void:
	_text(v, Vector2(30, 62), "체스 벽돌깨기", 30, INK)
	_text(v, Vector2(30, 88), "버텨라 · 부숴서 상납금을 벌어라", 15, DIM)
	var y := 126.0
	for line in ["누른 채 겨누고 떼면 발사", "←/→ 겨누기 · 스페이스 발사", "F 빨리 · X 거둬들이기 · R 다시"]:
		_text(v, Vector2(30, y), line, 14, DIM)
		y += 21.0
	y += 8.0
	for line in ["한 판 끝: 적이 체스처럼 내려옴", "→ 내 기물 한 칸 → 새 줄", "맨 아래 줄에 닿으면 게임오버"]:
		_text(v, Vector2(30, y), line, 14, INK)
		y += 21.0
	y += 10.0
	_text(v, Vector2(30, y), "부수면 돈 (아군 · 적 같음)", 16, INK)
	y += 8.0
	var val: Dictionary = g.num("money", "value", {})
	for k in ["P", "N", "B", "R", "Q"]:
		v.draw_texture_rect(BrickSprites.tex(k, "me"), Rect2(Vector2(28, y), Vector2(28, 28)), false)
		v.draw_texture_rect(BrickSprites.tex(k, "foe"), Rect2(Vector2(56, y), Vector2(28, 28)), false)
		_text(v, Vector2(90, y + 19), "%d원" % int(val.get(k, 0)), 15, BrickView.MONEY)
		var d: String = {"P": "아군: 대각선 위 터짐 · 적: 1칸", "N": "L 칸 터짐 · 적: L 자", "B": "공 꺾기 · 적: 대각선 4칸",
			"R": "가로세로 터짐 · 적: 4칸", "Q": "둘레 8칸 · 적: 4칸"}[k]
		_text(v, Vector2(132, y + 19), d, 12, DIM)
		y += 30.0
	# 변형 기물 · 거대 기물 (12-03)
	for k2 in ["A", "C", "Z"]:
		v.draw_texture_rect(BrickSprites.tex(k2, "me"), Rect2(Vector2(28 + ["A", "C", "Z"].find(k2) * 28, y), Vector2(28, 28)), false)
	_text(v, Vector2(118, y + 19), "%d·%d·%d원 변형: 비숍·룩·퀸 + 나이트" % [int(val.get("A", 0)), int(val.get("C", 0)), int(val.get("Z", 0))], 12, DIM)
	y += 30.0
	_text(v, Vector2(30, y + 16), "금테 2×2 거대 기물 = 값 ×%d · 한 칸씩" % int(g.num("big", "value_mult", 4)), 13, BrickView.MONEY)
	y += 24.0
	y += 8.0
	_text(v, Vector2(30, y + 6), "빨간 점선 = 적의 다음 수", 13, Color("ff7a7a"))
	_text(v, Vector2(30, y + 26), "적에게 잡힌 내 기물은 돈 없음", 13, Color("ff7a7a"))

static func _right(v: BrickView, g: BrickGame) -> void:
	var x := 880.0
	_text(v, Vector2(x, 62), "%d판" % g.level, 30, INK)
	_text(v, Vector2(x + 110, 60), "최고 콤보 %d" % g.best_combo, 15, DIM)
	_text(v, Vector2(x, 108), "모은 돈", 15, DIM)
	_text(v, Vector2(x, 154), "%d" % int(v.shown_money), 46, BrickView.MONEY)
	var tin := g.tribute_in()
	var due := "이번 판 끝에" if tin == 0 else "%d판 뒤" % tin
	_text(v, Vector2(x + 150, 128), "다음 상납금 %d" % g.tribute, 17, INK)
	_text(v, Vector2(x + 150, 152), due, 15, Color("ff8a5a") if tin <= 1 else DIM)
	var bar := Rect2(x, 168, 340, 14)
	v.draw_rect(bar, Color(1, 1, 1, 0.1))
	var k := clampf(v.shown_money / maxf(1.0, g.tribute), 0.0, 1.0)
	v.draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), BrickView.MONEY if k < 1.0 else Color("7dff8a"))
	var every := int(g.num("tribute", "every", 5))
	for i in every:
		var on := i < every - tin
		v.draw_rect(Rect2(x + i * 22, 192, 16, 8), INK if on else Color(1, 1, 1, 0.12))
	_text(v, Vector2(x + every * 22 + 6, 201), "%d판마다 상납 · 못 내면 끝" % every, 13, DIM)
	var y := 250.0
	var m := g.mult()
	_text(v, Vector2(x, y), "콤보 배수", 15, DIM)
	_text(v, Vector2(x, y + 44), "×%.1f" % m, 36 + int((m - 1.0) * 6.0), Color("fff1b0").lerp(Color("ff6a3d"), clampf((m - 1.0) / 3.0, 0.0, 1.0)))
	_text(v, Vector2(x + 170, y + 18), "이번 판 깬 기물 %d" % g.breaks, 14, DIM)
	_text(v, Vector2(x + 170, y + 40), "맞힌 수 %d" % g.combo, 14, DIM)
	y += 90.0
	_text(v, Vector2(x, y), "공 %d개" % g.ball_count, 20, INK)
	_text(v, Vector2(x + 120, y), "퍼짐 ±%.0f°" % g.spread, 20, INK)
	_text(v, Vector2(x, y + 24), "(퍼짐은 나중에 상점 강화로 줄일 수 있게)", 13, DIM)
	y += 60.0
	_text(v, Vector2(x, y), "낸 상납금 %d · 깬 기물 %d" % [g.paid, g.broken], 15, DIM)
	var tags: Array[String] = []
	if v.auto:
		tags.append("자동 구경 (T)")
	if v.fast:
		tags.append("빨리 (F)")
	_text(v, Vector2(x, 688), "  ·  ".join(tags), 15, Color("8fd3ff"))

static func _end(v: BrickView, g: BrickGame, off: Vector2) -> void:
	v.draw_rect(Rect2(off, Vector2(g.W, g.H)), Color(0, 0, 0, 0.6))
	var t := "바닥이 뚫렸다" if g.why == "bottom" else "상납 실패"
	var sub := "기물이 맨 아래 줄에 닿음" if g.why == "bottom" else "모은 돈 %d < 상납금 %d" % [g.bank, g.tribute]
	var lines := [[t, 44, Color("ff5a5a"), 290.0], [sub, 17, Color.WHITE, 330.0],
		["%d판 버팀 · 낸 상납금 %d · 최고 콤보 %d" % [g.level, g.paid, g.best_combo], 15, INK, 360.0],
		["클릭 = 처음부터", 17, DIM, 396.0]]
	for l in lines:
		var w := v.font.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1]).x
		var at := off + Vector2(g.W * 0.5 - w * 0.5, l[3])
		v.draw_string_outline(v.font, at, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1], 8, Color.BLACK)
		v.draw_string(v.font, at, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1], l[2])
