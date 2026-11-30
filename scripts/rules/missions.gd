class_name Missions
extends RefCounted
## 미션 기계 규칙 (data/missions.cfg). 판이 시작되면 릴 4칸 (때 · 누가 · 어디 · 보너스) 이 돌아 미션 줄을 만듦.
## (11-30 사용자 "오른쪽 기계 아래쪽에 돌아가는 기계?로 주 수입인 미션" · "미션 기계 더 다양하게 미션 나오게 설계해봐")
## 한 줄 = {"w": 때, "side": me|enemy, "pc": 기물, "at": 어디, "v": 어디 숫자, "b": 보너스, "sp": 특별 ("" = 아님), "n": 특별 숫자,
##   "st": "" 진행 · ok 성공 · fail 실패, "stake": 얹은 돈, "hold": [릴 4칸 잠금], "prog": 특별 진행}
## 맞는지 판단 (piece_ok · at_ok) 도 여기. 언제 묻는지는 view/mission_flow.gd.

const PATH := "res://data/missions.cfg"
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

static func of_reel(reel: String) -> Array[String]:
	var out: Array[String] = []
	for id in _c().get_sections():
		if str(val(id, "reel", "")) == reel:
			out.append(id)
	return out

static func _pick(rs: RunState, ids: Array[String], lucky: bool = false) -> String:
	var total := 0.0
	var ws: Array[float] = []
	for id in ids:
		var w := float(val(id, "weight", 1.0))
		if lucky and bool(val(id, "lucky", false)):
			w *= float(Charms.val("m_lucky", "amt", 3))
		ws.append(w)
		total += w
	var r := rs.rng.randf() * total
	for k in ids.size():
		r -= ws[k]
		if r <= 0.0:
			return ids[k]
	return ids.back()

## 이번 판 줄 수 (넷째 줄 부적 +1)
static func lines(rs: RunState) -> int:
	return int(rule("lines", 3)) + Charms.slots_of(rs, "m_line").size() * int(Charms.val("m_line", "amt", 1))

## 새 줄 하나
static func roll(rs: RunState) -> Dictionary:
	var l := {"w": "", "side": "me", "pc": "p_any", "at": "a_any", "v": 0, "b": "b_none", "sp": "", "n": 0,
		"st": "", "stake": 0, "hold": [false, false, false, false], "prog": 0}
	reroll(rs, l)
	return l

## 잠기지 않은 칸만 다시 돌림 (말이 안 되는 조합은 걸러 냄)
static func reroll(rs: RunState, l: Dictionary) -> void:
	var h: Array = l["hold"]
	var lucky := Charms.has(rs, "m_lucky")
	if not h[3]:
		l["b"] = _pick(rs, of_reel("bonus"), lucky)
		# 첫 판은 저주 없음 (아직 미션을 모름)
		while rs.games <= 1 and str(l["b"]) == "b_curse":
			l["b"] = _pick(rs, of_reel("bonus"), lucky)
	var keep_sp: bool = str(l["sp"]) != "" and (h[0] or h[1] or h[2])
	if keep_sp:
		return
	var keep_w: bool = str(l["w"]) != "" and h[0]
	if not keep_w and not (h[1] or h[2]) and rs.rng.randi_range(1, 100) <= int(rule("special_pct", 22)):
		_special(rs, l)
		return
	if str(l["sp"]) != "":
		# 특별 미션이었는데 잠근 칸이 없음 → 보통 줄로
		l["sp"] = ""
		keep_w = false
	for _t in 60:
		if not keep_w:
			l["w"] = _pick(rs, of_reel("when"))
		var sides := str(val(l["w"], "sides", "me")).split(",")
		if not h[1] or not str(l["side"]) in sides or not valid(l):
			l["side"] = sides[rs.rng.randi_range(0, sides.size() - 1)]
			l["pc"] = "p_k" if bool(val(l["w"], "king", false)) else _pick(rs, of_reel("who"))
		if not h[2] or not valid(l):
			l["at"] = _pick(rs, of_reel("at"))
			match str(l["at"]):
				"a_file", "a_rank": l["v"] = rs.rng.randi_range(0, 7)
				"a_sq": l["v"] = rs.rng.randi_range(0, 63)
		if valid(l):
			return
		# 잠근 칸끼리 안 맞으면 잠금을 풂
		h[1] = false
		h[2] = false

