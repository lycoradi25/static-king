class_name Charms
extends RefCounted
## 부적 규칙 (data/charms.cfg). 돈이 생길 때마다 여기에 물어서 부적 효과를 더함.
## 돈의 뜻 (11-30): 잡아서 벌고 (주 수입), 버텨서 지킨다 (저금), 전술은 실력 보너스. 부적 = 무엇을 키울지 고르는 빌드.
## (11-30 사용자 "부적 클로버 핏처럼 더 다양하게 하고 더 재밋도록") → 쌓이는 부적 · 확률 (행운) · 저주 (센 대신 벌) ·
## 한 번 쓰는 부적 · 갈래 시너지 (사냥꾼 모임 · 무지개) · 자리 시너지 (금 테) · 기물 모양 (기병대 · 공성 · 순례자)
## 돌려주는 hits = 이번에 터진 부적 칸 번호들, labels = 그때 띄울 글 ("+3" · "×2") — 화면이 그 스티커를 흔듦.
## 확률은 RunState.rng 하나 (결정적).

const PATH := "res://data/charms.cfg"
static var _cfg: ConfigFile

static func _c() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(PATH)
	return _cfg

static func all() -> PackedStringArray:
	return _c().get_sections()

static func val(id: String, key: String, def: Variant = "") -> Variant:
	return _c().get_value(id, key, def)

static func name_of(id: String, lang: int) -> String:
	return str(val(id, "name" if lang == 0 else "en", id))

static func group(id: String) -> String:
	return str(val(id, "group", ""))

static func rarity(id: String) -> String:
	return str(val(id, "rarity", "c"))

## 설명 (숫자는 금 테까지 셈한 값). idx = 내 부적 칸 (-1 = 상점에 나온 것)
static func desc(rs: RunState, id: String, idx: int, lang: int) -> String:
	var t := str(val(id, "desc" if lang == 0 else "desc_en", ""))
	t = t % amt_at(rs, idx, id) if "%d" in t else t.replace("%%", "%")
	var st := int(rs.stacks.get(id, 0))
	if st > 0 and idx >= 0:
		t += (" (지금 %d)" if lang == 0 else " (now %d)") % st
	return t

## 칸 idx 부적의 숫자 (바로 앞 칸 = 벽에서 위가 금 테면 ×2)
static func amt_at(rs: RunState, idx: int, id: String = "") -> int:
	if id == "":
		id = rs.charms[idx]
	var a := int(val(id, "amt", 0))
	if idx > 0 and idx < rs.charms.size() and rs.charms[idx - 1] == "frame" and id != "frame":
		a *= int(val("frame", "amt", 2))
	return a

## 가진 부적 중 id 의 칸들
static func slots_of(rs: RunState, id: String) -> Array[int]:
	var out: Array[int] = []
	for i in rs.charms.size():
		if rs.charms[i] == id:
			out.append(i)
	return out

static func has(rs: RunState, id: String) -> bool:
	return id in rs.charms

## 확률 % (편자가 키움)
static func _chance(rs: RunState, id: String) -> int:
	var c := int(val(id, "chance", 0)) + int(rs.stacks.get("hot", 0))
	for i in slots_of(rs, "horseshoe"):
		c *= amt_at(rs, i)
	return mini(100, c)

static func _roll(rs: RunState, id: String) -> bool:
	var ok := rs.rng.randi_range(1, 100) <= _chance(rs, id)
	# 도박꾼: 터질 때마다 이번 판 확률이 오름 (판 시작에 "hot" 지움)
	if ok:
		for i in slots_of(rs, "gambler"):
			rs.stacks["hot"] = int(rs.stacks.get("hot", 0)) + amt_at(rs, i)
	return ok

## 갈래 수 (무지개)
static func kinds(rs: RunState) -> int:
	var g: Array[String] = []
	for id in rs.charms:
		if not group(id) in g:
			g.append(group(id))
	return g.size()

static func _hit(r: Dictionary, i: int, label: String) -> void:
	r["hits"].append(i)
	r["labels"].append(label)

