class_name Charms
extends RefCounted
## 부적 규칙 (data/charms.cfg). 13차 (11-30): 돈은 도박 (체스판 룰렛) 에서만 → 부적은 룰렛 · 대국 내기를 비틂.
## 효과 숫자는 total(rs, id) 로 읽고, 실제로 쓰는 곳은 Roulette · GambleFlow · Missions (docs/도박_설계.md).
## 자리 시너지: 금 테 = 바로 아래 칸 부적의 숫자 ×2.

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

## 가진 id 부적 숫자의 합 (금 테까지). 없으면 0
static func total(rs: RunState, id: String) -> int:
	var n := 0
	for i in slots_of(rs, id):
		n += amt_at(rs, i)
	return n

static func can_sell(id: String) -> bool:
	return not bool(val(id, "nosell", false))
