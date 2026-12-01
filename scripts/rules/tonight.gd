class_name Tonight
extends RefCounted
## 오늘 밤 대국 보너스 (12-01 사용자 결정 카드 "오늘 밤 대국 보너스 넣기"): 아침 777 에서 같은 갈래 셋 → 그날 밤 대국 한 판만.
##   나이트 · 비숍 · 룩 · 퀸 셋 = 내 폰 하나가 그 셋 중 가장 높은 기물로 (예: 나이트 · 나이트 · 켄타우로스 → 켄타우로스)
##   폰 셋 = 3번째 줄에 그 폰 하나 더 · 킹 셋 (잭팟) = 돈 + 잡음 카드 1장 (기계의 수 하나를 아무 수로)
## 쌓아 두는 곳 = rs.stacks["tonight"] ([{"sq", "code"}]) → 대국 시작 때 꺼내 판에 놓고 비움 (군대는 그대로).

const PAWN_ORDER := ["e2", "d2", "f2", "c2", "g2", "b2", "h2", "a2"]
const EXTRA_ORDER := ["e3", "d3", "f3", "c3"]

## 777 결과로 보너스를 줌 → 돌려줌: {"kind": "piece" | "extra" | "jam" | "", "sq", "code"}
static func grant(rs: RunState, judge: Dictionary) -> Dictionary:
	if bool(judge.get("jackpot", false)):
		rs.cards["jam"] = int(rs.cards.get("jam", 0)) + 1
		return {"kind": "jam", "sq": -1, "code": ""}
	var tl := str(judge.get("triple", ""))
	if tl == "" or tl == "k":
		return {"kind": "", "sq": -1, "code": ""}
	var code := str(judge.get("best", tl))
	var list: Array = rs.stacks.get("tonight", [])
	var taken: Array = list.map(func(e: Dictionary) -> int: return int(e["sq"]))
	var sq := -1
	# 하드 모드는 내 기물을 늘리지 않음 (12-01 사용자 "하드모드에서 내 기물 추가시키는거 하지 마. 난 안샀는데 계속 추가됨"). 핀볼 효과는 그대로
	if tl == "p" and rs.hard:
		return {"kind": "", "sq": -1, "code": ""}
	if tl == "p":
		for nm in EXTRA_ORDER:
			var i := Board.name_to_sq(nm)
			if not rs.army.has(i) and not i in taken:
				sq = i
				break
	else:
		for nm in PAWN_ORDER:
			var i := Board.name_to_sq(nm)
			if rs.army.has(i) and Pieces.look(str(rs.army[i])) == "p" and not i in taken and not rs.checks_at_start(i, code):
				sq = i
				break
	if sq < 0:
		return {"kind": "", "sq": -1, "code": ""}
	list.append({"sq": sq, "code": code})
	rs.stacks["tonight"] = list
	return {"kind": "extra" if tl == "p" else "piece", "sq": sq, "code": code}

## 대국 시작: 쌓인 보너스를 꺼냄 (비움)
static func take(rs: RunState) -> Array:
	var list: Array = rs.stacks.get("tonight", [])
	rs.stacks.erase("tonight")
	return list

## 판에 놓기 (start_fen 이 부름)
static func apply(b: Board, list: Array) -> void:
	for e in list:
		b.sq[int(e["sq"])] = str(e["code"]).to_upper()