static func _special(rs: RunState, l: Dictionary) -> void:
	var id := _pick(rs, of_reel("special"))
	var ns := str(val(id, "ns", "1")).split(",")
	var k := rs.rng.randi_range(0, ns.size() - 1)
	l["sp"] = id
	l["n"] = int(ns[k])
	l["v"] = k
	l["w"] = ""
	if id == "s_still":
		var pcs := str(val(id, "pcs", "q")).split(",")
		l["pc"] = "p_" + pcs[rs.rng.randi_range(0, pcs.size() - 1)]

## 말이 되나 (폰은 1 · 8줄 · 구석에 못 섬, 메이트 · 판 끝 킹 칸은 어디든)
static func valid(l: Dictionary) -> bool:
	if str(l["sp"]) != "":
		return true
	var pc := str(l["pc"])
	var at := str(l["at"])
	var w := str(l["w"])
	if pc == "p_k" and not bool(val(w, "king", false)):
		return false
	if pc == "p_p":
		if at == "a_corner":
			return false
		if at == "a_rank" and int(l["v"]) in [0, 7]:
			return false
		if at == "a_sq" and int(l["v"]) / 8 in [0, 7]:
			return false
	# 저금 · 판 끝 + 아무 기물 + 어디서든 = 거저 → 다시
	if w in ["w_bank", "w_end"] and pc == "p_any" and at in ["a_any", "a_home", "a_light", "a_dark"]:
		return false
	# 메이트 · 내 진영 = 기계 킹이 내 쪽까지 와야 함 → 너무 드묾
	if w == "w_mate" and (at == "a_home" or at == "a_rank" and int(l["v"]) <= 3 or at == "a_sq" and int(l["v"]) / 8 <= 3):
		return false
	return true

# ---------- 수당 ----------
## 성공하면 받을 돈 (보너스 · 판돈 빼고). games = 몇 번째 도전
static func base_pay(rs: RunState, l: Dictionary) -> int:
	var m := 1.0
	if str(l["sp"]) != "":
		var ms := str(val(l["sp"], "muls", "3")).split(",")
		m = float(ms[clampi(int(l["v"]), 0, ms.size() - 1)])
	else:
		m = float(val(l["w"], "mul", 1.0)) * float(val(l["pc"], "mul", 1.0)) * float(val(l["at"], "mul", 1.0))
	var n := float(rule("base", 3)) * m * (1.0 + maxi(0, rs.games - 1) * float(rule("grow", 0.25)))
	return clampi(int(round(n)), 1, int(rule("max_pay", 150)))

## 보너스까지 (chained = 다른 줄이 먼저 성공함)
static func pay(rs: RunState, l: Dictionary, chained: bool) -> int:
	var n := base_pay(rs, l)
	match str(l["b"]):
		"b_plus": n += int(rule("plus", 5))
		"b_chain": n *= int(rule("chain_mul", 2)) if chained else 1
		_: n *= int(val(l["b"], "mul", 1))
	return n + int(l["stake"]) * int(rule("stake_mul", 3)) * Charms.roller_mul(rs)

## 저주 벌금 (면죄부 부적 = 0)
static func fine(rs: RunState, l: Dictionary) -> int:
	if str(l["b"]) != "b_curse" or Charms.has(rs, "m_pardon"):
		return 0
	return int(ceil(base_pay(rs, l) * 3 / 2.0))

## 다시 돌리기 값 (이번 판 uses 번째, 두 배씩)
static func spin_price(uses: int) -> int:
	return int(rule("spin_price", 2)) * int(pow(2, uses))

static func stakes() -> Array[int]:
	var out: Array[int] = []
	for s in str(rule("stakes", "2,5,10")).split(","):
		out.append(int(s))
	return out

# ---------- 맞나 ----------
## 기물 칸 (code = 판 위 기물 이름, 대소문자 상관없음)
static func piece_ok(pc: String, code: String) -> bool:
	var c := code.to_lower()
	match pc:
		"p_any": return c != "k"
		"p_up": return Pieces.tier(c) > 0
		"p_k": return c == "k"
	if c == "k":
		return false
	return Pieces.look(c) == pc.substr(2)

