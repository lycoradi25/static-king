class_name BrickDraw
extends RefCounted
## 체스 벽돌깨기 시범판 그리기 (brick_view.gd 가 부름): 나무 체스판 · 도트 기물 (brick_sprites.gd) · 체력 · 값 · 공 · 조준 (퍼짐) · 양옆 칸 · 끝 화면.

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
	if g.state == "aim":
		_aim(v, g, off)
	_balls(v, g, off)
	v.fx.draw(v, off, v.font)
	if v.red > 0.0:
		v.draw_rect(Rect2(off, Vector2(g.W, g.H)), Color(1, 0.1, 0.1, 0.22 * v.red))
	_left(v, g)
	_right(v, g)
	if g.state == "clear" or g.state == "fail":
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
		v.draw_string(v.font, off + Vector2((c + 0.5) * g.cell - 4, g.H + 13), "abcdefg"[c], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("c9a978"))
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
	# 그림자
	v.draw_circle(r.get_center() + Vector2(0, 19), 15.0, Color(0, 0, 0, 0.25))
	var pal := "white" if v.flash.has(b.id) else ("foe" if foe else "me")
	var t := BrickSprites.tex(b.kind, pal)
	var s := 3.0
	var size := Vector2(t.get_size()) * s
	var at := r.get_center() - size * 0.5 + Vector2(0, -3)
	v.draw_texture_rect(t, Rect2(at, size), false)
	# 금 (잃은 체력 비율만큼)
	var lost: float = 1.0 - float(b.hp) / b.max
	if lost > 0.0:
		var n := int(ceil(lost * 3.0))
		for i in n:
			var x0 := r.position.x + 16 + i * 12
			v.draw_polyline([Vector2(x0, r.position.y + 10), Vector2(x0 + 5, r.position.y + 24), Vector2(x0 - 2, r.position.y + 32),
				Vector2(x0 + 4, r.position.y + 44)], Color(0, 0, 0, 0.6), 2.0)
	# 체력 (오른쪽 아래) · 값 (왼쪽 위, 내 기물만)
	var hs := str(b.hp)
	var w := v.font.get_string_size(hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var pill := Rect2(r.end.x - w - 9, r.end.y - 17, w + 6, 14)
	v.draw_rect(pill, Color(0, 0, 0, 0.7))
	v.draw_string(v.font, pill.position + Vector2(3, 12), hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ff8a8a") if foe else Color.WHITE)
	if not foe:
		var val := int((g.num("mine", "value", {}) as Dictionary).get(b.kind, 0))
		if b.kind == "K":
			v.draw_string(v.font, r.position + Vector2(4, 13), "÷2", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("ff6a6a"))
		else:
			v.draw_circle(r.position + Vector2(10, 10), 7.0, Color("8a6a1a"))
			v.draw_circle(r.position + Vector2(10, 10), 5.5, BrickView.MONEY)
			v.draw_string(v.font, r.position + Vector2(7 if val < 10 else 4, 14), str(val), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("3a2a05"))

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
	for b in g.balls:
		var p: Vector2 = off + b.pos
		if b.done:
			v.draw_circle(p, g.radius * 0.7, Color(1, 1, 1, 0.35))
			continue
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
		var blocked := false
		for b in g.bricks:
			if g._overlap(g.rect_of(b), p):
				blocked = true
				break
		if blocked:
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

static func _left(v: BrickView, g: BrickGame) -> void:
	_text(v, Vector2(30, 62), "체스 벽돌깨기", 30, INK)
	_text(v, Vector2(30, 88), "내 군대를 부숴서 상납금을 벌어라", 15, DIM)
	var y := 128.0
	for line in ["누른 채 겨누고 떼면 발사", "←/→ 겨누기 · 스페이스 발사", "F 빨리 · X 거둬들이기 · R 다시"]:
		_text(v, Vector2(30, y), line, 14, DIM)
		y += 22.0
	y += 12.0
	_text(v, Vector2(30, y), "내 기물 = 값만큼 돈", 16, INK)
	y += 10.0
	var val: Dictionary = g.num("mine", "value", {})
	for k in ["P", "N", "B", "R", "Q", "K"]:
		var t := BrickSprites.tex(k, "me")
		v.draw_texture_rect(t, Rect2(Vector2(28, y), Vector2(30, 30)), false)
		var d: String = {"P": "턴마다 전진 · 끝줄 = 퀸", "N": "깨지면 L 칸 터짐", "B": "공 대각선 꺾기 · 연쇄",
			"R": "깨지면 가로세로 연쇄", "Q": "깨지면 둘레 8칸", "K": "깨면 이번 판 돈 반!"}[k]
		var price := ("%d원" % int(val.get(k, 0))) if k != "K" else "÷2"
		_text(v, Vector2(64, y + 20), price, 15, BrickView.MONEY if k != "K" else Color("ff6a6a"))
		_text(v, Vector2(108, y + 20), d, 13, DIM)
		y += 32.0
	y += 22.0
	_text(v, Vector2(30, y), "상대 기물 = 피해라", 16, Color("ff7a7a"))
	y += 10.0
	v.draw_texture_rect(BrickSprites.tex("R", "foe"), Rect2(Vector2(28, y), Vector2(30, 30)), false)
	_text(v, Vector2(64, y + 14), "깨면 공격하는 칸의 내 기물을 침", 13, DIM)
	_text(v, Vector2(64, y + 30), "그렇게 깨진 내 기물은 돈 없음", 13, DIM)

static func _right(v: BrickView, g: BrickGame) -> void:
	var x := 880.0
	_text(v, Vector2(x, 62), "%d판" % g.round_no, 30, INK)
	_text(v, Vector2(x + 90, 60), "남은 턴", 15, DIM)
	for i in int(g.num("round", "turns", 5)):
		var on := i < g.turns_left
		v.draw_rect(Rect2(x + 160 + i * 20, 46, 14, 14), INK if on else Color(1, 1, 1, 0.12))
	# 할당량
	_text(v, Vector2(x, 108), "이번 판 번 돈", 15, DIM)
	_text(v, Vector2(x, 154), "%d" % int(v.shown_money), 46, BrickView.MONEY)
	_text(v, Vector2(x + 140, 154), "/ %d" % g.quota, 24, INK)
	var bar := Rect2(x, 168, 340, 14)
	v.draw_rect(bar, Color(1, 1, 1, 0.1))
	var k := clampf(v.shown_money / maxf(1.0, g.quota), 0.0, 1.0)
	v.draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), BrickView.MONEY if k < 1.0 else Color("7dff8a"))
	if g.king_lost:
		_text(v, Vector2(x, 202), "킹을 깨서 반으로 깎임", 14, Color("ff6a6a"))
	# 배수 · 공 · 퍼짐
	var y := 250.0
	var m := g.mult()
	_text(v, Vector2(x, y), "콤보 배수", 15, DIM)
	_text(v, Vector2(x, y + 44), "×%.1f" % m, 36 + int((m - 1.0) * 6.0), Color("fff1b0").lerp(Color("ff6a3d"), clampf((m - 1.0) / 3.0, 0.0, 1.0)))
	_text(v, Vector2(x + 170, y + 18), "이번 턴 깬 기물 %d" % g.breaks, 14, DIM)
	_text(v, Vector2(x + 170, y + 40), "맞힌 수 %d" % g.combo, 14, DIM)
	y += 90.0
	_text(v, Vector2(x, y), "공 %d개" % g.ball_count, 20, INK)
	_text(v, Vector2(x + 120, y), "퍼짐 ±%.0f°" % g.spread, 20, INK)
	_text(v, Vector2(x, y + 24), "(퍼짐은 나중에 상점 강화로 줄일 수 있게)", 13, DIM)
	y += 64.0
	_text(v, Vector2(x, y), "모은 돈 %d" % g.bank, 18, BrickView.MONEY)
	_text(v, Vector2(x, y + 24), "남은 내 기물 %d" % g.mine_left(), 15, DIM)
	var tags: Array[String] = []
	if v.auto:
		tags.append("자동 구경 (T)")
	if v.fast:
		tags.append("빨리 (F)")
	_text(v, Vector2(x, 688), "  ·  ".join(tags), 15, Color("8fd3ff"))

static func _end(v: BrickView, g: BrickGame, off: Vector2) -> void:
	v.draw_rect(Rect2(off, Vector2(g.W, g.H)), Color(0, 0, 0, 0.6))
	var ok := g.state == "clear"
	var next_q := ceili(float(g.num("round", "quota", 30)) * pow(float(g.num("round", "quota_grow", 1.5)), g.round_no))
	var lines := [["할당량 채움!" if ok else "상납 실패", 44, Color("7dff8a") if ok else Color("ff5a5a"), 290.0],
		["번 돈 %d / 할당량 %d" % [g.earned, g.quota], 18, Color.WHITE, 335.0],
		[("클릭 = 다음 판 (할당량 %d)" % next_q) if ok else "클릭 = 처음부터", 17, INK, 375.0],
		["상점은 다음 단계 · 부서진 기물은 그대로 돌아옴" if ok else "", 13, DIM, 400.0]]
	for l in lines:
		var w := v.font.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1]).x
		var at := off + Vector2(g.W * 0.5 - w * 0.5, l[3])
		v.draw_string_outline(v.font, at, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1], 8, Color.BLACK)
		v.draw_string(v.font, at, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1], l[2])
