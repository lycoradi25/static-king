class_name RunState
extends RefCounted
## 한 사람의 도전 상태: 내 군대 (칸마다 기물) · 돈 · 도전 횟수. 화면은 여기에 묻고 명령만 보낸다.
## 매 판 처음 배치 16 대 16, 지면 상점에서 내 기물 하나씩 영구 업그레이드 (11-29 사용자
## "시작부터 16 대 16으로 시작하고 … 계속 지면서 기물 업그레이드" · "필요한 돈 점차 많이 늘려").
## 큰 괴물 = 합체: 중심 기물 + 재료 기물들을 희생 (11-29 사용자 "특정 기물들을 희생해서 배치").
## 결정적: 난수는 시드 받은 RNG 하나 (시험 · 봇에서 같은 결과).

const TREE := "res://data/tree.cfg"
const START := "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

var coins := 0
var army := {}                     # 칸 번호 (0 = a1) → 기물 이름 (소문자, 킹 빼고)
var games := 1                     # 몇 번째 도전
var bought := 0                    # 산 업그레이드 수 (값이 오름)
var rng := RandomNumberGenerator.new()
var _tree := ConfigFile.new()

func _init(seed_value: int = 1) -> void:
	rng.seed = seed_value
	_tree.load(TREE)
	coins = int(_tree.get_value("run", "start_coins", 0))
	var b := Board.from_fen(START)
	for i in 64:
		var p := b.sq[i]
		if p != "" and Board.is_white(p) and p != "K":
			army[i] = p.to_lower()

func cfg(key: String, def: Variant = 0) -> Variant:
	return _tree.get_value("run", key, def)

## 이번 판 시작: 흑 = 처음 배치, 백 = 킹 + 내 군대 (희생한 칸은 빔)
func start_fen() -> String:
	var b := Board.from_fen(START)
	for i in 64:
		if b.sq[i] != "" and Board.is_white(b.sq[i]) and b.sq[i] != "K":
			b.sq[i] = ""
	for i in army:
		b.sq[i] = str(army[i]).to_upper()
	b._fix_castle()
	return b.to_fen()

# ---------- 업그레이드 ----------
## 이 칸 내 기물이 갈 수 있는 업그레이드 id 들
func upgrades_for(i: int) -> Array[String]:
	if not army.has(i):
		return []
	return next_of(army[i])

## 이 기물에서 바로 갈 수 있는 업그레이드 id 들
func next_of(code: String) -> Array[String]:
	var out: Array[String] = []
	for id in _tree.get_sections():
		if not id.begins_with("fuse_") and id != "run" and str(_tree.get_value(id, "from", "")) == code:
			out.append(id)
	return out

## 값 = 처음 값 × 오름 비율^(산 수)
func price(id: String) -> int:
	var base := float(_tree.get_value(id, "price", 0))
	return int(round(base * pow(float(cfg("price_growth", 1.3)), bought)))

func item_letter(id: String) -> String:
	return str(_tree.get_value(id, "to", ""))

func item_from(id: String) -> String:
	return str(_tree.get_value(id, "from", ""))

func can_buy(id: String, i: int) -> bool:
	return army.has(i) and army[i] == item_from(id) and coins >= price(id)

func buy(id: String, i: int) -> bool:
	if not can_buy(id, i):
		return false
	coins -= price(id)
	army[i] = item_letter(id)
	bought += 1
	return true

# ---------- 합체 ----------
## 이 기물이 중심이 되는 합체 id 들
func fusions_for(code: String) -> Array[String]:
	var out: Array[String] = []
	for id in _tree.get_sections():
		if id.begins_with("fuse_") and str(_tree.get_value(id, "core", "")) == code:
			out.append(id)
	return out

## 이 기물이 재료로 들어가는 합체 id 들
func fusions_using(code: String) -> Array[String]:
	var out: Array[String] = []
	for id in _tree.get_sections():
		if id.begins_with("fuse_") and code in mats(id):
			out.append(id)
	return out

func mats(id: String) -> Array[String]:
	var out: Array[String] = []
	for m in str(_tree.get_value(id, "mats", "")).split(",", false):
		out.append(m.strip_edges())
	return out

func fuse_core(id: String) -> String:
	return str(_tree.get_value(id, "core", ""))

## 고른 재료 칸들 (picks) 로 아직 못 채운 재료 이름들
func mats_left(id: String, picks: Array) -> Array[String]:
	var need := mats(id)
	for i in picks:
		if army.has(i) and army[i] in need:
			need.erase(army[i])
	return need

## 이 칸을 재료로 고를 수 있나 (중심 칸 · 이미 고른 칸 빼고, 아직 필요한 재료)
func can_pick(id: String, core_sq: int, picks: Array, i: int) -> bool:
	return army.has(i) and i != core_sq and not i in picks and army[i] in mats_left(id, picks)

func can_fuse(id: String, core_sq: int, picks: Array) -> bool:
	return army.has(core_sq) and army[core_sq] == fuse_core(id) and mats_left(id, picks).is_empty() \
		and picks.size() == mats(id).size() and coins >= price(id)

## 합체: 중심 칸 = 큰 괴물, 재료 칸들 = 군대에서 사라짐 (영구)
func fuse(id: String, core_sq: int, picks: Array) -> bool:
	if not can_fuse(id, core_sq, picks):
		return false
	coins -= price(id)
	for i in picks:
		army.erase(i)
	army[core_sq] = item_letter(id)
	bought += 1
	return true

## 이 기물에서 갈 수 있는 갈래들 (화면의 진화 트리): [[이름, 이름, …], …] 끝은 큰 괴물 (합체) 까지
func branches(code: String) -> Array:
	var out: Array = []
	_walk_tree(code, [], out)
	return out

func _walk_tree(code: String, path: Array, out: Array) -> void:
	var nexts: Array[String] = []
	for id in next_of(code):
		nexts.append(item_letter(id))
	for id in fusions_for(code):
		nexts.append(item_letter(id))
	if nexts.is_empty() or path.size() >= 5:
		if not path.is_empty():
			out.append(path)
		return
	for n in nexts:
		_walk_tree(n, path + [n], out)

# ---------- 돈 ----------
func on_capture(letter: String) -> int:
	var v := Pieces.value(letter)
	coins += v
	return v

func add(n: int) -> int:
	coins += n
	return n

## 지면: 산 것은 그대로, 다음 도전
func lose() -> void:
	games += 1

## 이번 판에 나올 수 있는 백 기물 이름 (엔진 설정용): 군대 + 판 중에 바뀌는 것 (영웅 → 아마존)
func engine_codes() -> Array:
	var out: Array = []
	for i in army:
		if not army[i] in out:
			out.append(army[i])
	if "hero" in out and not "amazon" in out:
		out.append("amazon")
	return out
