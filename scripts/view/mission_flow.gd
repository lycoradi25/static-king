class_name MissionFlow
extends RefCounted
## 주간 미션 (14차, 대국 내기 대신): 한 주 (5일) 에 5장 · 1장은 빨간 필수. 게시판 (뒤 벽) · TV 오른쪽 칸에 보임.
## (11-30 사용자 "미션은 매일 매일 또는 일주일 단위로 5개 정도가 주어지고 … 클로버핏처럼 그 미션 중에 상대 비숍 잡기, 상대에게 포크 걸기,
##  몇수 버티기 등이 있으면 대국에서 목표를 위해 노력하지 않을까? … 불합리한 미션 같은거는 돈을 써서 리롤이 가능한거지" · 결정 카드 "섞기")
## 성공 = 돈 + 다음 날 레버 +1 + 이번 주 릴에 ★. 빨간 필수를 못 하면 상납금 ×1.25 (💡). 규칙 = rules/weekly.gd.
## 미션 목록은 run.stacks["weekly"] 에 (이어 하기 저장).

var g: Game
var caps_game := 0           # 이번 판 잡은 수

func _init(game: Game) -> void:
	g = game

func list() -> Array:
	return g.run.stacks.get("weekly", [])

## 새 주면 5장을 새로 (아침 기계가 부름)
func new_week_if_needed() -> void:
	var rs := g.run
	var wk := Tribute.week_of(rs.games)
	if int(rs.stacks.get("week_no", 0)) == wk and rs.stacks.has("weekly"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = rs.rng.randi()
	rs.stacks["weekly"] = Weekly.roll(rng)
	rs.stacks["week_no"] = wk
	rs.stacks["wk_rerolls"] = 0
	rs.stacks["stars"] = 0

## 판 시작
func reset() -> void:
	caps_game = 0
	new_week_if_needed()

func snap() -> Dictionary:
	return {"list": list().duplicate(true), "caps": caps_game}

func unsnap(d: Dictionary) -> void:
	g.run.stacks["weekly"] = (d["list"] as Array).duplicate(true)
	caps_game = d["caps"]

func reroll_price() -> int:
	return Weekly.reroll_price(int(g.run.stacks.get("wk_rerolls", 0)))

func can_reroll(k: int) -> bool:
	var l := list()
	return k >= 0 and k < l.size() and not bool(l[k]["ok"]) and g.run.coins >= reroll_price()

## 게시판 쪽지 누르기 = 바꾸기 (돈)
func reroll(k: int) -> bool:
	if not can_reroll(k):
		return false
	g.run.coins -= reroll_price()
	g.run.stacks["wk_rerolls"] = int(g.run.stacks.get("wk_rerolls", 0)) + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = g.run.rng.randi()
	Weekly.reroll(list(), k, rng)
	g.fx.emit("sfx", {"k": "static"})
	return true

func press(id: String) -> void:
	if id.begins_with("wreroll:"):
		reroll(int(id.substr(8)))

## 사건 → 모든 장에 셈
func _ev(ev: String, v: Variant = null, sq: int = -1) -> void:
	var l := list()
	for k in l.size():
		if Weekly.count(l[k], ev, v):
			_win(k, sq)

func _win(k: int, sq: int) -> void:
	var m: Dictionary = list()[k]
	var n := Weekly.pay(m)
	var rs := g.run
	rs.add(n)
	rs.stacks["lever_bonus"] = int(rs.stacks.get("lever_bonus", 0)) + 1
	rs.stacks["stars"] = int(rs.stacks.get("stars", 0)) + 1
	g.fx.emit("pop", {"sq": sq, "text": "%s +%d" % [T.s("wk_ok"), n], "delay": 0.5})
	g.fx.emit("glow", {"amt": 1.0})
	g.fx.emit("sfx", {"k": "win", "delay": 0.3})

# ---------- 대국 사건 (game.gd · money_flow.gd 가 부름) ----------
func on_capture(to: int, cap: String, _mover: String) -> void:
	caps_game += 1
	_ev("cap", cap, to)
	_ev("cap_game", caps_game, to)

func on_tactic(kind: String, sq: int) -> void:
	_ev("tac", kind, sq)

func on_lost(_to: int, _cap: String) -> void:
	pass

func on_check(_to: int, _mover: String) -> void:
	pass

func on_my_move(_mover: String) -> void:
	_ev("survive", g.moves_used)

func on_bank() -> void:
	pass

func on_end(_white_won: bool, _reason: String) -> void:
	_ev("survive", g.moves_used)
	_ev("coins", g.run.coins)

# ---------- 기계 사건 (pinball_flow.gd 가 부름) ----------
func on_pin(ev: String, v: int = 0) -> void:
	_ev(ev, v)
	_ev("coins", g.run.coins)

## 이번 주 상납금 (빨간 필수를 못 했으면 ×1.25)
func tribute_amount() -> int:
	return int(round(Tribute.this_week(g.run.games) * Weekly.tax(list())))

## 성공 · 남음 수
func counts() -> Vector3i:
	var v := Vector3i.ZERO
	for m in list():
		if bool(m["ok"]):
			v.x += 1
		else:
			v.z += 1
	return v
