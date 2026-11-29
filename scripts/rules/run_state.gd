class_name RunState
extends RefCounted
## 한 사람의 도전 상태: 돈 · 강화 · 덤 기물 · 단계. 화면은 여기에 묻고 명령만 보낸다.
## 결정적: 난수는 시드 받은 RNG 하나 (시험 · 봇에서 같은 결과).

const STAGES := "res://data/stages.cfg"
const TREE := "res://data/tree.cfg"

var coins := 0
var upgrades := {}                 # 줄기 ("n") → 지금 글자 ("h")
var extras: Array[String] = []     # 덤 기물 줄기들 ("n", "b", ...)
var stage := 1
var best := 0                      # 가장 멀리 깬 단계
var rng := RandomNumberGenerator.new()
var _stages := ConfigFile.new()
var _tree := ConfigFile.new()

func _init(seed_value: int = 1) -> void:
	rng.seed = seed_value
	_stages.load(STAGES)
	_tree.load(TREE)
	coins = int(_tree.get_value("run", "start_coins", 0))

func stage_count() -> int:
	return _stages.get_sections().size()

func stage_value(s: int, key: String, def: Variant = null) -> Variant:
	return _stages.get_value(str(s), key, def)

func stage_name(s: int, lang: int) -> String:
	return str(stage_value(s, "name_ko" if lang == 0 else "name_en", "?"))

func current(base: String) -> String:
	return upgrades.get(base, base)

## 이 단계 시작 판 (우리 강화 · 덤 기물 적용)
func stage_fen(s: int) -> String:
	var b := Board.from_fen(str(stage_value(s, "fen")))
	for i in 64:
		var p := b.sq[i]
		if p != "" and Board.is_white(p) and p != "K" and p != "P":
			b.sq[i] = current(p.to_lower()).to_upper()
	var slots := str(stage_value(s, "slots", "")).split(" ", false)
	var k := 0
	for x in extras:
		while k < slots.size() and b.sq[Board.name_to_sq(slots[k])] != "":
			k += 1
		if k >= slots.size():
			break
		b.sq[Board.name_to_sq(slots[k])] = current(x).to_upper()
		k += 1
	b._fix_castle()
	return b.to_fen()

func max_extras() -> int:
	return str(stage_value(1, "slots", "")).split(" ", false).size()

## 상점 물건 하나 = 트리 줄 id. 살 수 있는 것 중 N 개를 랜덤으로
func candidates() -> Array[String]:
	var out: Array[String] = []
	for id in _tree.get_sections():
		if id == "run":
			continue
		if _tree.has_section_key(id, "extra"):
			if extras.size() < max_extras():
				out.append(id)
		elif current(str(_tree.get_value(id, "base"))) == str(_tree.get_value(id, "from")):
			out.append(id)
	return out

## 다음 판에 그 기물이 있어야 강화를 보여 줌 (없는 기물 강화는 사도 안 보여서 헷갈림, 11-29 사용자 "드래곤 비숍 샀는데 어떻게 추가해?")
func usable_now(id: String) -> bool:
	if is_extra(id):
		return true
	var want := str(_tree.get_value(id, "from")).to_upper()
	var b := Board.from_fen(stage_fen(stage))
	return want in b.sq

func roll_offers() -> Array[String]:
	var pool := candidates().filter(func(id: String) -> bool: return usable_now(id))
	var out: Array[String] = []
	var n := int(_tree.get_value("run", "shop_offers", 3))
	while not pool.is_empty() and out.size() < n:
		out.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return out

func price(id: String) -> int:
	return int(_tree.get_value(id, "price", 0))

func reroll_price() -> int:
	return int(_tree.get_value("run", "reroll", 1))

## 물건이 만드는 기물 글자 (화면 · 설명용)
func item_letter(id: String) -> String:
	if _tree.has_section_key(id, "extra"):
		return current(str(_tree.get_value(id, "extra")))
	return str(_tree.get_value(id, "to"))

func item_from(id: String) -> String:
	if _tree.has_section_key(id, "extra"):
		return ""
	return str(_tree.get_value(id, "from"))

func is_extra(id: String) -> bool:
	return _tree.has_section_key(id, "extra")

func buy(id: String) -> bool:
	if coins < price(id) or not id in candidates():
		return false
	coins -= price(id)
	if is_extra(id):
		extras.append(str(_tree.get_value(id, "extra")))
	else:
		upgrades[str(_tree.get_value(id, "base"))] = str(_tree.get_value(id, "to"))
	return true

func on_capture(letter: String) -> int:
	var v := Pieces.value(letter)
	coins += v
	return v

func on_win() -> int:
	var bonus := int(_tree.get_value("run", "win_bonus", 5)) * stage
	coins += bonus
	best = max(best, stage)
	stage += 1
	return bonus

func finished() -> bool:
	return stage > stage_count()

## 질 때 남길 수 있는 칸 수 (가장 멀리 깬 단계로 늘어남: 1 → 3)
func keep_slots() -> int:
	var at := str(_tree.get_value("run", "keep_slots_at", "0,3,6")).split(",")
	var n := 0
	for a in at:
		if best >= int(a):
			n += 1
	return max(n, 1)

## 가진 것 목록: ["u:n"] = 나이트 줄기 강화, ["x:0"] = 덤 기물 0번
func owned() -> Array[String]:
	var out: Array[String] = []
	for base in upgrades:
		out.append("u:" + str(base))
	for i in extras.size():
		out.append("x:" + str(i))
	return out

func owned_letter(item: String) -> String:
	var kind := item.substr(0, 1)
	var rest := item.substr(2)
	if kind == "u":
		return current(rest)
	return current(extras[int(rest)])

## 지면: 고른 것만 남기고 1단계부터
func lose(keep: Array) -> void:
	var nu := {}
	var nx: Array[String] = []
	for item in keep.slice(0, keep_slots()):
		var kind := str(item).substr(0, 1)
		var rest := str(item).substr(2)
		if kind == "u" and upgrades.has(rest):
			nu[rest] = upgrades[rest]
		elif kind == "x" and int(rest) < extras.size():
			nx.append(extras[int(rest)])
	upgrades = nu
	extras = nx
	stage = 1
