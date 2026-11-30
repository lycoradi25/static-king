class_name Store
extends RefCounted
## 사기 · 가게 규칙 (data/store.cfg). 11-30 사용자 "플레이어가 돈으로 사기를 칠 수 있는 요소를 더 만들자".
## - 사기 (cheat): 판 중에 쓰는 버튼. 값은 한 판 안에서 쓸 때마다 오름 (하드 ×1.5, 공범 부적이 깎음)
## - 가게 (item): 상점에서 사면 다음 판에 한 번 (rs.mods). keep = 용병 · 주식 · 빚 (계속 남음)
## 돈과 이어짐: 주식 값 = 평가 막대, 빚 · 악마의 거래 → 기계가 세짐, 판돈 · 예언 → 큰손 부적, 사기에 쓴 돈 → 위조지폐.

const PATH := "res://data/store.cfg"
static var _cfg: ConfigFile

static func _c() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(PATH)
	return _cfg

static func val(id: String, key: String, def: Variant = "") -> Variant:
	return _c().get_value(id, key, def)

static func rule(key: String, def: Variant = 0) -> Variant:
	return _c().get_value("rule", key, def)

static func kind(id: String) -> String:
	return str(val(id, "kind", ""))

static func of_kind(k: String) -> Array[String]:
	var out: Array[String] = []
	for id in _c().get_sections():
		if kind(id) == k:
			out.append(id)
	return out

static func name_of(id: String, lang: int) -> String:
	return str(val(id, "name" if lang == 0 else "en", id))

static func desc(id: String, lang: int) -> String:
	var t := str(val(id, "desc" if lang == 0 else "desc_en", ""))
	match id:
		"bribe": return t % int(rule("bribe_max_value", 5))
		"prophecy": return t % int(rule("prophecy_mul", 4))
		"insure": return t % int(rule("insure_mul", 3))
		"wager": return t % [int(rule("wager_moves", 35)), int(rule("wager_mul", 3))]
		"devil_deal": return t % int(val("devil_deal", "gain", 30))
		"stock": return t % int(rule("stock_cap", 3))
		"loan": return t % [int(rule("loan", 30)), int(rule("loan_pay", 12))]
	return t

# ---------- 사기 (판 중) ----------
## uses = 이번 판에 쓴 횟수 · value = 매수할 기물 값
static func cheat_price(rs: RunState, id: String, uses: int, value: int = 0) -> int:
	var p := float(val(id, "price", 1))
	match str(val(id, "grow", "double")):
		"double": p *= pow(2.0, uses)
		"add": p *= uses + 1
	if rs.hard:
		p *= float(rule("hard_mul", 1.5))
	return maxi(1, int(ceil(p)) - Charms.cheat_discount(rs))

static func aims(id: String) -> bool:
	return bool(val(id, "aim", false))

# ---------- 가게 (상점) ----------
## 지금 상점에 보일 것 (조건이 맞는 것만)
static func shelf(rs: RunState) -> Array[String]:
	var out: Array[String] = []
	for id in of_kind("card") + of_kind("item") + of_kind("keep"):
		if bool(val(id, "need_up", false)) and _best_upgrade(rs) < 0:
			continue
		if bool(val(id, "need_next", false)) and (not rs.hard or rs.enemy_next.is_empty()):
			continue
		out.append(id)
	return out

## 주식 한 주 값 (평가 = 백 기준 센티폰. 기계가 이길수록 비쌈)
static func stock_price(eval_cp: float) -> int:
	var v := float(rule("stock_base", 6)) - eval_cp / float(rule("stock_per", 150))
	return clampi(int(round(v)), int(rule("stock_min", 2)), int(rule("stock_max", 12)))

static func stock_cap(rs: RunState) -> int:
	return int(rule("stock_cap", 3)) + Charms.stock_bonus(rs)

static func item_price(rs: RunState, id: String, eval_cp: float = 0.0) -> int:
	match id:
		"stock": return stock_price(eval_cp)
		"merc": return int(round(float(val(id, "price", 10)) * pow(float(rule("merc_grow", 1.8)), rs.mercs)))
	return int(val(id, "price", 0))

## 못 사는 까닭 ("" = 살 수 있음): have · full · coins · debt
static func why_not(rs: RunState, id: String, eval_cp: float = 0.0) -> String:
	match id:
		"stock":
			if rs.stock >= stock_cap(rs):
				return "full"
		"jam", "freeze", "bribe":
			if int(rs.cards.get(id, 0)) >= int(rule("card_max", 3)):
				return "full"
		"loan":
			if rs.debt > 0:
				return "have"
		"merc":
			if rs.mercs >= int(rule("merc_max", 2)) or _merc_square(rs) < 0:
				return "full"
		_:
			if rs.mods.has(id):
				return "have"
	if rs.coins < item_price(rs, id, eval_cp):
		return "coins"
	return ""

