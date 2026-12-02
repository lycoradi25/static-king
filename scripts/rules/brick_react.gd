class_name BrickReact
extends RefCounted
## 체스 벽돌깨기: 상대 기물 벽돌이 맞았을 · 깨졌을 때 반응 + 파편 (12-02 시범판).
##   폰 = 한 방 · 깨지면 대각선 아래로 파편 2개 (폰이 잡는 방향, 아래 벽돌을 깸)
##   룩 = 3번 · 깨지면 같은 가로 · 세로줄 벽돌에 금 (피해 1)
##   비숍 = 공을 대각선으로 꺾음 · 깨지면 대각선 줄 연쇄 피해
##   나이트 = 맞으면 L 자 칸으로 도망
##   퀸 = 맞을 때마다 8방향 파편 (벽돌도 깨지만 내 킹 패들에 맞으면 잠깐 작아짐)
##   킹 (2×2) = 여러 번 · 맞으면 옆으로 한 칸 피함 · 깨면 이김

const KNIGHT := [Vector2i(1, 2), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(-2, 1),
	Vector2i(1, -2), Vector2i(2, -1), Vector2i(-1, -2), Vector2i(-2, -1)]

## 피해를 줌. 연쇄 (룩 금 · 비숍 줄 · 파편) 는 줄 세워서 차례로 (되부르기 없음).
static func damage(g: BrickGame, b: Dictionary, n: int, at: Vector2) -> void:
	var queue: Array = [[b, n, at]]
	while not queue.is_empty():
		var it: Array = queue.pop_front()
		var br: Dictionary = it[0]
		if not g.bricks.has(br):
			continue
		br.hp -= int(it[1])
		var pos: Vector2 = it[2]
		var center := g.rect_of(br).get_center()
		if br.hp > 0:
			g.emit("hit", {"pos": pos, "kind": br.kind, "id": br.id, "combo": g.combo, "center": center})
			_survive(g, br, pos)
			continue
		g.bricks.erase(br)
		g.broken += 1
		g.emit("break", {"pos": center, "kind": br.kind, "id": br.id, "combo": g.combo,
			"rect": g.rect_of(br)})
		match br.kind:
			"K":
				g.state = "win"
				g.emit("win", {"pos": center})
				return
			"P":
				var sp := float(g.num("bricks", "pawn_shard_speed", 280.0))
				for sx in [-1.0, 1.0]:
					_shard(g, center, Vector2(sx, 1.0).normalized() * sp, false, br.id)
			"Q":
				_burst(g, br, center)
			"R":
				for o in g.bricks.duplicate():
					if o.kind != "K" and (_in_row(o, br.r) or _in_col(o, br.c)):
						queue.append([o, 1, g.rect_of(o).get_center()])
				g.emit("crack", {"pos": center, "c": br.c, "r": br.r})
			"B":
				var reach := int(g.num("bricks", "bishop_chain", 3))
				var hit := {}
				for dx in [-1, 1]:
					for dy in [-1, 1]:
						for k in range(1, reach + 1):
							var o := g.brick_at(br.c + dx * k, br.r + dy * k)
							if not o.is_empty() and not hit.has(o.id):
								hit[o.id] = true
								queue.append([o, 1, g.rect_of(o).get_center()])
				g.emit("diag", {"pos": center, "c": br.c, "r": br.r, "reach": reach})

static func _in_row(o: Dictionary, r: int) -> bool:
	return r >= o.r and r < o.r + o.h

static func _in_col(o: Dictionary, c: int) -> bool:
	return c >= o.c and c < o.c + o.w

static func _survive(g: BrickGame, br: Dictionary, pos: Vector2) -> void:
	match br.kind:
		"N":
			var max_r := int(g.num("bricks", "dodge_max_row", 6))
			var opts: Array[Vector2i] = []
			for o in KNIGHT:
				var c: int = br.c + o.x
				var r: int = br.r + o.y
				if c < 0 or c >= g.cols or r < 0 or r > max_r:
					continue
				if not g.brick_at(c, r).is_empty():
					continue
				var cell := Rect2(c * g.cw, g.top + r * g.ch, g.cw, g.ch)
				if g._overlap(cell, g.ball.pos):
					continue
				opts.append(Vector2i(c, r))
			if not opts.is_empty():
				var from := g.rect_of(br).get_center()
				var to: Vector2i = opts[g.rng.randi_range(0, opts.size() - 1)]
				br.c = to.x
				br.r = to.y
				g.emit("dodge", {"from": from, "to": g.rect_of(br).get_center(), "kind": "N"})
		"K":
			var center := g.rect_of(br).get_center()
			var first := -1 if pos.x > center.x else 1
			for d in [first, -first]:
				var nc: int = br.c + d
				if nc < 0 or nc + br.w > g.cols:
					continue
				var free := true
				for rr in range(br.r, br.r + br.h):
					var cc: int = nc if d < 0 else nc + br.w - 1
					if not g.brick_at(cc, rr).is_empty():
						free = false
				if not free:
					continue
				br.c = nc
				g.emit("dodge", {"from": center, "to": g.rect_of(br).get_center(), "kind": "K"})
				break
		"Q":
			_burst(g, br, g.rect_of(br).get_center())

static func _burst(g: BrickGame, br: Dictionary, center: Vector2) -> void:
	var sp := float(g.num("bricks", "queen_shard_speed", 230.0))
	for i in 8:
		var a := TAU * i / 8.0
		_shard(g, center, Vector2(cos(a), sin(a)) * sp, true, br.id)
	g.emit("burst", {"pos": center})

static func _shard(g: BrickGame, pos: Vector2, vel: Vector2, hostile: bool, src: int) -> void:
	g.shards.append({"pos": pos, "vel": vel, "hostile": hostile, "src": src})

static func move_shards(g: BrickGame) -> void:
	var keep: Array[Dictionary] = []
	var cur := g.shards
	g.shards = []
	for s in cur:
		s.pos += s.vel * BrickGame.STEP
		var p: Vector2 = s.pos
		if p.x < 0.0 or p.x > g.W or p.y < 0.0 or p.y > g.H:
			continue
		# 내 킹 (패들) 에 맞음
		var hw := g.paddle_w() * 0.5
		if p.y >= g.paddle_y and p.y <= g.paddle_y + g.paddle_h and absf(p.x - g.paddle_x) <= hw:
			if s.hostile:
				g.stun = float(g.num("bricks", "stun_time", 1.2))
				g.emit("stung", {"pos": p})
			continue
		var hit := {}
		for b in g.bricks:
			if b.id != s.src and g.rect_of(b).has_point(p):
				hit = b
				break
		if not hit.is_empty():
			g.emit("shard_hit", {"pos": p})
			damage(g, hit, 1, p)
			continue
		keep.append(s)
	keep.append_array(g.shards)  # 이번 걸음에 새로 생긴 파편
	g.shards = keep
