class_name Odds
extends RefCounted
## 확률 단말기 (14차, 뒤 벽 가운데): 777 릴의 기물 무게 · 기계 퀸 줄이기 · 종족 강화 (1 ~ 5단계).
## (11-30 사용자 "클로버 핏처럼 기물 별 확률 조작도 가능하게" · "폰이라던가 나이트 종족 일괄 강화 등도 하면 빌드 짜는 재미")
## 저장 = run.stacks: "odds" (칸 번호 문자열 → 무게) · "odds_n" (바꾼 수) · "queen_cut" · "queen_n" · "tribe" (갈래 → 단계)
## 숫자 = data/pinball.cfg [odds]. 걸리는 점: 너무 세면 매일 같은 맞춤만 노림 → 값이 쓸 때마다 오름.

static func n(key: String, def: float) -> float:
	return Pinball.num("odds", key, def)

static func weight(rs: RunState, id: String) -> float:
	return float((rs.stacks.get("odds", {}) as Dictionary).get(id, 1.0))

static func tune_price(rs: RunState) -> int:
	return int(n("tune_price", 3)) + int(n("tune_grow", 2)) * int(rs.stacks.get("odds_n", 0))

## d = +1 (더 자주) · -1 (덜 · 0 이면 뺌)
static func can_tune(rs: RunState, id: String, d: int) -> bool:
	var w := weight(rs, id) + d
	return w >= 0.0 and w <= n("weight_max", 5) and rs.coins >= tune_price(rs)

static func tune(rs: RunState, id: String, d: int) -> bool:
	if not can_tune(rs, id, d):
		return false
	rs.coins -= tune_price(rs)
	rs.stacks["odds_n"] = int(rs.stacks.get("odds_n", 0)) + 1
	var o: Dictionary = (rs.stacks.get("odds", {}) as Dictionary).duplicate()
	o[id] = weight(rs, id) + d
	rs.stacks["odds"] = o
	return true

static func queen_price(rs: RunState) -> int:
	return int(round(n("queen_price", 8) * pow(n("queen_grow", 1.5), int(rs.stacks.get("queen_n", 0)))))

## 기계 퀸은 0.25 아래로는 못 줄임 (꽝이 아예 없어지지 않게)
static func can_cut_queen(rs: RunState) -> bool:
	return Slot.queen_w(rs) - float(rs.stacks.get("queen_cut", 0.0)) - n("queen_cut", 0.5) >= 0.25 and rs.coins >= queen_price(rs)

static func cut_queen(rs: RunState) -> bool:
	if not can_cut_queen(rs):
		return false
	rs.coins -= queen_price(rs)
	rs.stacks["queen_n"] = int(rs.stacks.get("queen_n", 0)) + 1
	rs.stacks["queen_cut"] = float(rs.stacks.get("queen_cut", 0.0)) + n("queen_cut", 0.5)
	return true

static func tribe(rs: RunState) -> Dictionary:
	return rs.stacks.get("tribe", {})

static func tribe_lv(rs: RunState, look: String) -> int:
	return int(tribe(rs).get(look, 0))

## 다음 단계 값 (-1 = 끝)
static func tribe_price(rs: RunState, look: String) -> int:
	var ps := Pinball.num_s("odds", "tribe_price", "10,20,35,55,80").split(",")
	var lv := tribe_lv(rs, look)
	return -1 if lv >= ps.size() else int(ps[lv])

static func can_tribe(rs: RunState, look: String) -> bool:
	var p := tribe_price(rs, look)
	return p >= 0 and rs.coins >= p

static func up_tribe(rs: RunState, look: String) -> bool:
	if not can_tribe(rs, look):
		return false
	rs.coins -= tribe_price(rs, look)
	var t: Dictionary = tribe(rs).duplicate()
	t[look] = tribe_lv(rs, look) + 1
	rs.stacks["tribe"] = t
	return true

## 릴 그림 (단말기 설정 + 부적 반영)
static func symbols(rs: RunState) -> Array:
	var qx := -float(rs.stacks.get("queen_cut", 0.0)) - 0.5 * Charms.total(rs, "queen_ward")
	qx = maxf(qx, 0.25 - Slot.queen_w(rs))
	return Slot.symbols(rs, rs.stacks.get("odds", {}), float(rs.stacks.get("stars", 0)) + Charms.total(rs, "star"), qx)