static func buy(rs: RunState, id: String, eval_cp: float = 0.0) -> bool:
	if why_not(rs, id, eval_cp) != "":
		return false
	rs.coins -= item_price(rs, id, eval_cp)
	match id:
		"stock": rs.stock += 1
		"jam", "freeze", "bribe": rs.cards[id] = int(rs.cards.get(id, 0)) + 1
		"loan":
			rs.coins += int(rule("loan", 30))
			rs.debt = int(rule("loan_owe", 36))
		"merc":
			rs.army[_merc_square(rs)] = "p"
			rs.mercs += 1
		"devil_deal":
			rs.coins += int(val("devil_deal", "gain", 30))
			rs.enemy_upgrade_now()
			rs.mods[id] = 1      # 상점 한 번에 한 번
		"spy":
			rs.enemy_next["in"] = int(rs.enemy_next["in"]) + 1
			rs.mods[id] = 1
		"wager":
			rs.mods[id] = int(val(id, "price", 10))
		_:
			rs.mods[id] = 1
	return true

static func _merc_square(rs: RunState) -> int:
	for n in str(rule("merc_squares", "d3,e3")).split(","):
		var i := Board.name_to_sq(n.strip_edges())
		if not rs.army.has(i):
			return i
	return -1

## 판 시작: 가게에서 산 것을 꺼냄 (rs.mods 비움) + 빚 갚기. 돌려줌 = {"mods", "paid", "missed", "upgraded"}
static func on_start(rs: RunState) -> Dictionary:
	var m := rs.mods.duplicate()
	rs.mods.clear()
	var r := {"mods": m, "bets": rs.bets.duplicate(true), "paid": 0, "missed": false, "upgraded": false}
	rs.bets.clear()
	if rs.debt > 0:
		var pay := mini(int(rule("loan_pay", 12)), rs.debt)
		if rs.coins >= pay:
			rs.coins -= pay
			rs.debt -= pay
			r["paid"] = pay
			if rs.debt == 0:
				rs.debt_miss = 0
		else:
			rs.debt = int(ceil(rs.debt * (100 + int(rule("loan_fee", 20))) / 100.0))
			rs.debt_miss += 1
			r["missed"] = true
			if rs.debt_miss >= int(rule("loan_strikes", 2)):
				rs.debt_miss = 0
				rs.enemy_upgrade_now()
				r["upgraded"] = true
	return r

## 이번 판 기계 배치 (뇌물 = 가장 센 강화를 처음 기물로 · 퓨즈 빼기 = 가장 센 기물이 빠짐)
static func enemy_today(rs: RunState, m: Dictionary) -> Dictionary:
	var e := rs.enemy.duplicate()
	if m.has("bribe_up"):
		var i := _best_upgrade(rs)
		if i >= 0:
			e[i] = str(rs.path_to(str(rs.enemy[i]).to_lower())[0])
	if m.has("pull"):
		var best := -1
		for i in e:
			if best < 0 or Pieces.value(str(e[i])) > Pieces.value(str(e[best])):
				best = i
		if best >= 0:
			e.erase(best)
	return e

## 기계의 강화 기물 중 가장 센 칸 (-1 = 없음)
static func _best_upgrade(rs: RunState) -> int:
	var best := -1
	for i in rs.enemy:
		if Pieces.tier(str(rs.enemy[i])) <= 0:
			continue
		if best < 0 or Pieces.value(str(rs.enemy[i])) > Pieces.value(str(rs.enemy[best])):
			best = i
	return best

# ---------- 내기 (돈 기계, 11-30) ----------
static func bets() -> Array[String]:
	return of_kind("bet")

static func choices(id: String) -> PackedStringArray:
	return str(val(id, "choices", "")).split(",")

static func pay_of(id: String, choice: String) -> int:
	var i := choices(id).find(choice)
	var p := str(val(id, "pays", "")).split(",")
	return int(p[i]) if i >= 0 and i < p.size() else 0

static func stakes() -> Array[int]:
	var out: Array[int] = []
	for n in str(rule("bet_stakes", "2,5,10")).split(","):
		out.append(int(n))
	return out

## 내기 걸기 (종류마다 한 판에 하나)
static func can_bet(rs: RunState, id: String, stake: int) -> bool:
	return not rs.bets.has(id) and rs.coins >= stake

static func bet(rs: RunState, id: String, choice: String, stake: int) -> bool:
	if not can_bet(rs, id, stake) or not choice in choices(id):
		return false
	rs.coins -= stake
	rs.bets[id] = [choice, stake]
	return true

## 처음 잡은 기물의 갈래
static func first_cat(code: String) -> String:
	var c := code.to_lower()
	if Pieces.tier(c) > 0 or c == "q":
		return "big"
	match c:
		"p": return "p"
		"r": return "r"
	return "minor"
