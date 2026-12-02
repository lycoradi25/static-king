class_name BrickReact
extends RefCounted
## 체스 벽돌깨기 (넷째판): 깨짐 · 연쇄 · 판 끝 움직임 · 새 줄.
## 내 기물이 깨지면 둘레에 피해 (연쇄 → 콤보 돈): 폰 = 대각선 위 · 나이트 = L 칸 · 비숍 = 대각선 줄 · 룩 = 가로세로 · 퀸 = 둘레 8칸
## 판 끝: 적 기물이 실제 체스 걸음으로 바닥 쪽으로 (가장 멀리 · 룩 · 비숍 · 퀸은 최대 max_move 칸)
##   → 가는 길에 내 기물이 있으면 잡아먹음 (돈 없음) → 내 기물은 한 칸씩 내려옴 → 맨 위 새 줄 → 맨 아래 줄에 닿으면 게임오버

const KNIGHT := [Vector2i(1, 2), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(-2, 1),
	Vector2i(1, -2), Vector2i(2, -1), Vector2i(-1, -2), Vector2i(-2, -1)]
const DIAG := [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const ORTHO := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const NONE := Vector2i(-1, -1)

static func damage(g: BrickGame, b: Dictionary, n: int, at: Vector2) -> void:
	var queue: Array = [[b, n, at]]
	while not queue.is_empty():
		var it: Array = queue.pop_front()
		var br: Dictionary = it[0]
		if not g.bricks.has(br):
			continue
		br.hp -= int(it[1])
		var center := g.rect_of(br).get_center()
		if br.hp > 0:
			g.emit("hit", {"pos": it[2], "kind": br.kind, "side": br.side, "id": br.id, "center": center})
			continue
		g.bricks.erase(br)
		g.broken += 1
		g.emit("break", {"pos": center, "kind": br.kind, "side": br.side, "id": br.id, "rect": g.rect_of(br)})
		g.pay(br, true)
		if br.side != "me":
			continue
		var cells := splash_cells(g, br)
		g.emit("splash", {"pos": center, "kind": br.kind, "cells": cells})
		var sp := int(g.num("mine", "splash", 3))
		var seen := {}
		for cc in cells:
			var o := g.brick_at(cc.x, cc.y)
			if not o.is_empty() and not seen.has(o.id):
				seen[o.id] = true
				queue.append([o, sp, g.rect_of(o).get_center()])

## 내 기물이 깨질 때 피해 주는 칸
static func splash_cells(g: BrickGame, b: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var at := Vector2i(b.c, b.r)
	match b.kind:
		"P":
			out = [at + Vector2i(-1, -1), at + Vector2i(1, -1)]
		"N":
			for o in KNIGHT:
				out.append(at + o)
		"B":
			for d in DIAG:
				for k in range(1, int(g.num("mine", "bishop_chain", 3)) + 1):
					out.append(at + d * k)
		"R":
			for c in g.cols:
				if c != b.c:
					out.append(Vector2i(c, b.r))
			for r in g.rows:
				if r != b.r:
					out.append(Vector2i(b.c, r))
		"Q":
			for d in DIAG + ORTHO:
				out.append(at + d)
	return out

# ---------- 적의 다음 수 ----------

## 적 기물이 이번에 갈 칸 (바닥 쪽으로 가장 멀리 · 같으면 잡기 · 가운데 쪽 · 왼쪽). 못 가면 NONE.
## 화면이 미리 보기에 같은 함수를 씀 → 보이는 것 = 실제로 가는 곳.
static func plan(g: BrickGame, b: Dictionary) -> Vector2i:
	var at := Vector2i(b.c, b.r)
	var opts: Array[Vector2i] = []
	var maxm: Dictionary = g.num("foe", "max_move", {})
	match b.kind:
		"P":
			if _empty(g, at + Vector2i(0, 1)):
				opts.append(at + Vector2i(0, 1))
			for dx in [-1, 1]:
				var t: Vector2i = at + Vector2i(dx, 1)
				if _mine(g, t):
					opts.append(t)
		"N":
			for o in KNIGHT:
				var t2: Vector2i = at + o
				if o.y > 0 and g.inside(t2.x, t2.y) and (_empty(g, t2) or _mine(g, t2)):
					opts.append(t2)
		_:
			var dirs: Array = []
			if b.kind == "B" or b.kind == "Q" or b.kind == "K":
				dirs += [Vector2i(1, 1), Vector2i(-1, 1)]
			if b.kind == "R" or b.kind == "Q" or b.kind == "K":
				dirs.append(Vector2i(0, 1))
			var lim := 1 if b.kind == "K" else int(maxm.get(b.kind, 4))
			for d in dirs:
				var p: Vector2i = at
				for k in lim:
					p += d
					if not g.inside(p.x, p.y):
						break
					if _mine(g, p):
						opts.append(p)
						break
					if not _empty(g, p):
						break
					opts.append(p)
	if opts.is_empty():
		return NONE
	var best: Vector2i = opts[0]
	for o2 in opts:
		if _better(g, o2, best, at):
			best = o2
	return best

static func _better(g: BrickGame, a: Vector2i, b: Vector2i, at: Vector2i) -> bool:
	if a.y != b.y:
		return a.y > b.y
	var ca := _mine(g, a)
	var cb := _mine(g, b)
	if ca != cb:
		return ca
	var mid := (g.cols - 1) * 0.5
	if absf(a.x - mid) != absf(b.x - mid):
		return absf(a.x - mid) < absf(b.x - mid)
	return a.x < b.x

static func _empty(g: BrickGame, p: Vector2i) -> bool:
	return g.inside(p.x, p.y) and g.brick_at(p.x, p.y).is_empty()

static func _mine(g: BrickGame, p: Vector2i) -> bool:
	if not g.inside(p.x, p.y):
		return false
	var o := g.brick_at(p.x, p.y)
	return not o.is_empty() and o.side == "me"

# ---------- 판 끝 ----------

static func advance(g: BrickGame) -> void:
	# 1) 적: 아래쪽 기물부터 체스 걸음으로
	var foes := g.bricks.filter(func(b: Dictionary) -> bool: return b.side == "foe")
	foes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.r > b.r)
	for f in foes:
		if not g.bricks.has(f):
			continue
		var to := plan(g, f)
		if to == NONE:
			continue
		var from := g.rect_of(f).get_center()
		var prey := g.brick_at(to.x, to.y)
		if not prey.is_empty():
			g.bricks.erase(prey)
			g.emit("captured", {"pos": g.rect_of(prey).get_center(), "kind": prey.kind, "by": f.kind})
			g.pay(prey, false)
		var pk := g.pickup_at(to.x, to.y)
		if not pk.is_empty():
			g.pickups.erase(pk)
		f.c = to.x
		f.r = to.y
		g.emit("foe_move", {"from": from, "to": g.rect_of(f).get_center(), "kind": f.kind, "capture": not prey.is_empty()})
	# 2) 내 기물 · 줍기: 아래쪽부터 한 칸 (막히면 그대로)
	var mine := g.bricks.filter(func(b: Dictionary) -> bool: return b.side == "me")
	mine.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.r > b.r)
	for m in mine:
		if g.brick_at(m.c, m.r + 1).is_empty() and g.inside(m.c, m.r + 1):
			var pk2 := g.pickup_at(m.c, m.r + 1)
			if not pk2.is_empty():
				g.pickups.erase(pk2)
			m.r += 1
	for p in g.pickups:
		p.r += 1
	g.pickups = g.pickups.filter(func(p: Dictionary) -> bool: return p.r < g.rows - 1 and g.brick_at(p.c, p.r).is_empty())
	# 3) 새 줄 4) 바닥
	spawn_row(g)
	for b in g.bricks:
		if b.r >= g.rows - 1:
			g.emit("reach", {"pos": g.rect_of(b).get_center(), "side": b.side})
			g._over("bottom")
			return

