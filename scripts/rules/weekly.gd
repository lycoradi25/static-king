class_name Weekly
extends RefCounted
## 주간 미션 (14차): 한 주 5장 (게시판), 1장은 빨간 필수. 규칙 판단만 (돈 · 연출은 mission_flow.gd).
## 미션 한 장 = {"id", "n": 지금까지, "need", "ok": bool, "red": bool}. 숫자 = data/weekly.cfg.

const DATA := "res://data/weekly.cfg"
static var _cfg: ConfigFile

static func cfg() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(DATA)
	return _cfg

static func val(id: String, key: String, def: Variant = "") -> Variant:
	return cfg().get_value(id, key, def)

static func ids() -> Array[String]:
	var out: Array[String] = []
	for s in cfg().get_sections():
		if s != "rule":
			out.append(s)
	return out

static func make(id: String, red: bool = false) -> Dictionary:
	return {"id": id, "n": 0, "need": int(val(id, "need", 1)), "ok": false, "red": red}

## 새 주: 서로 다른 5장, 첫 장이 빨간 필수
static func roll(rng: RandomNumberGenerator) -> Array:
	var pool := ids()
	var out: Array = []
	for k in mini(int(val("rule", "count", 5)), pool.size()):
		var j := rng.randi_range(0, pool.size() - 1)
		out.append(make(pool[j], k == 0))
		pool.remove_at(j)
	return out

## 한 장 바꾸기 (같은 주에 없는 것으로, 빨강은 그대로)
static func reroll(list: Array, k: int, rng: RandomNumberGenerator) -> void:
	var have: Array = list.map(func(m: Dictionary) -> String: return str(m["id"]))
	var pool := ids().filter(func(i: String) -> bool: return not i in have)
	if pool.is_empty():
		return
	list[k] = make(pool[rng.randi_range(0, pool.size() - 1)], bool(list[k]["red"]))

static func reroll_price(times: int) -> int:
	var ps := str(val("rule", "reroll", "3,6,12")).split(",")
	return int(ps[mini(times, ps.size() - 1)]) * (1 << maxi(0, times - ps.size() + 1))

static func text(m: Dictionary, lang: int) -> String:
	return str(val(str(m["id"]), "name" if lang == 0 else "en", "?"))

static func kind(m: Dictionary) -> String:
	return str(val(str(m["id"]), "kind", ""))

static func pay(m: Dictionary) -> int:
	return int(val(str(m["id"]), "pay", 10))

## 사건을 셈. 돌려줌 = 이번에 막 성공했나.
## ev: "cap" (v = 잡힌 기물) · "cap_game" (v = 이번 판 잡은 수) · "tac" (v = 전술 이름) · "survive" (v = 수)
##     "pin_day" (v = 오늘 돈) · "promo" · "triple" · "coins" (v = 가진 돈)
static func count(m: Dictionary, ev: String, v: Variant) -> bool:
	if bool(m["ok"]):
		return false
	var id := str(m["id"])
	var k := kind(m)
	match ev:
		"cap":
			if k == "cap" and Pieces.look(str(v)) == str(val(id, "look", "")):
				m["n"] = int(m["n"]) + 1
		"tac":
			if k == "tac":
				var t := str(val(id, "tac", ""))
				if str(v) == t or (str(v) == "disc_check" and t in ["discover", "check"]):
					m["n"] = int(m["n"]) + 1
		"promo", "triple":
			if k == ev:
				m["n"] = int(m["n"]) + 1
		"cap_game", "survive", "pin_day", "coins":
			if k == ev:
				m["n"] = maxi(int(m["n"]), int(v))
	if int(m["n"]) >= int(m["need"]):
		m["n"] = int(m["need"])
		m["ok"] = true
		return true
	return false

## 빨간 필수를 못 했으면 상납금 배수
static func tax(list: Array) -> float:
	for m in list:
		if bool(m["red"]) and not bool(m["ok"]):
			return float(val("rule", "red_tax", 1.25))
	return 1.0
