class_name BrickReact
extends RefCounted
## 체스 벽돌깨기 (스와이프 방식): 상대 기물 벽돌 반응 · 턴마다 내려오기 · 새 줄 · 킹 보스.
##   폰 = 깨지면 대각선 아래 두 칸에 파편 피해 (폰이 잡는 방향)
##   룩 = 체력 1.5배 · 깨지면 같은 가로 · 세로줄 모두에 금 (피해)
##   비숍 = 맞으면 공을 대각선으로 꺾음 · 깨지면 대각선 줄 연쇄 피해
##   나이트 = 턴마다 처음 맞을 때 L 자 빈칸으로 도망
##   퀸 = 체력 2배 · 깨지면 둘레 8칸 폭발 피해 · 대신 내려올 때 두 줄씩 (빨리 다가옴)
##   킹 (2×2) = 정해진 턴에 나오는 보스 · 체력 큼 · 턴마다 옆으로 한 칸 피함 · 깨면 이김
## 파편 · 금 · 연쇄 피해 = 깨진 기물 최대 체력 × splash (끝수 올림)

const KNIGHT := [Vector2i(1, 2), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(-2, 1),
	Vector2i(1, -2), Vector2i(2, -1), Vector2i(-1, -2), Vector2i(-2, -1)]

static func damage(g: BrickGame, b: Dictionary, n: int, at: Vector2, ball: Dictionary = {}) -> void:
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
			if br.kind == "N" and not br.dodged and not ball.is_empty():
				_dodge(g, br, ball)
			continue
		g.bricks.erase(br)
		g.broken += 1
		g.emit("break", {"pos": center, "kind": br.kind, "id": br.id, "combo": g.combo, "rect": g.rect_of(br)})
		var sp := ceili(br.max * float(g.num("bricks", "splash", 0.34)))
		var cells: Array[Vector2i] = []
		match br.kind:
			"K":
				g.state = "win"
				g.emit("win", {"pos": center})
				return
			"P":
				cells = [Vector2i(br.c - 1, br.r + 1), Vector2i(br.c + 1, br.r + 1)]
				g.emit("pawn_shard", {"pos": center, "cells": cells})
			"Q":
				for dx in [-1, 0, 1]:
					for dy in [-1, 0, 1]:
						if dx != 0 or dy != 0:
							cells.append(Vector2i(br.c + dx, br.r + dy))
				g.emit("burst", {"pos": center})
			"R":
				for c in g.cols:
					cells.append(Vector2i(c, br.r))
				for r in g.rows:
					cells.append(Vector2i(br.c, r))
				g.emit("crack", {"pos": center, "c": br.c, "r": br.r})
			"B":
				var reach := int(g.num("bricks", "bishop_chain", 3))
				for dx in [-1, 1]:
					for dy in [-1, 1]:
						for k in range(1, reach + 1):
							cells.append(Vector2i(br.c + dx * k, br.r + dy * k))
				g.emit("diag", {"pos": center, "reach": reach})
		var seen := {}
		for cc in cells:
			var o := g.brick_at(cc.x, cc.y)
			if not o.is_empty() and not seen.has(o.id):
				seen[o.id] = true
				queue.append([o, sp, g.rect_of(o).get_center()])

static func _dodge(g: BrickGame, br: Dictionary, ball: Dictionary) -> void:
	var opts: Array[Vector2i] = []
	for o in KNIGHT:
		var c: int = br.c + o.x
		var r: int = br.r + o.y
		if r < 1 or r > g.rows - 3 or not g.cell_free(c, r):
			continue
		if _cell_has_ball(g, c, r):
			continue
		opts.append(Vector2i(c, r))
	if opts.is_empty():
		return
	var from := g.rect_of(br).get_center()
	var to: Vector2i = opts[g.rng.randi_range(0, opts.size() - 1)]
	br.c = to.x
	br.r = to.y
	br.dodged = true
	g.emit("dodge", {"from": from, "to": g.rect_of(br).get_center(), "kind": "N"})

static func _cell_has_ball(g: BrickGame, c: int, r: int) -> bool:
	var cellr := Rect2(c * g.cell, r * g.cell, g.cell, g.cell)
	for b in g.balls:
		if not b.done and g._overlap(cellr, b.pos):
			return true
	return false

# ---------- 턴 끝 ----------

