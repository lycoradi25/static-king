class_name Slot
extends RefCounted
## 777 슬롯 (14차, docs/핀볼_설계.md): 릴 3칸 = 내 군대 16개 (강화된 모습 그대로, 킹 포함) + 기계 퀸 ♛ (꽝) + ★ (아무 갈래로나 맞음).
## (11-30 사용자 "777 슬롯머신에 내 군대 기물들을 그대로 대입해서 … 나이트 나이트 켄타우로스 이런식으로 나오면 켄타우로스 효과가 발동")
## 한 번 당기면 나온 내 기물 3개가 손에 들어옴 → 플레이어가 핀볼판에 직접 놓음.
## 결정적: 시드 RNG 하나. 숫자 = data/pinball.cfg [slot] · [day].

const QUEEN := "Q"               # 기계 퀸 (꽝)
const STAR := "S"                # 별

## 릴 그림 목록: [{"id": "12" (칸 번호) | "Q" | "S", "code", "look", "w"}]
## odds = 확률 단말기에서 바꾼 무게 (칸 번호 문자열 → 배수, 0 = 뺌) · stars = ★ 무게
static func symbols(rs: RunState, odds: Dictionary = {}, stars: float = 0.0, queen_extra: float = 0.0) -> Array:
	var out: Array = []
	var sqs: Array = rs.army.keys()
	sqs.sort()
	for i in sqs:
		var w := float(odds.get(str(i), 1.0))
		if w > 0.0:
			out.append({"id": str(i), "code": str(rs.army[i]), "look": Pieces.look(str(rs.army[i])), "w": w})
	# 킹 (군대 표에는 없음, 늘 e1)
	var kw := float(odds.get("4", 1.0))
	if kw > 0.0 and not rs.army.has(4):
		out.append({"id": "4", "code": "k", "look": "k", "w": kw})
	out.append({"id": QUEEN, "code": "q", "look": "Q", "w": queen_w(rs) + queen_extra})
	var sw := float(Pinball.num("slot", "star_w", 0.0)) + stars
	if sw > 0.0:
		out.append({"id": STAR, "code": "", "look": "S", "w": sw})
	return out

## 기계 퀸 무게: 기본 + 진 판마다 조금씩 (기계가 강해짐)
static func queen_w(rs: RunState) -> float:
	return Pinball.num("slot", "queen_w", 1.0) + Pinball.num("slot", "queen_grow", 0.25) * maxi(0, rs.games - 1)

## 확률 (화면 막대용, 0 ~ 1)
static func chance(syms: Array, id: String) -> float:
	var tot := 0.0
	var mine := 0.0
	for s in syms:
		tot += float(s["w"])
		if s["id"] == id:
			mine += float(s["w"])
	return mine / maxf(0.0001, tot)

static func _pick(syms: Array, rng: RandomNumberGenerator) -> Dictionary:
	var tot := 0.0
	for s in syms:
		tot += float(s["w"])
	var x := rng.randf() * tot
	for s in syms:
		x -= float(s["w"])
		if x <= 0.0:
			return s
	return syms[-1]

## 당기기. hold = 붙잡은 릴 {릴 번호 0 ~ 2: 그림} (홀드). 돌려줌: 그림 3개
static func pull(syms: Array, rng: RandomNumberGenerator, hold: Dictionary = {}) -> Array:
	var out: Array = []
	for k in 3:
		if hold.has(k):
			out.append(hold[k])
		else:
			out.append(_pick(syms, rng))
	return out

## 맞춤 판정. 돌려줌: {"gold": [릴 번호], "triple": 갈래 ("" = 없음), "best": 셋 중 가장 높은 기물,
##   "jackpot": bool, "queens": n, "near": bool (두 개 맞고 하나가 한 칸 차이)}
static func judge(res: Array) -> Dictionary:
	var out := {"gold": [], "triple": "", "best": "", "jackpot": false, "queens": 0, "near": false}
	var looks: Array = []
	for s in res:
		looks.append(str(s["look"]))
		if s["look"] == "Q":
			out["queens"] = int(out["queens"]) + 1
	if int(out["queens"]) > 0:
		return out
	# 같은 갈래 세기 (★ 은 아무 갈래)
	var stars := looks.count("S")
	var best_lk := ""
	var best_n := 0
	for lk in ["k", "q", "r", "b", "n", "p"]:
		var n := looks.count(lk)
		if n > 0 and n + stars > best_n:
			best_n = n + stars
			best_lk = lk
	if best_lk == "" and stars > 0:
		best_lk = "p"
		best_n = stars
	if best_n >= 3:
		if best_lk == "k":
			out["jackpot"] = true
		out["triple"] = best_lk
		var top := ""
		for s in res:
			if s["look"] == best_lk and (top == "" or Pieces.value(str(s["code"])) + Pieces.tier(str(s["code"])) > Pieces.value(top) + Pieces.tier(top)):
				top = str(s["code"])
		out["best"] = top
		out["gold"] = [0, 1, 2]
	elif best_n == 2:
		for k in 3:
			if looks[k] == best_lk or looks[k] == "S":
				out["gold"].append(k)
		out["near"] = true
	return out

## 오늘 레버 값 (공짜를 다 쓴 뒤): 3 → 6 → 12
static func lever_price(paid: int) -> int:
	var ps := str(Pinball.num_s("day", "lever_price", "3,6,12")).split(",")
	return int(ps[mini(paid, ps.size() - 1)]) * (1 << maxi(0, paid - ps.size() + 1))
