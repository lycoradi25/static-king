class_name RunState
extends RefCounted
## 한 사람의 도전 상태: 내 군대 · 돈 · 단계. 화면은 여기에 묻고 명령만 보낸다.
## 킹 하나로 시작 → 판마다 기물을 하나 공짜로 고름 + 상점에서 기물 · 업그레이드를 삼 (11-29 사용자
## "처음에는 킹 하나만 있다, 점차 기물들을 모아나가는 거고. 모으는 것과 별개로 특정 기물을 업그레이드할 기회도").
## 상대 배치는 회차마다 다름 (11-29 사용자 "매 회차 달라지게"). 마지막 단계만 처음 배치 그대로.
## 결정적: 난수는 시드 받은 RNG 하나 (시험 · 봇에서 같은 결과).

const STAGES := "res://data/stages.cfg"
const TREE := "res://data/tree.cfg"
const ARMY_MAX := 15
const RANK1 := ["d1", "c1", "f1", "b1", "g1", "a1", "h1"]
const RANK2 := ["e2", "d2", "f2", "c2", "g2", "b2", "h2", "a2"]
## 혼자서 메이트를 걸 수 있는 기물 (첫 기물 고르기에서 씀)
const MATERS := ["r", "q", "a", "c", "h", "g", "w"]

var coins := 0
var army: Array[String] = []       # 내 기물 글자 (킹 빼고), 얻은 순서
var stage := 1
var best := 0                      # 가장 멀리 깬 단계
var attempt := 0                   # 몇 번째 회차 (지면 +1 → 상대 배치가 바뀜)
var rng := RandomNumberGenerator.new()
var _seed := 1
var _black := {}                   # 단계 → 흑 배치 (이번 회차)
var _stages := ConfigFile.new()
var _tree := ConfigFile.new()

func _init(seed_value: int = 1) -> void:
	_seed = seed_value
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

# ---------- 판 ----------
## 이 단계 시작 판: 흑 = 이번 회차 배치, 백 = 킹 e1 + 내 군대
func stage_fen(s: int) -> String:
	var b := Board.from_fen(black_fen(s))
	b.sq[Board.name_to_sq("e1")] = "K"
	var r1: Array = RANK1.duplicate()
	var r2: Array = RANK2.duplicate()
	for p in army:
		var spot := ""
		if p == "p":
			spot = r2.pop_front() if not r2.is_empty() else ""
		else:
			spot = r1.pop_front() if not r1.is_empty() else (r2.pop_front() if not r2.is_empty() else "")
		if spot != "":
			b.sq[Board.name_to_sq(spot)] = p.to_upper()
	b.castle = "kq" if s == stage_count() else ""
	b._fix_castle()
	return b.to_fen()

## 흑 배치 (회차마다 다름, 같은 회차 안에서는 같음)
func black_fen(s: int) -> String:
	if not _black.has(s):
		_black[s] = _make_black(s)
	return _black[s]

func _make_black(s: int) -> String:
	var fixed := str(stage_value(s, "fen", ""))
	if fixed != "":
		return fixed
	var g := RandomNumberGenerator.new()
	g.seed = hash([_seed, attempt, s])
	var alts := str(stage_value(s, "armies", "pp")).split("|", false)
	var set := alts[g.randi_range(0, alts.size() - 1)]
	var b := Board.from_fen("8/8/8/8/8/8/8/8 w - - 0 1")
	var kf := g.randi_range(1, 6)                        # 킹 = b ~ g 줄 (긴 대각선에 안 걸림)
	b.sq[kf + 56] = "k"
	var pawns := set.count("p")
	var files: Array = []
	if pawns > 0:
		files.append(kf)                                 # 킹 앞 폰 = 내 룩 · 퀸이 바로 체크 못 함
	var rest: Array = range(8).filter(func(f: int) -> bool: return f != kf)
	_shuffle(rest, g)
	files.append_array(rest.slice(0, pawns - files.size()))
	for f in files:
		var r := 6 if g.randf() < 0.75 or f == kf else 5   # 대부분 7줄, 가끔 6줄
		b.sq[f + r * 8] = "p"
	var spots: Array = range(56, 64).filter(func(i: int) -> bool: return b.sq[i] == "")
	_shuffle(spots, g)
	var back: Array = range(48, 56).filter(func(i: int) -> bool: return b.sq[i] == "" and b.sq[i - 8] == "")
	_shuffle(back, g)
	spots.append_array(back)
	for ch in set:
		if ch != "p" and not spots.is_empty():
			b.sq[spots.pop_front()] = ch
	return b.to_fen()