## 잡기 돈. info = {"mover": 잡은 기물 이름, "look": 모양 (n · b · r …), "moves": 둔 수, "k": 이번 판 몇 번째 잡기,
##   "again": 한 번 더 두기 중, "power": 능력으로 잡음, "eval": 평가 (백 기준 센티폰),
##   "up": 기계가 강화한 기물을 잡음, "turn": 매수한 기물이 잡음, "refund": 희생 환급 (잃은 기물 값, 0 = 없음)}
static func capture(rs: RunState, value: int, info: Dictionary) -> Dictionary:
	var r := {"n": value, "hits": [], "labels": []}
	var look := str(info.get("look", ""))
	# 더하기 먼저
	for i in rs.charms.size():
		var a := amt_at(rs, i)
		var add := 0
		match rs.charms[i]:
			"bounty": add = a
			"pawndream": add = a if info.get("mover", "") == "p" else 0
			"cavalry": add = a if look == "n" and not info.get("power", false) else 0
			"siege": add = a if look == "r" and not info.get("power", false) else 0
			"pilgrim": add = a if look == "b" and not info.get("power", false) else 0
			"chain": add = a if info.get("again", false) else 0
			"fuse_wire": add = a if info.get("power", false) else 0
			"snowball": add = (int(info.get("k", 1)) / 3) * a
			"guild":
				var hunts := 0
				for id in rs.charms:
					if group(id) == "hunt":
						hunts += 1
				add = hunts * a   # 자기 포함 (사냥꾼 모임도 사냥 갈래)
			"rainbow": add = maxi(0, kinds(rs) - 1) * a
			"altar": add = int(rs.stacks.get("altar", 0)) * a
			"execute": add = a if info.get("up", false) else 0
			"refund": add = int(info.get("refund", 0)) * a
		if add > 0:
			r["n"] += add
			_hit(r, i, "+%d" % add)
	# 곱하기는 더한 뒤에
	for i in rs.charms.size():
		var a := amt_at(rs, i)
		var mul := 1
		match rs.charms[i]:
			"biggame": mul = a if value >= 5 else 1
			"latenight": mul = a if int(info.get("moves", 0)) > 30 else 1
			"comeback": mul = a if float(info.get("eval", 0.0)) <= -500.0 else 1
			"dice": mul = a if _roll(rs, "dice") else 1
			"glass", "cursedcoin", "timebomb": mul = a
			"humble": mul = a if look == "p" and value >= 5 and not info.get("power", false) else 1
			"tower": mul = clampi(1 + rs.coins / 50, 1, a)
			"turncoat": mul = a if info.get("turn", false) else 1
		if mul > 1:
			r["n"] *= mul
			_hit(r, i, "×%d" % mul)
	return r

## 전술 돈 (kind = check · disc_check · fork · discover)
static func tactic(rs: RunState, kind: String, value: int) -> Dictionary:
	var r := {"n": value, "hits": [], "labels": []}
	for i in rs.charms.size():
		var a := amt_at(rs, i)
		match rs.charms[i]:
			"megaphone":
				if kind == "check" or kind == "disc_check":
					r["n"] += a
					_hit(r, i, "+%d" % a)
			"twofork":
				if kind == "fork":
					r["n"] *= a
					_hit(r, i, "×%d" % a)
			"hiddenhand":
				if kind == "discover" or kind == "disc_check":
					r["n"] *= a
					_hit(r, i, "×%d" % a)
	return r

## 몇 수마다 저금하나
static func bank_every(rs: RunState) -> int:
	var e := int(rs.cfg("bank_every", 10))
	for i in slots_of(rs, "hourglass"):
		e -= amt_at(rs, i)
	return maxi(4, e)

## k 번째 저금 (1, 2, 3 …) 때 받는 버팀 돈. pieces = 판 위 내 기물 수 (킹 빼고)
static func bank_pay(rs: RunState, k: int, pieces: int = 0, streak: int = 0) -> Dictionary:
	var r := {"n": k, "hits": [], "labels": []}
	for i in rs.charms.size():
		var a := amt_at(rs, i)
		var add := 0
		match rs.charms[i]:
			"piggy": add = a
			"turtle": add = (pieces / 4) * a
			"scar": add = (int(rs.stacks.get("scar", 0)) / 2) * a
			"lottery": add = a if _roll(rs, "lottery") else 0
			"streak": add = (streak / 5) * a
		if add > 0:
			r["n"] += add
			_hit(r, i, "+%d" % add)
	return r

## 모든 돈에 마지막으로 (악마의 계약 ×1.5)
static func final(rs: RunState, n: int) -> int:
	for i in slots_of(rs, "devil"):
		n = int(ceil(n * amt_at(rs, i) / 2.0))
	return n

## 지면 저금 안 한 돈 중 잃는 몫 (%). 저주받은 동전 = 전부 (100), 보험 = 0 (보험금은 insurance_pay)
static func loss_pct(rs: RunState) -> int:
	if has(rs, "cursedcoin"):
		return 100
	if has(rs, "insurance"):
		return 0
	return int(rs.cfg("loss_pct", 50))

