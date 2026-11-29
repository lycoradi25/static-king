class_name RunState
extends RefCounted
## 한 사람의 도전 상태: 내 군대 (칸마다 기물) · 돈 · 도전 횟수. 화면은 여기에 묻고 명령만 보낸다.
## 매 판 처음 배치 16 대 16, 지면 상점에서 내 기물 하나씩 영구 업그레이드 (11-29 사용자
## "시작부터 16 대 16으로 시작하고 … 계속 지면서 기물 업그레이드" · "필요한 돈 점차 많이 늘려").
## 결정적: 난수는 시드 받은 RNG 하나 (시험 · 봇에서 같은 결과).

const TREE := "res://data/tree.cfg"
const START := "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

var coins := 0
var army := {}                     # 칸 번호 (0 = a1) → 글자 (소문자, 킹 빼고)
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

## 이번 판 시작: 흑 = 처음 배치, 백 = 킹 + 내 군대 (업그레이드한 글자)
func start_fen() -> String:
	var b := Board.from_fen(START)
	for i in army:
		b.sq[i] = str(army[i]).to_upper()
	b._fix_castle()
	return b.to_fen()

# ---------- 업그레이드 ----------
## 이 칸 내 기물이 갈 수 있는 업그레이드 id 들
func upgrades_for(i: int) -> Array[String]:
	var out: Array[String] = []
	if not army.has(i):
		return out
	for id in _tree.get_sections():
		if id != "run" and str(_tree.get_value(id, "from", "")) == army[i]:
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