## 어디 칸
## 상대 진영 = 5 ~ 8줄 (기계 쪽), 내 진영 = 1 ~ 4줄 (누구 기물이든)
static func at_ok(at: String, v: int, sq: int) -> bool:
	if sq < 0:
		return false
	var f := sq % 8
	var r := sq / 8
	match at:
		"a_any": return true
		"a_far": return r >= 4
		"a_home": return r <= 3
		"a_light": return (f + r) % 2 == 1
		"a_dark": return (f + r) % 2 == 0
		"a_edge": return f == 0 or f == 7 or r == 0 or r == 7
		"a_center": return f in [3, 4] and r in [3, 4]
		"a_file": return f == v
		"a_rank": return r == v
		"a_corner": return f in [0, 7] and r in [0, 7]
		"a_sq": return sq == v
	return false

## 그 판에 (기물 · 어디) 를 만족하는 기물이 있나 (저금 · 판 끝)
static func board_has(b: Board, l: Dictionary, white: bool) -> bool:
	for i in 64:
		var p := b.sq[i]
		if p == "" or Board.is_white(p) != white:
			continue
		if piece_ok(str(l["pc"]), p) and at_ok(str(l["at"]), int(l["v"]), i):
			return true
	return false

# ---------- 글 ----------
static var _pools := {}

## 릴이 도는 동안 스쳐 가는 글 (칸마다)
static func pool(reel: int, lang: int) -> Array[String]:
	var key := "%d_%d" % [reel, lang]
	if not _pools.has(key):
		var out: Array[String] = []
		match reel:
			0:
				for id in of_reel("when"):
					out.append(_nm(id, lang))
			1:
				for id in of_reel("who"):
					out.append(_nm(id, lang))
			2:
				for id in of_reel("at"):
					out.append(at_text(id, 4, lang))
			_:
				for id in of_reel("bonus"):
					out.append(_nm(id, lang))
		_pools[key] = out
	return _pools[key]

static func _nm(id: String, lang: int) -> String:
	return str(val(id, "name" if lang == 0 else "en", id))

## 릴 4칸에 보일 글
static func reel_words(l: Dictionary, lang: int) -> Array[String]:
	var out: Array[String] = []
	if str(l["sp"]) != "":
		var ws := str(val(l["sp"], "words" if lang == 0 else "words_en", "")).split(",")
		for k in 3:
			var t := ws[k] if k < ws.size() else ""
			if "%d" in t:
				t = t % int(l["n"])
			elif "%s" in t:
				t = t % _nm(str(l["pc"]), lang)
			out.append(t)
	else:
		out.append(_nm(str(l["w"]), lang))
		var side := ("내 " if lang == 0 else "my ") if str(l["side"]) == "me" else ("상대 " if lang == 0 else "enemy ")
		out.append(side + _nm(str(l["pc"]), lang))
		out.append(at_text(str(l["at"]), int(l["v"]), lang))
	out.append(_nm(str(l["b"]), lang))
	return out

static func at_text(at: String, v: int, lang: int) -> String:
	var t := _nm(at, lang)
	match at:
		"a_file": return t % "abcdefgh"[v]
		"a_rank": return t % str(v + 1)
		"a_sq": return t % Board.sq_name(v)
	return t

## 한 줄 설명 (가운데 화면)
static func text(l: Dictionary, lang: int) -> String:
	if str(l["sp"]) != "":
		var t := str(val(l["sp"], "text" if lang == 0 else "text_en", ""))
		if "%s" in t:
			return t % [_nm(str(l["pc"]), lang), int(l["n"])]
		return t % int(l["n"])
	var w := reel_words(l, lang)
	return "%s · %s · %s" % [w[0], w[1], w[2]]

static func how(l: Dictionary, lang: int) -> String:
	var k := "desc" if lang == 0 else "desc_en"
	var t := "" if str(l["sp"]) != "" else str(val(l["w"], k, ""))
	var b := str(val(l["b"], k, ""))
	return (t + ("  ·  " + b if b != "" else "")).strip_edges()
