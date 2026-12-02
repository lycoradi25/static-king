class_name BrickReact
extends RefCounted
## 체스 벽돌깨기 (셋째판): 벽돌 반응 · 판 깔기 · 폰 행진.
## 내 기물 (깨지면 돈 · 둘레에 피해 → 연쇄 = 콤보 돈)
##   폰 = 대각선 위 두 칸 · 나이트 = L 칸 · 비숍 = 대각선 줄 (맞으면 공도 대각선으로 꺾음) · 룩 = 가로세로 줄 · 퀸 = 둘레 8칸
##   킹 = 깨면 이번 판 돈이 반으로 (피해 쏴야 함)
##   폰은 턴마다 한 칸 위로 · 맨 윗줄에 닿으면 퀸 (값 1 → 9)
## 상대 기물 (돈 없음): 깨지면 체스 걸음으로 공격하는 칸의 내 벽돌에 큰 피해. 그렇게 깨진 내 기물은 돈이 없음.

const KNIGHT := [Vector2i(1, 2), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(-2, 1),
	Vector2i(1, -2), Vector2i(2, -1), Vector2i(-1, -2), Vector2i(-2, -1)]
const DIAG := [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const ORTHO := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## 피해. paid = 이 피해로 깨진 내 기물이 돈을 주는가 (상대 공격에서 시작된 것은 false)
static func damage(g: BrickGame, b: Dictionary, n: int, at: Vector2, paid: bool = true) -> void:
	var queue: Array = [[b, n, at, paid]]
	while not queue.is_empty():
		var it: Array = queue.pop_front()
		var br: Dictionary = it[0]
		if not g.bricks.has(br):
			continue
		br.hp -= int(it[1])
		var pay: bool = it[3]
		var center := g.rect_of(br).get_center()
		if br.hp > 0:
			g.emit("hit", {"pos": it[2], "kind": br.kind, "side": br.side, "id": br.id, "center": center})
			continue
		g.bricks.erase(br)
		g.broken += 1
		g.emit("break", {"pos": center, "kind": br.kind, "side": br.side, "id": br.id, "rect": g.rect_of(br), "paid": pay})
		if br.side == "foe":
			var cells := attacks(g, br)
			g.emit("foe_attack", {"pos": center, "kind": br.kind, "cells": cells})
			var dmg := int(g.num("foe", "attack", 8))
			for cc in cells:
				var o := g.brick_at(cc.x, cc.y)
				if not o.is_empty() and o.side == "me":
					queue.append([o, dmg, g.rect_of(o).get_center(), false])
			continue
		g.pay(br, pay)
		if br.kind == "K":
			continue
		var cells2 := splash_cells(g, br)
		g.emit("splash", {"pos": center, "kind": br.kind, "cells": cells2})
		var sp := int(g.num("mine", "splash", 3))
		var seen := {}
		for cc in cells2:
			var o := g.brick_at(cc.x, cc.y)
			if not o.is_empty() and not seen.has(o.id):
				seen[o.id] = true
				queue.append([o, sp, g.rect_of(o).get_center(), pay])

## 내 기물이 깨질 때 피해 주는 칸 (위 = 상대 쪽)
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

## 상대 기물이 체스 걸음으로 공격하는 칸 (상대는 위에서 아래로 둠 · 긴 걸음은 처음 막힌 칸까지)
static func attacks(g: BrickGame, b: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var at := Vector2i(b.c, b.r)
	match b.kind:
		"P":
			out = [at + Vector2i(-1, 1), at + Vector2i(1, 1)]
		"N":
			for o in KNIGHT:
				out.append(at + o)
		"K":
			for d in DIAG + ORTHO:
				out.append(at + d)
		_:
			var dirs: Array = []
			if b.kind == "B" or b.kind == "Q":
				dirs += DIAG
			if b.kind == "R" or b.kind == "Q":
				dirs += ORTHO
			for d in dirs:
				var p: Vector2i = at + d
				while p.x >= 0 and p.x < g.cols and p.y >= 0 and p.y < g.rows:
					out.append(p)
					if not g.brick_at(p.x, p.y).is_empty():
						break
					p += d
	var ok: Array[Vector2i] = []
	for p in out:
		if p.x >= 0 and p.x < g.cols and p.y >= 0 and p.y < g.rows:
			ok.append(p)
	return ok

# ---------- 판 깔기 · 폰 행진 ----------

## 내 군대 + 상대 기물 + 줍기를 기물 줄에 랜덤으로 깜. 폰은 맨 위 두 줄에는 안 놓음 (바로 승급 방지)
static func deal(g: BrickGame) -> void:
	var top := int(g.num("field", "row_top", 1))
	var bottom := int(g.num("field", "row_bottom", 7))
	var cells: Array[Vector2i] = []
	for r in range(top, bottom + 1):
		for c in g.cols:
			cells.append(Vector2i(c, r))
	_shuffle(g, cells)
	var army: Dictionary = g.num("mine", "army", {"P": 8})
	var hp: Dictionary = g.num("mine", "hp", {})
	var kinds: Array[String] = []
	for k in ["Q", "R", "B", "N", "K", "P"]:
		for i in int(army.get(k, 0)):
			kinds.append(k)
	for k in kinds:
		for i in cells.size():
			if k == "P" and cells[i].y < top + 2:
				continue
			g.add_brick(k, "me", cells[i].x, cells[i].y, int(hp.get(k, 3)))
			cells.remove_at(i)
			break
	var fw: Dictionary = g.num("foe", "weight", {"P": 1})
	var fhp: Dictionary = g.num("foe", "hp", {})
	for i in mini(int(g.num("foe", "count", 4)), cells.size()):
		var k := _pick(g, fw)
		var at: Vector2i = cells.pop_back()
		g.add_brick(k, "foe", at.x, at.y, int(fhp.get(k, 3)))
	for i in mini(int(g.num("round", "pickups", 2)), cells.size()):
		var at2: Vector2i = cells.pop_back()
		g.pickups.append({"c": at2.x, "r": at2.y})

## 턴 끝: 내 폰이 한 칸 위로 (막히면 그대로) · 맨 윗줄 = 퀸 승급
static func march(g: BrickGame) -> void:
	if not bool(g.num("mine", "pawn_march", true)):
		return
	var top := int(g.num("field", "row_top", 1))
	var pawns := g.bricks.filter(func(b: Dictionary) -> bool: return b.side == "me" and b.kind == "P")
	pawns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.r < b.r)
	for p in pawns:
		if p.r - 1 < top or not g.cell_free(p.c, p.r - 1):
			continue
		var from := g.rect_of(p).get_center()
		p.r -= 1
		g.emit("pawn_move", {"from": from, "to": g.rect_of(p).get_center()})
		if p.r == top:
			var qhp := int((g.num("mine", "hp", {}) as Dictionary).get("Q", 16))
			p.kind = "Q"
			p.hp = qhp
			p.max = qhp
			g.emit("promote", {"pos": g.rect_of(p).get_center()})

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

static func _shuffle(g: BrickGame, a: Array[Vector2i]) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := g.rng.randi_range(0, i)
		var t := a[i]
		a[i] = a[j]
		a[j] = t
