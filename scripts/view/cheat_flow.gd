class_name CheatFlow
extends RefCounted
## 판 중 사기: 돈 내는 무르기 · 묻기 + 돈 기계에서 사 둔 카드 (잡음 · 얼리기 · 매수) + 되감기 테이프.
## (11-30 사용자 "이 화면은 체스 기물 사고 강화+수 무르기 등 간단한 조작 정도만 하고 돈 관련은 다른 텝에")
## (11-30 사용자 "상대 스톡피쉬가 업그레이드 기물을 너무 잘써 … 플레이어가 돈으로 사기를 칠 수 있는 요소를 더 만들자")
## 값은 Store.cheat_price (한 판 안에서 쓸 때마다 오름). 쓴 돈은 money.spent (위조지폐) · 관객 +1.

var g: Game
var uses := {}               # 이번 판에 쓴 횟수 (값이 오름)
var hist: Array = []         # 내 수 직전 상태들 (무르기 · 되감기)
var hint := ""               # 묻기 답 ("?" = 묻는 중 · "-" = 모름 · 그 밖 = 수)
var aim := ""                # 적 기물을 고르는 중인 사기 (얼리기 · 매수 · 예언)
var jam := false             # 다음 기계 수 = 아무 수
var call_sq := -1            # 예언한 기계 기물 칸
var call_paid := 0

func _init(game: Game) -> void:
	g = game

func reset() -> void:
	uses.clear()
	hist.clear()
	hint = ""
	aim = ""
	jam = false
	call_sq = -1

## 사기가 열렸나 (두 번째 판부터)
func open() -> bool:
	return g.run.games >= 2

func price(id: String, value: int = 0) -> int:
	return Store.cheat_price(g.run, id, int(uses.get(id, 0)), value)

## 버튼을 누를 수 있나
func can(id: String) -> bool:
	if not open() or g.state != Game.St.PLAY:
		return false
	if id != "ask" and not g.bonus.is_empty():
		return false
	match id:
		"undo": return not hist.is_empty() and int(hist.back()["coins"]) >= price(id)
		"ask": return hint == "" and g.engine.available() and g.run.coins >= price(id)
		"jam": return not jam and has_card(id)
	return has_card(id)

## 카드 (돈 기계에서 사 둠): 종류마다 한 판에 한 번
func has_card(id: String) -> bool:
	return int(g.run.cards.get(id, 0)) > 0 and int(uses.get(id, 0)) == 0

func _use_card(id: String) -> void:
	g.run.cards[id] = int(g.run.cards[id]) - 1
	if int(g.run.cards[id]) <= 0:
		g.run.cards.erase(id)
	uses[id] = 1
	g.money.viewers += 1
	g.fx.emit("sfx", {"k": "click"})

func press(id: String) -> void:
	if aim == id:
		aim = ""
		return
	if not can(id):
		return
	if Store.aims(id):
		aim = id
		return
	match id:
		"jam":
			_use_card(id)
			jam = true
			g.fx.emit("static", {"amt": 1.0})
			g.fx.emit("shake", {"amt": 8.0})
			g.fx.emit("pop", {"sq": -1, "text": T.s("jam_done")})
		"undo":
			var p := price(id)
			_restore(hist.pop_back())
			_pay(id, 0, p)
			g.fx.emit("static", {"amt": 0.6})
			g.fx.emit("pop", {"sq": -1, "text": T.s("undo_done")})
		"ask":
			_pay(id)
			hint = "?"
			var ms: Array = []
			for i in 64:
				if g.board.sq[i] != "" and Board.is_white(g.board.sq[i]):
					ms.append_array(g.powers.my_moves(i))
			g.ask("hint", g.board.to_engine_fen(), ms, 500)