static func _shuffle(a: Array, g: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := g.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t

# ---------- 공짜로 고르기 ----------
func has_mater() -> bool:
	for p in army:
		if p in MATERS:
			return true
	return false

## 고를 기물 3개 (글자 묶음, "pp" = 폰 2개). 메이트할 기물이 없으면 첫 기물 목록
func pick_offers() -> Array[String]:
	var out: Array[String] = []
	if not has_mater():
		for x in str(_tree.get_value("run", "start_pick", "r,q,c")).split(","):
			out.append(x)
		return out
	var pool: Array[String] = []
	for id in piece_ids():
		for w in int(_tree.get_value(id, "weight", 1)):
			pool.append(str(_tree.get_value(id, "piece")))
	var n := int(_tree.get_value("run", "pick_count", 3))
	while out.size() < n and not pool.is_empty():
		var x: String = pool[rng.randi_range(0, pool.size() - 1)]
		if not x in out:
			out.append(x)
		pool = pool.filter(func(y: String) -> bool: return y != x)
	return out

func take(letters: String) -> void:
	for ch in letters:
		if army.size() < ARMY_MAX:
			army.append(ch)

# ---------- 상점 ----------
func piece_ids() -> Array[String]:
	var out: Array[String] = []
	for id in _tree.get_sections():
		if _tree.has_section_key(id, "piece"):
			out.append(id)
	return out

## 업그레이드: 그 기물을 가지고 있을 때만
func upgrade_ids() -> Array[String]:
	var out: Array[String] = []
	for id in _tree.get_sections():
		if _tree.has_section_key(id, "from") and str(_tree.get_value(id, "from")) in army:
			out.append(id)
	return out

## 상점 = 기물 N 개 + 업그레이드 M 개 (업그레이드가 없으면 기물로 채움)
func roll_offers() -> Array[String]:
	var out: Array[String] = []
	var ups := upgrade_ids()
	var m := int(_tree.get_value("run", "shop_upgrades", 1))
	while out.size() < m and not ups.is_empty():
		out.append(ups.pop_at(rng.randi_range(0, ups.size() - 1)))
	var pcs := piece_ids()
	var n := int(_tree.get_value("run", "shop_pieces", 2)) + m - out.size()
	var pieces: Array[String] = []
	while pieces.size() < n and not pcs.is_empty():
		pieces.append(pcs.pop_at(rng.randi_range(0, pcs.size() - 1)))
	return pieces + out

func price(id: String) -> int:
	return int(_tree.get_value(id, "price", 0))

func reroll_price() -> int:
	return int(_tree.get_value("run", "reroll", 1))

func is_piece(id: String) -> bool:
	return _tree.has_section_key(id, "piece")

## 물건이 만드는 기물 글자 (화면 · 설명용)
func item_letter(id: String) -> String:
	if is_piece(id):
		return str(_tree.get_value(id, "piece")).substr(0, 1)
	return str(_tree.get_value(id, "to"))

func item_count(id: String) -> int:
	return str(_tree.get_value(id, "piece")).length() if is_piece(id) else 1

func item_from(id: String) -> String:
	return "" if is_piece(id) else str(_tree.get_value(id, "from"))

func can_buy(id: String) -> bool:
	if coins < price(id):
		return false
	if is_piece(id):
		return army.size() < ARMY_MAX
	return item_from(id) in army

func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	coins -= price(id)
	if is_piece(id):
		take(str(_tree.get_value(id, "piece")))
	else:
		army[army.find(item_from(id))] = item_letter(id)
	return true

# ---------- 돈 · 단계 ----------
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

## 가진 것 = 군대 칸 번호 ("a:0", "a:1" …)
func owned() -> Array[String]:
	var out: Array[String] = []
	for i in army.size():
		out.append("a:%d" % i)
	return out

func owned_letter(item: String) -> String:
	return army[int(item.substr(2))]

## 지면: 고른 것만 남기고 1단계부터, 상대 배치도 새로
func lose(keep: Array) -> void:
	var na: Array[String] = []
	for item in keep.slice(0, keep_slots()):
		var i := int(str(item).substr(2))
		if i < army.size():
			na.append(army[i])
	army = na
	stage = 1
	attempt += 1
	_black.clear()