static func _hp(g: BrickGame, side: String, kind: String) -> int:
	var mult: Dictionary = g.num("mine" if side == "me" else "foe", "hp_mult", {})
	return maxi(1, ceili((g.level + int(g.num("row", "hp_base", 2))) * float(mult.get(kind, 1.0))))

static func _pick(g: BrickGame, w: Dictionary) -> String:
	var total := 0
	for k in w:
		total += int(w[k])
	var x := g.rng.randi_range(0, total - 1)
	for k in w:
		x -= int(w[k])
		if x < 0:
			return k
	return "P"

## 맨 위 (0번 줄 바로 아래, 1번 줄) 에 새 줄: 기물 몇 개 (일부는 적) + 줍기 하나
static func spawn_row(g: BrickGame) -> void:
	var free: Array[int] = []
	for c in g.cols:
		if g.cell_free(c, 1):
			free.append(c)
	for i in range(free.size() - 1, 0, -1):
		var j := g.rng.randi_range(0, i)
		var t := free[i]
		free[i] = free[j]
		free[j] = t
	if free.is_empty():
		return
	g.pickups.append({"c": free.pop_back(), "r": 1})
	var n := mini(free.size(), g.rng.randi_range(int(g.num("row", "min", 2)), int(g.num("row", "max", 4))))
	for i in n:
		var side := "foe" if g.rng.randf() < float(g.num("row", "foe_chance", 0.3)) and not g.no_foe else "me"
		var kind := _pick(g, g.num("row", "foe_weight" if side == "foe" else "mine_weight", {"P": 1}))
		g.add_brick(kind, side, free[i], 1, _hp(g, side, kind))
