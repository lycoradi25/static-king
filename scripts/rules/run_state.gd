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
## 하드 모드 (한 번 이긴 뒤 열림, 11-29 사용자 "스톡피쉬 한 번 이기는 것 까지를 엔딩으로, 그 다음 하드 모드"):
## 기계 기물도 enemy_every 판 질 때마다 하나씩 강화 (2단계 걸음까지, 능력 괴물은 안 됨). 다음 강화는 미리 정해 두고 보여 줌.
var hard := false
var enemy := {}                    # 칸 → 기계 기물 이름 (소문자, 킹 빼고)
var enemy_next := {}               # {"sq": 칸, "id": 업그레이드 id, "in": 남은 판 수}
var enemy_last: Array = []         # 방금 강화한 것 [칸, 전 이름, 새 이름] (소개 화면용)
var charms: Array[String] = []     # 부적 칸 (왼쪽부터, data/charms.cfg)
var offers: Array[String] = []     # 이번 상점에 나온 부적
var stacks := {}                   # 쌓이는 부적의 수 (패배의 기억 · 희생의 제단)
var slots := 3                     # 부적 칸 (사서 늘림)
var rerolls := 0                   # 이번 상점에서 다시 뽑은 횟수 (값이 오름)
var mods := {}                     # 가게에서 산 것 (다음 판에 한 번): 전압 · 선수 두 번 · 되감기 · 보험 · 판돈 · 퓨즈 · 뇌물 (data/store.cfg)
var stock := 0                     # 기계 주식 수
var debt := 0                      # 빚 (판마다 갚음)
var debt_miss := 0                 # 못 갚은 판 수 (쌓이면 기계가 강화)
var mercs := 0                     # 용병 수 (3번째 줄 폰)
var tonight_now: Array = []         # 이번 판 777 보너스 기물 (Tonight, 저장 안 함 · 판마다 새로)
var cards := {}                    # 사 둔 카드 수 (잡음 · 얼리기 · 매수, 판 중에 한 번씩)
var free_charm := false            # 오늘 목표를 채움 → 상점 부적 하나 공짜 (13차)
var rng := RandomNumberGenerator.new()
var _tree := ConfigFile.new()

func _init(seed_value: int = 1) -> void:
	rng.seed = seed_value
	_tree.load(TREE)
	coins = int(_tree.get_value("run", "start_coins", 0))
	slots = int(_tree.get_value("run", "charm_slots", 3))
	var b := Board.from_fen(START)
	for i in 64:
		var p := b.sq[i]
		if p != "" and Board.is_white(p) and p != "K":
			army[i] = p.to_lower()
		elif p != "" and not Board.is_white(p) and p != "k":
			enemy[i] = p

func cfg(key: String, def: Variant = 0) -> Variant:
	return _tree.get_value("run", key, def)

## 이번 판 시작: 흑 = 처음 배치, 백 = 킹 + 내 군대 (희생한 칸은 빔). mods = 이번 판 가게 효과 (뇌물 · 퓨즈 빼기)
func start_fen(m: Dictionary = {}) -> String:
	var b := Board.from_fen(START)
	for i in 64:
		if b.sq[i] != "" and b.sq[i] != "K" and b.sq[i] != "k":
			b.sq[i] = ""
	for i in army:
		b.sq[i] = str(army[i]).to_upper()
	var en := Store.enemy_today(self, m)
	for i in en:
		b.sq[i] = str(en[i])
	Tonight.apply(b, m.get("tonight", []))
	b._fix_castle()
	return b.to_fen()

# ---------- 하드 모드: 기계 강화 ----------
## head_start = 기계가 미리 받는 강화 수 (보통 모드 군대를 이어서 갈 때, 11-30)
func set_hard(head_start: int = 0) -> void:
	hard = true
	_plan_enemy()
	for k in head_start:
		if enemy_next.is_empty():
			break
		enemy_next["in"] = 1
		_enemy_step()

## 다음 기계 강화를 미리 정함 (시드 RNG → 같은 시드 = 같은 순서)
func _plan_enemy() -> void:
	var cands: Array = []
	var keys := enemy.keys()
	keys.sort()
	for i in keys:
		for id in next_of(enemy[i]):
			if Pieces.tier(item_letter(id)) <= 2 and not checks_at_start(i, item_letter(id), false):
				cands.append([i, id])
	if cands.is_empty():
		enemy_next = {}
		return
	var c: Array = cands[rng.randi_range(0, cands.size() - 1)]
	enemy_next = {"sq": c[0], "id": c[1], "in": int(cfg("enemy_every", 2))}

func _enemy_step() -> void:
	enemy_last = []
	if not hard or enemy_next.is_empty():
		return
	enemy_next["in"] = int(enemy_next["in"]) - 1
	if int(enemy_next["in"]) > 0:
		return
	var i: int = enemy_next["sq"]
	var to := item_letter(enemy_next["id"])
	enemy_last = [i, enemy[i], to]
	enemy[i] = to
	_plan_enemy()