## 상대 군대가 내려옴 → 킹 옆걸음 → 새 줄 (또는 킹 등장) → 맨 아래에 닿았는지
static func advance(g: BrickGame) -> void:
	# 아래쪽부터 내려야 퀸 두 줄 걸음이 막히는지 바르게 봄
	var order := g.bricks.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.r + a.h > b.r + b.h)
	for b in order:
		var steps := int(g.num("bricks", "queen_step", 2)) if b.kind == "Q" else 1
		var moved := 0
		for s in steps:
			if s > 0 and not _below_free(g, b):
				break
			b.r += 1
			moved += 1
		b.dodged = false
		if b.kind == "Q" and moved > 1:
			g.emit("queen_rush", {"pos": g.rect_of(b).get_center()})
	for p in g.pickups:
		p.r += 1
	g.pickups = g.pickups.filter(func(p: Dictionary) -> bool: return p.r < g.rows - 1)
	var k := g.king()
	if not k.is_empty():
		_king_step(g, k)
	if g.turn == int(g.num("king", "turn", 10)):
		_spawn_king(g)
	else:
		spawn_row(g)
	for b in g.bricks:
		if b.r + b.h >= g.rows:
			g.state = "mate"
			g.emit("mate", {"pos": g.rect_of(b).get_center()})
			return

static func _below_free(g: BrickGame, b: Dictionary) -> bool:
	var r: int = b.r + b.h
	for c in range(b.c, b.c + b.w):
		var o := g.brick_at(c, r)
		if not o.is_empty() and o.id != b.id:
			return false
	return true

static func _king_step(g: BrickGame, k: Dictionary) -> void:
	var dirs := [-1, 1] if g.rng.randf() < 0.5 else [1, -1]
	for d in dirs:
		var nc: int = k.c + d
		if nc < 0 or nc + k.w > g.cols:
			continue
		var edge: int = nc if d < 0 else nc + k.w - 1
		var free := true
		for r in range(k.r, k.r + k.h):
			if not g.brick_at(edge, r).is_empty():
				free = false
		if free:
			var from := g.rect_of(k).get_center()
			k.c = nc
			g.emit("dodge", {"from": from, "to": g.rect_of(k).get_center(), "kind": "K"})
			return

static func _hp(g: BrickGame, kind: String) -> int:
	var mult: Dictionary = g.num("bricks", "hp_mult", {})
	return maxi(1, ceili(g.turn * float(mult.get(kind, 1.0))))

static func _pick_kind(g: BrickGame) -> String:
	var w: Dictionary = g.num("bricks", "weight", {"P": 1})
	var total := 0
	for k in w:
		total += int(w[k])
	var x := g.rng.randi_range(0, total - 1)
	for k in w:
		x -= int(w[k])
		if x < 0:
			return k
	return "P"

## 맨 위 (1번 줄) 에 새 줄: 기물 몇 개 + 줍기 하나 (+폰, 가끔 다른 기물)
static func spawn_row(g: BrickGame) -> void:
	var free: Array[int] = []
	for c in g.cols:
		if g.cell_free(c, 1):
			free.append(c)
	_shuffle(g, free)
	if free.is_empty():
		return
	var pc: int = free.pop_back()
	var pk := "P"
	if g.rng.randf() < float(g.num("pickup", "extra_chance", 0.18)):
		var ex: Dictionary = g.num("pickup", "extra", {"N": 1})
		var keys := ex.keys()
		pk = str(keys[g.rng.randi_range(0, keys.size() - 1)])
	g.pickups.append({"c": pc, "r": 1, "kind": pk})
	var n := mini(free.size(), g.rng.randi_range(int(g.num("bricks", "row_min", 2)), int(g.num("bricks", "row_max", 5))))
	for i in n:
		var kind := _pick_kind(g)
		g.add_brick(kind, free[i], 1, 1, 1, _hp(g, kind))

static func _spawn_king(g: BrickGame) -> void:
	var c := g.rng.randi_range(1, g.cols - 3)
	for r in [1, 2]:
		for cc in [c, c + 1]:
			var o := g.brick_at(cc, r)
			if not o.is_empty():
				g.bricks.erase(o)
			var p := g.pickup_at(cc, r)
			if not p.is_empty():
				g.pickups.erase(p)
	var hp := ceili(g.turn * float(g.num("king", "hp_mult", 8.0)))
	var k := g.add_brick("K", c, 1, 2, 2, hp)
	# 킹 양옆을 폰이 지킴
	for cc in [c - 1, c + 2]:
		if g.cell_free(cc, 1):
			g.add_brick("P", cc, 1, 1, 1, _hp(g, "P"))
	g.emit("king_arrive", {"pos": g.rect_of(k).get_center()})

static func _shuffle(g: BrickGame, a: Array[int]) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := g.rng.randi_range(0, i)
		var t := a[i]
		a[i] = a[j]
		a[j] = t
