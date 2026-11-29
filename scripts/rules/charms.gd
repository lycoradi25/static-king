class_name Charms
extends RefCounted
## 부적 규칙 (data/charms.cfg). 돈이 생길 때마다 여기에 물어서 부적 효과를 더함.
## 돈의 뜻 (11-30): 잡아서 벌고 (주 수입), 버텨서 지킨다 (저금), 전술은 실력 보너스. 부적 = 무엇을 키울지 고르는 빌드.
## 돌려주는 hits = 이번에 터진 부적 칸 번호들 (화면이 그 스티커를 흔듦)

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

## 설명 (숫자는 금 테까지 셈한 값). idx = 내 부적 칸 (-1 = 상점에 나온 것)
static func desc(rs: RunState, id: String, idx: int, lang: int) -> String:
	var t := str(val(id, "desc" if lang == 0 else "desc_en", ""))
	return t % amt_at(rs, idx, id) if "%d" in t else t.replace("%%", "%")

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

## 잡기 돈. info = {"mover": 잡은 기물 이름, "moves": 둔 수, "again": 한 번 더 두기 중, "power": 능력으로 잡음}
static func capture(rs: RunState, value: int, info: Dictionary) -> Dictionary:
	var n := value
	var hits: Array[int] = []
	for i in rs.charms.size():
		var a := amt_at(rs, i)
		match rs.charms[i]:
			"bounty":
				n += a
				hits.append(i)
			"pawndream":
				if info.get("mover", "") == "p":
					n += a
					hits.append(i)
			"chain":
				if info.get("again", false):
					n += a
					hits.append(i)
			"fuse_wire":
				if info.get("power", false):
					n += a
					hits.append(i)
	# 곱하기는 더한 뒤에
	for i in rs.charms.size():
		var a := amt_at(rs, i)
		match rs.charms[i]:
			"biggame":
				if value >= 5:
					n *= a
					hits.append(i)
			"latenight":
				if int(info.get("moves", 0)) > 30:
					n *= a
					hits.append(i)
	return {"n": n, "hits": hits}

## 전술 돈 (kind = check · disc_check · fork · discover)
static func tactic(rs: RunState, kind: String, value: int) -> Dictionary:
	var n := value
	var hits: Array[int] = []
	for i in rs.charms.size():
		var a := amt_at(rs, i)
		match rs.charms[i]:
			"megaphone":
				if kind == "check" or kind == "disc_check":
					n += a
					hits.append(i)
			"twofork":
				if kind == "fork":
					n *= a
					hits.append(i)
			"hiddenhand":
				if kind == "discover" or kind == "disc_check":
					n *= a
					hits.append(i)
	return {"n": n, "hits": hits}

## 몇 수마다 저금하나
static func bank_every(rs: RunState) -> int:
	var e := int(rs.cfg("bank_every", 10))
	for i in slots_of(rs, "hourglass"):
		e -= amt_at(rs, i)
	return maxi(4, e)

## k 번째 저금 (1, 2, 3 …) 때 받는 버팀 돈
static func bank_pay(rs: RunState, k: int) -> Dictionary:
	var n := k
	var hits: Array[int] = []
	for i in slots_of(rs, "piggy"):
		n += amt_at(rs, i)
		hits.append(i)
	return {"n": n, "hits": hits}

## 지면 저금 안 한 돈 중 잃는 몫 (%)
static func loss_pct(rs: RunState) -> int:
	if not slots_of(rs, "insurance").is_empty():
		return 0
	return int(rs.cfg("loss_pct", 50))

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