## 이 기물까지 가는 길 (처음 기물부터): ["p", "lance"]. 못 찾으면 [code]
func path_to(code: String) -> Array:
	for base in ["p", "n", "b", "r", "q"]:
		var pth := _find(base, code, [base])
		if not pth.is_empty():
			return pth
	return [code]

func _find(cur: String, goal: String, path: Array) -> Array:
	if cur == goal:
		return path
	if path.size() > 6:
		return []
	for id in next_of(cur):
		var to := item_letter(id)
		var r := _find(to, goal, path + [to])
		if not r.is_empty():
			return r
	return []

## 이 기물에서 바로 갈 수 있는 기물들 (업그레이드 + 이 기물이 중심인 합체): [[이름, id], …]
func children(code: String) -> Array:
	var out: Array = []
	for id in next_of(code):
		out.append([item_letter(id), id])
	for id in fusions_for(code):
		out.append([item_letter(id), id])
	return out

## 군대에 이 기물이 몇 개 (except 칸 빼고)
func count_of(code: String, except: int = -1) -> int:
	var n := 0
	for i in army:
		if i != except and army[i] == code:
			n += 1
	return n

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
## 부적 깎기 (쿠폰 · 용광로) 까지
func price(id: String) -> int:
	var base := float(_tree.get_value(id, "price", 0))
	var p := base * pow(float(cfg("price_growth", 1.3)), bought)
	return maxi(1, int(round(p)))

func item_letter(id: String) -> String:
	return str(_tree.get_value(id, "to", ""))

func item_from(id: String) -> String:
	return str(_tree.get_value(id, "from", ""))

func can_buy(id: String, i: int) -> bool:
	return army.has(i) and army[i] == item_from(id) and coins >= price(id) and not checks_at_start(i, item_letter(id))

## 이 칸에 이 기물을 두면 판 처음부터 상대 킹을 노리나 (예: e2 대포 → e7 폰 너머 e8 킹 = 첫 수에 메이트).
## 그런 업그레이드 · 합체 · 기계 강화는 막음 (11-30 봇 시뮬레이션에서 찾음). white = 내 기물이면 true
func checks_at_start(i: int, code: String, white: bool = true, removed: Array = []) -> bool:
	var b := Board.from_fen(start_fen())
	for j in removed:
		b.sq[j] = ""
	b.sq[i] = code.to_upper() if white else code.to_lower()
	var k := b.king_sq(not white)
	return k >= 0 and b.attacked(k, white)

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

## 이 큰 괴물을 만드는 합체 id ("" = 없음)
func fusion_of(code: String) -> String:
	for id in _tree.get_sections():
		if id.begins_with("fuse_") and item_letter(id) == code:
			return id
	return ""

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
		and picks.size() == mats(id).size() and coins >= price(id) and not checks_at_start(core_sq, item_letter(id), true, picks)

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
	_enemy_step()
	roll_offers()

# ---------- 부적 ----------
## 상점에 부적을 새로 늘어놓음 (두 번째 상점부터, 가진 것 · 하드 전용 빼고). 희귀도마다 나올 무게 = [run] rarity_*
func roll_offers() -> void:
	offers.clear()
	rerolls = 0
	if games < int(cfg("charm_from_game", 3)):
		return
	_fill_offers()

func _fill_offers() -> void:
	offers.clear()
	var pool: Array[String] = []
	for id in Charms.all():
		if not id in charms and (hard or not bool(Charms.val(id, "hard_only", false))):
			pool.append(id)
	for k in mini(int(cfg("charm_offers", 3)), pool.size()):
		var total := 0
		for id in pool:
			total += int(cfg("rarity_" + Charms.rarity(id), 10))
		var pick := rng.randi_range(1, maxi(1, total))
		var at := 0
		for j in pool.size():
			pick -= int(cfg("rarity_" + Charms.rarity(pool[j]), 10))
			if pick <= 0:
				at = j
				break
		offers.append(pool.pop_at(at))

## 다시 뽑기: 값 = reroll_price + 이번 상점에서 뽑은 횟수
func reroll_price() -> int:
	return int(cfg("reroll_price", 2)) + rerolls

func reroll() -> bool:
	if offers.is_empty() and games < int(cfg("charm_from_game", 3)):
		return false
	if coins < reroll_price():
		return false
	coins -= reroll_price()
	rerolls += 1
	_fill_offers()
	return true

## 부적 칸 늘리기 (charm_slots_max 까지)
func slot_price() -> int:
	return int(round(float(cfg("slot_price", 12)) * pow(float(cfg("price_growth", 1.3)), slots - int(cfg("charm_slots", 3)))))

func can_buy_slot() -> bool:
	return slots < int(cfg("charm_slots_max", 8)) and coins >= slot_price()

func buy_slot() -> bool:
	if not can_buy_slot():
		return false
	coins -= slot_price()
	slots += 1
	return true