## 지면 받는 보험금
static func insurance_pay(rs: RunState) -> int:
	var n := 0
	for i in slots_of(rs, "insurance"):
		n += amt_at(rs, i)
	return n

## 값 깎기 (%): 업그레이드 = 쿠폰, 합체 = 용광로
static func discount(rs: RunState, fusion: bool) -> int:
	var d := 0
	for i in slots_of(rs, "furnace" if fusion else "coupon"):
		d += amt_at(rs, i)
	return mini(80, d)

## 하드 모드 기계 강화가 늦어지는 판 수
static func enemy_delay(rs: RunState) -> int:
	var d := 0
	for i in slots_of(rs, "remote"):
		d += amt_at(rs, i)
	return d

# ---------- 판 시작 · 끝 · 그 밖 ----------
## 판 시작 돈 (이자 · 진화의 표)
static func on_start(rs: RunState) -> Dictionary:
	var r := {"n": 0, "hits": [], "labels": []}
	for i in rs.charms.size():
		var a := amt_at(rs, i)
		var add := 0
		match rs.charms[i]:
			"interest": add = mini(6 * a, (rs.coins / 5) * a)
			"evolution": add = mini(8 * a, rs.bought * a)
		if add > 0:
			r["n"] += add
			_hit(r, i, "+%d" % add)
	return r

## 판 끝: 패배의 기억 쌓기 · 시한폭탄 터짐. 돌려줌 = 사라진 부적 이름들
static func on_end(rs: RunState, won: bool) -> Array[String]:
	if not won and has(rs, "scar"):
		rs.stacks["scar"] = mini(int(val("scar", "cap", 10)), int(rs.stacks.get("scar", 0)) + 1)
	var gone: Array[String] = []
	for id in rs.charms:
		if bool(val(id, "oneshot", false)):
			gone.append(id)
	for id in gone:
		rs.charms.erase(id)
	return gone

## 내 기물을 잃음 → 유리 대포 벌금
static func on_lost_piece(rs: RunState) -> int:
	var n := 0
	for i in slots_of(rs, "glass"):
		n += 3
	return n

## 합체함 → 희생의 제단
static func on_fuse(rs: RunState) -> int:
	if not has(rs, "altar"):
		return 0
	rs.stacks["altar"] = int(rs.stacks.get("altar", 0)) + 1
	return 8

# ---------- 사기 · 기세 (11-30) ----------
## 평가가 크게 움직임 (delta = 백 기준 센티폰 변화): 기계 분노 (내 쪽으로) · 공매도 (떨어짐)
static func swing(rs: RunState, delta: float) -> Dictionary:
	var r := {"n": 0, "hits": [], "labels": []}
	for i in rs.charms.size():
		var a := amt_at(rs, i)
		var add := 0
		match rs.charms[i]:
			"rage": add = a if delta >= 300.0 else 0
			"short": add = a if delta <= -300.0 else 0
		if add > 0:
			r["n"] += add
			_hit(r, i, "+%d" % add)
	return r

## 판 중 사기 값 깎기 (공범)
static func cheat_discount(rs: RunState) -> int:
	var d := 0
	for i in slots_of(rs, "accomplice"):
		d += amt_at(rs, i)
	return d

## 주식 칸 더 (대주주) · 지면 받는 주식 돈 배수
static func stock_bonus(rs: RunState) -> int:
	return 2 * slots_of(rs, "holder").size()

static func stock_mul(rs: RunState) -> int:
	var m := 1
	for i in slots_of(rs, "holder"):
		m *= amt_at(rs, i)
	return m

## 지면 사기에 쓴 돈 중 돌려받는 % (위조지폐)
static func counterfeit_pct(rs: RunState) -> int:
	var p := 0
	for i in slots_of(rs, "counterfeit"):
		p += amt_at(rs, i)
	return mini(100, p)

## 관객 한 명당 돈 (0 = 관객 부적 없음)
static func audience_pay(rs: RunState) -> int:
	var n := 0
	for i in slots_of(rs, "audience"):
		n += amt_at(rs, i)
	return n

## 판돈 · 예언 배수 (큰손)
static func roller_mul(rs: RunState) -> int:
	var m := 1
	for i in slots_of(rs, "highroller"):
		m *= amt_at(rs, i)
	return m

static func can_sell(id: String) -> bool:
	return not bool(val(id, "nosell", false))
