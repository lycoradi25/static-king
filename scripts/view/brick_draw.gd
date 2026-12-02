class_name BrickDraw
extends RefCounted
## 체스 벽돌깨기 시범판 그리기 (brick_view.gd 가 부름): 판 · 벽돌 (숫자) · 줍기 · 공 · 조준선 · 양옆 칸 · 끝 화면.

static func all(v: BrickView) -> void:
	var g := v.g
	v.draw_rect(Rect2(Vector2.ZERO, v.get_viewport_rect().size), Color("121018"))
	var off := BrickView.OFF + Vector2(randf_range(-v.shake, v.shake), randf_range(-v.shake, v.shake))
	_field(v, g, off)
	for p in g.pickups:
		_pickup(v, g, off, p)
	for b in g.bricks:
		_brick(v, g, off, b)
	if g.state == "aim":
		_aim(v, g, off)
	_balls(v, g, off)
	v.fx.draw(v, off, v.font)
	_side(v, g)
	if g.state == "win" or g.state == "mate":
		_end(v, g, off)

static func _field(v: BrickView, g: BrickGame, off: Vector2) -> void:
	v.draw_rect(Rect2(off - Vector2(6, 6), Vector2(g.W + 12, g.H + 12)), Color("3a3548"))
	v.draw_rect(Rect2(off, Vector2(g.W, g.H)), Color("1b1924"))
	for r in g.rows:
		for c in g.cols:
			if (r + c) % 2 == 0:
				v.draw_rect(Rect2(off + Vector2(c, r) * g.cell, Vector2(g.cell, g.cell)), Color(1, 1, 1, 0.025))
	# 맨 아래 줄 = 내 진영. 한 줄 앞까지 오면 빨갛게
	var danger := false
	for b in g.bricks:
		if b.r + b.h >= g.rows - 1:
			danger = true
	var a := 0.12 + (0.18 * (0.5 + 0.5 * sin(v._clock * 8.0)) if danger else 0.0)
	v.draw_rect(Rect2(off + Vector2(0, (g.rows - 1) * g.cell), Vector2(g.W, g.cell)), Color(1, 0.2, 0.2, a))
	v.draw_line(off + Vector2(0, g.floor_y + g.radius), off + Vector2(g.W, g.floor_y + g.radius), Color(1, 0.4, 0.4, 0.6), 2.0)