func charm_price(id: String) -> int:
	if free_charm:
		return 0
	var base := float(Charms.val(id, "price", 5))
	return int(round(base * pow(float(cfg("price_growth", 1.3)), bought)))

func can_buy_charm(id: String) -> bool:
	return id in offers and charms.size() < slots and coins >= charm_price(id)

func buy_charm(id: String) -> bool:
	if not can_buy_charm(id):
		return false
	coins -= charm_price(id)
	free_charm = false
	charms.append(id)
	offers.erase(id)
	bought += 1
	# 악마의 계약: 사는 순간 기계 기물 하나가 강화
	if id == "devil":
		enemy_upgrade_now()
	return true

## 팔기 = 처음 값의 절반을 돌려받고 칸을 비움. 돌려줌 = 받은 돈 (못 팔면 -1)
func sell_charm(idx: int) -> int:
	if idx < 0 or idx >= charms.size() or not Charms.can_sell(charms[idx]):
		return -1
	var back := int(Charms.val(charms[idx], "price", 5)) / 2
	coins += back
	stacks.erase(charms[idx])
	charms.remove_at(idx)
	return back

## 지금 바로 기계 기물 하나 강화 (악마의 계약). 하드 모드 예고와 겹치지 않는 칸
func enemy_upgrade_now() -> void:
	var cands: Array = []
	var keys := enemy.keys()
	keys.sort()
	for i in keys:
		if not enemy_next.is_empty() and int(enemy_next["sq"]) == i:
			continue
		for id in next_of(enemy[i]):
			if Pieces.tier(item_letter(id)) <= 2 and not checks_at_start(i, item_letter(id), false):
				cands.append([i, id])
	if cands.is_empty():
		return
	var c: Array = cands[rng.randi_range(0, cands.size() - 1)]
	enemy_last = [c[0], enemy[c[0]], item_letter(c[1])]
	enemy[c[0]] = item_letter(c[1])

## 부적 자리 바꾸기 (금 테는 바로 다음 칸 부적을 키움)
func move_charm(idx: int, d: int) -> void:
	var j := idx + d
	if idx < 0 or j < 0 or idx >= charms.size() or j >= charms.size():
		return
	var t := charms[idx]
	charms[idx] = charms[j]
	charms[j] = t

# ---------- 저장 · 되돌리기 ----------
## 지금 상태 (되돌리기 · 하드 모드로 넘기기)
func snapshot() -> Dictionary:
	return {"coins": coins, "army": army.duplicate(), "bought": bought, "charms": charms.duplicate(), "offers": offers.duplicate(),
		"games": games, "hard": hard, "enemy": enemy.duplicate(), "enemy_next": enemy_next.duplicate(), "rng": rng.state,
		"stacks": stacks.duplicate(), "slots": slots, "rerolls": rerolls, "enemy_last": enemy_last.duplicate(),
		"mods": mods.duplicate(), "stock": stock, "debt": debt, "debt_miss": debt_miss, "mercs": mercs,
		"cards": cards.duplicate(), "free_charm": free_charm}

func restore(d: Dictionary) -> void:
	coins = int(d.get("coins", coins))
	army = {}
	var a: Dictionary = d.get("army", {})
	for k in a:
		army[int(k)] = str(a[k])
	bought = int(d.get("bought", bought))
	free_charm = bool(d.get("free_charm", false))
	charms.assign(d.get("charms", []))
	offers.assign(d.get("offers", []))
	games = int(d.get("games", games))
	hard = bool(d.get("hard", hard))
	if d.has("enemy"):
		enemy = {}
		var e: Dictionary = d["enemy"]
		for k in e:
			enemy[int(k)] = str(e[k])
	enemy_next = (d.get("enemy_next", enemy_next) as Dictionary).duplicate()
	if d.has("rng"):
		rng.state = int(d["rng"])
	stacks = (d.get("stacks", stacks) as Dictionary).duplicate()
	slots = int(d.get("slots", slots))
	rerolls = int(d.get("rerolls", rerolls))
	enemy_last = (d.get("enemy_last", enemy_last) as Array).duplicate()
	mods = (d.get("mods", mods) as Dictionary).duplicate()
	stock = int(d.get("stock", stock))
	debt = int(d.get("debt", debt))
	debt_miss = int(d.get("debt_miss", debt_miss))
	mercs = int(d.get("mercs", mercs))
	cards = (d.get("cards", cards) as Dictionary).duplicate()

## 이번 판에 나올 수 있는 백 기물 이름 (엔진 설정용): 군대 + 판 중에 바뀌는 것 (영웅 → 아마존)
func engine_codes() -> Array:
	var out: Array = []
	for i in army:
		if not army[i] in out:
			out.append(army[i])
	for e in tonight_now:
		if not str(e["code"]) in out:
			out.append(str(e["code"]))
	if "hero" in out and not "amazon" in out:
		out.append("amazon")
	for i in enemy:
		if not enemy[i] in out:
			out.append(enemy[i])
	return out