## 적 기물을 눌렀음 (얼리기 · 매수 · 예언)
func aim_click(i: int) -> void:
	var p := g.board.sq[i]
	var id := aim
	aim = ""
	if p == "" or Board.is_white(p) or p == "k":
		return
	match id:
		"freeze":
			_use_card(id)
			Monsters._freeze(g.board, i)
			g.fx.emit("pop", {"sq": i, "text": T.s("freeze_done")})
			g.fx.emit("glow", {"amt": 0.5})
		"bribe":
			if Pieces.value(p) > int(Store.rule("bribe_max_value", 5)):
				g.fx.emit("pop", {"sq": i, "text": T.s("too_big")})
				return
			_use_card(id)
			g.board.sq[i] = p.to_upper()
			var m: Dictionary = g.board.meta.get(i, {})
			m["turncoat"] = true
			g.board.meta[i] = m
			g.fx.emit("pop", {"sq": i, "text": T.s("bribe_done")})
			g.fx.emit("shake", {"amt": 10.0})
			g.fx.emit("glow", {"amt": 0.9})
			g.say("losing")
		"prophecy":
			var pr := price(id)
			if not _pay(id):
				return
			call_sq = i
			call_paid = pr
			g.fx.emit("pop", {"sq": i, "text": "◎"})

## 돈 내기 (모자라면 false). force = 이미 정한 값
func _pay(id: String, value: int = 0, force: int = -1) -> bool:
	var p := force if force >= 0 else price(id, value)
	if g.run.coins < p:
		return false
	g.run.coins -= p
	uses[id] = int(uses.get(id, 0)) + 1
	g.money.spent += p
	g.money.viewers += 1
	g.fx.emit("sfx", {"k": "coin"})
	g.fx.emit("pop", {"sq": -1, "text": "%s -%d" % [Store.name_of(id, T.lang), p], "delay": 0.3})
	return true

## 기계가 수를 둠 (예언 맞혔나)
func on_machine_move(from: int, to: int) -> void:
	if call_sq < 0:
		return
	if from == call_sq:
		var n := call_paid * int(Store.rule("prophecy_mul", 4)) * Charms.roller_mul(g.run)
		g.money.pay(to, T.s("call_hit"), n, 0.2, Charms.slots_of(g.run, "highroller"), [])
		g.money.viewers += 1
	else:
		g.fx.emit("pop", {"sq": call_sq, "text": T.s("call_miss")})
	call_sq = -1

## 묻기 답
func on_hint(m: String) -> void:
	if hint != "?":
		return
	var ok := false
	if m.length() >= 4 and g.state == Game.St.PLAY:
		ok = m in g.powers.my_moves(Board.name_to_sq(m.substr(0, 2)))
	hint = m if ok else "-"

# ---------- 무르기 · 되감기 ----------
func push_hist() -> void:
	hist.append({"board": g.board.copy(), "coins": g.run.coins, "earned": g.earned, "banked": g.banked, "banks": g.banks,
		"caps_n": g.caps_n, "tactics": g.tactics_seen.duplicate(true), "moves": g.moves_used, "seen": g.seen.duplicate(),
		"last": g.last_move, "eval": g.eval_target, "bonus": g.bonus.duplicate(), "money": g.money.snap(), "mission": g.mission.snap(), "stacks": g.run.stacks.duplicate()})
	if hist.size() > 30:
		hist.pop_front()

func _restore(h: Dictionary) -> void:
	g.board = (h["board"] as Board).copy()
	g.run.coins = h["coins"]
	g.earned = h["earned"]
	g.banked = h["banked"]
	g.banks = h["banks"]
	g.caps_n = h["caps_n"]
	g.tactics_seen = (h["tactics"] as Dictionary).duplicate(true)
	g.moves_used = h["moves"]
	g.seen = (h["seen"] as Dictionary).duplicate()
	g.last_move = h["last"]
	g.eval_target = h["eval"]
	g.bonus = (h["bonus"] as Dictionary).duplicate()
	g.money.unsnap(h["money"])
	g.mission.unsnap(h["mission"])
	g.run.stacks = (h["stacks"] as Dictionary).duplicate()
	g.selected = -1
	g.inspect = -1
	g.targets.clear()
	g.anim = {}
	hint = ""
	aim = ""
	jam = false
	call_sq = -1
	g.go_state(Game.St.PLAY)

## 메이트 당함 → 되감기 테이프가 있으면 한 번 공짜로 무름
func try_rewind() -> bool:
	if not g.mods.has("rewind") or hist.is_empty():
		return false
	g.mods.erase("rewind")
	_restore(hist.pop_back())
	g.fx.emit("static", {"amt": 1.0})
	g.fx.emit("shake", {"amt": 14.0})
	g.fx.emit("pop", {"sq": -1, "text": T.s("rewind_done")})
	g.say("lose")
	return true