static func _brick(v: BrickView, g: BrickGame, off: Vector2, b: Dictionary) -> void:
	var r := g.rect_of(b).grow(-3.0)
	r.position += off
	var col: Color = BrickView.BRICK_COL[b.kind]
	if v.flash.has(b.id):
		col = col.lerp(Color.WHITE, 0.7)
	v.draw_rect(r, col.darkened(0.45))
	v.draw_rect(r.grow(-2.0), col)
	v.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, 3)), col.lightened(0.25))
	var king: bool = b.kind == "K"
	var fs := 64 if king else 26
	var gl: String = BrickView.BLACK[b.kind]
	var gw := v.glyph.get_string_size(gl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := r.get_center() + Vector2(-gw * 0.5, fs * 0.2 - (14.0 if king else 6.0))
	v.draw_string_outline(v.glyph, at, gl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(1, 1, 1, 0.45))
	v.draw_string(v.glyph, at, gl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("15121c"))
	# 체력 숫자 (스와이프 벽돌깨기처럼)
	var hs := str(b.hp)
	var ns := 26 if king else 17
	var nw := v.font.get_string_size(hs, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x
	var np := Vector2(r.get_center().x - nw * 0.5, r.end.y - 5.0)
	v.draw_string_outline(v.font, np, hs, HORIZONTAL_ALIGNMENT_LEFT, -1, ns, 5, Color("15121c"))
	v.draw_string(v.font, np, hs, HORIZONTAL_ALIGNMENT_LEFT, -1, ns, Color.WHITE)
	# 남은 체력 띠
	var k := clampf(float(b.hp) / b.max, 0.0, 1.0)
	v.draw_rect(Rect2(r.position.x + 3, r.end.y - 3, (r.size.x - 6) * k, 2), Color("fff1b0"))

static func _pickup(v: BrickView, g: BrickGame, off: Vector2, p: Dictionary) -> void:
	var c := off + Vector2((p.c + 0.5) * g.cell, (p.r + 0.5) * g.cell)
	var col: Color = BrickView.BALL_COL[p.kind]
	var pul := 1.0 + 0.12 * sin(v._clock * 6.0 + p.c)
	v.draw_arc(c, 14.0 * pul, 0.0, TAU, 32, col, 3.0)
	v.draw_circle(c, 9.0, Color(col, 0.25))
	v.draw_string(v.glyph, c + Vector2(-8, 7), BrickView.WHITE[p.kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)

static func _balls(v: BrickView, g: BrickGame, off: Vector2) -> void:
	# 쏘는 자리 + 남은 공 수
	var lp := off + Vector2(g.launch_x, g.floor_y)
	if g.state == "aim" or not g.queue.is_empty():
		var k0: String = g.army[0] if g.state == "aim" else g.queue[0]
		v.draw_circle(lp, g.radius + 2.0, Color("15121c"))
		v.draw_circle(lp, g.radius, BrickView.BALL_COL[k0])
		var n := g.army.size() if g.state == "aim" else g.queue.size()
		v.draw_string(v.font, lp + Vector2(12, -8), "×%d" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("efe2bf"))
	for b in g.balls:
		var col: Color = BrickView.BALL_COL[b.kind]
		var p: Vector2 = off + b.pos
		if b.done:
			v.draw_circle(p, g.radius * 0.7, Color(col, 0.5))
			continue
		if g.piercing(b):
			v.draw_circle(p, g.radius + 4.0, Color(col, 0.3))
		v.draw_circle(p - b.vel.normalized() * 6.0, g.radius * 0.7, Color(col, 0.25))
		v.draw_circle(p, g.radius + 1.5, Color("15121c"))
		v.draw_circle(p, g.radius, col)

## 조준선: 첫 벽돌 · 벽까지 점선 + 그 자리에 공 그림자
static func _aim(v: BrickView, g: BrickGame, off: Vector2) -> void:
	var d := g.aim_dir(v.aim)
	var p := Vector2(g.launch_x, g.floor_y)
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
	var start := Vector2(g.launch_x, g.floor_y)
	var len := start.distance_to(hit)
	var t := fmod(v._clock * 60.0, 18.0)
	while t < len:
		v.draw_circle(off + start + d * t, 2.5, Color(1, 1, 1, 0.55))
		t += 18.0
	v.draw_arc(off + hit, g.radius, 0.0, TAU, 20, Color(1, 1, 1, 0.5), 1.5)

static func _text(v: BrickView, at: Vector2, s: String, size: int, col: Color) -> void:
	v.draw_string(v.font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

static func _side(v: BrickView, g: BrickGame) -> void:
	var dim := Color("a39cb8")
	var hi := Color("efe2bf")
	_text(v, Vector2(28, 60), "체스 벽돌깨기", 30, hi)
	_text(v, Vector2(28, 88), "시범판 · 상대 킹을 잡아라", 16, dim)
	var y := 136.0
	for line in ["마우스를 누른 채 겨누고 떼면 발사", "←/→ 겨누기 · 스페이스 발사", "F 빨리 · X 거둬들이기",
			"R 다시 · T 자동 구경", "", "한 턴 = 내 군대를 한 줄로 쏨", "다 돌아오면 상대가 한 줄 전진",
			"맨 아래까지 오면 메이트", "동그라미 = 주우면 공 +1"]:
		_text(v, Vector2(28, y), line, 15, dim)
		y += 24.0
	y += 12.0
	_text(v, Vector2(28, y), "상대 벽돌 (숫자 = 체력)", 17, hi)
	y += 26.0
	for k in ["P", "R", "B", "N", "Q", "K"]:
		v.draw_string(v.glyph, Vector2(28, y + 2), BrickView.BLACK[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, BrickView.BRICK_COL[k].lightened(0.3))
		var d: String = {"P": "깨지면 대각선 아래 파편", "R": "깨지면 가로세로 금", "B": "공 꺾기 · 대각선 연쇄",
			"N": "맞으면 L 로 도망 (턴 1번)", "Q": "둘레 폭발 · 두 줄씩 전진", "K": "보스 · 턴마다 옆으로"}[k]
		_text(v, Vector2(56, y), d, 14, dim)
		y += 23.0
	var x := 880.0
	_text(v, Vector2(x, 60), "턴 %d" % g.turn, 30, hi)
	var kt := int(g.num("king", "turn", 10))
	var kb := g.king()
	if not kb.is_empty():
		_text(v, Vector2(x + 120, 58), "상대 킹 %d / %d" % [kb.hp, kb.max], 18, Color("ffd34d"))
	elif g.turn < kt:
		_text(v, Vector2(x + 120, 58), "킹까지 %d턴" % (kt - g.turn), 18, Color("ffd34d"))
	_text(v, Vector2(x, 104), "내 군대 (공 %d개)" % g.army.size(), 20, hi)
	y = 134.0
	for k2 in ["P", "N", "B", "R", "Q"]:
		var cnt := g.count(k2)
		var col: Color = BrickView.BALL_COL[k2] if cnt > 0 else Color(1, 1, 1, 0.18)
		v.draw_circle(Vector2(x + 10, y - 6), 9, col)
		v.draw_string(v.glyph, Vector2(x + 3, y), BrickView.WHITE[k2], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("15121c"))
		_text(v, Vector2(x + 28, y), "%s × %d" % [BrickView.NAME[k2], cnt], 16, col)
		_text(v, Vector2(x + 120, y), BrickView.HELP[k2], 13, dim if cnt > 0 else col)
		y += 28.0
	y += 24.0
	var cc := Color("fff1b0").lerp(Color("ff6a3d"), minf(1.0, g.combo / 30.0))
	_text(v, Vector2(x, y), "콤보", 15, dim)
	_text(v, Vector2(x, y + 52), "%d" % g.combo, 48 + mini(g.combo / 4, 12), cc)
	_text(v, Vector2(x + 150, y + 24), "최고 %d" % g.best_combo, 16, dim)
	_text(v, Vector2(x + 150, y + 48), "깬 벽돌 %d" % g.broken, 16, dim)
	var tags: Array[String] = []
	if v.auto:
		tags.append("자동 구경 (T)")
	if v.fast:
		tags.append("빨리 (F)")
	_text(v, Vector2(x, 690), "  ·  ".join(tags), 15, Color("8fd3ff"))

static func _end(v: BrickView, g: BrickGame, off: Vector2) -> void:
	v.draw_rect(Rect2(off, Vector2(g.W, g.H)), Color(0, 0, 0, 0.55))
	var win := g.state == "win"
	var lines := [["킹을 잡았다!" if win else "체크메이트", 46, Color("ffd34d") if win else Color("ff5a5a"), 300.0],
		["턴 %d · 깬 벽돌 %d · 최고 콤보 %d · 공 %d" % [g.turn, g.broken, g.best_combo, g.army.size()], 16, Color.WHITE, 345.0],
		["클릭 · R = 다시", 18, Color("a39cb8"), 385.0]]
	for l in lines:
		var w := v.font.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1]).x
		var at := off + Vector2(g.W * 0.5 - w * 0.5, l[3])
		v.draw_string_outline(v.font, at, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1], 8, Color.BLACK)
		v.draw_string(v.font, at, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1], l[2])
