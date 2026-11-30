class_name GambleFlow
extends RefCounted
## CH 1 도박 (체스판 룰렛). 하루 = 도박 → 상점 (CH 2) → 대국 (CH 3). 돈은 여기서만 번다 (13차, docs/도박_설계.md).
## (11-30 사용자 "Trust Your Gut … 도박으로 돈을 벌고, 그걸로 스테이지(스톡피쉬)를 이기는 걸 중심으로" · 결정 카드 "TV 하나 + 채널")
## 규칙 (공 · 내기 · 배당 · 기물 효과) = rules/roulette.gd. 여기는 순서 · 돈 · 연출 신호만.
## 판 = 내 기물만, 굴리기 전 자유 배치 (기물 누르고 → 칸 누르기 = 옮기기 · 바꾸기). 기계 = 함정.
## (11-30 사용자 "도박판에는 내 기물만 올려요 … 스톡피쉬 기물 강화됨에 따라 함정 몇개")

const STEP := 0.085          # 공이 한 칸 가는 시간 (연출)
const GAP := 0.28            # 공과 공 사이 (차례로 떨어짐)

var g: Game
var round := 0               # 오늘 굴린 판 수
var stake := 1               # 고른 판돈
var bet := ""                # 고른 내기 ("" = 아직)
var bet_v := -1              # 칸 · 열 · 줄 내기의 칸
var picking := false         # 판에서 칸을 고르는 중
var balls: Array = []        # 마지막 판의 공들 (Roulette.drop)
var spin_t := -1.0           # 굴러가는 중이면 0 부터 (연출), -1 = 멈춤
var pending := {}            # 굴린 판의 결과 (연출이 끝나면 돈을 줌)
var last := {}               # 지난 판 결과 {"win", "hits", "coins", "gain", "stake"}
var day_won := 0             # 오늘 번 돈 (판돈 뺀 몫, 목표와 비교)
var streak := 0              # 연달아 맞힌 판 수
var hit_target := false      # 오늘 목표를 채웠나
var traps: Array[int] = []   # 오늘 기계가 판 함정 칸
var sel := -1                # 옮기려고 고른 내 기물 칸

func _init(game: Game) -> void:
	g = game

## 하루 시작: 밑천을 받고 CH 1 로. fresh = false 면 (이어 하기) 밑천 없이
func begin(fresh: bool = true) -> void:
	var rs := g.run
	g.board = Roulette.board_of(rs)
	g.last_move = ""
	g.selected = -1
	g.inspect = -1
	g.targets.clear()
	round = 0
	bet = ""
	bet_v = -1
	picking = false
	balls = []
	spin_t = -1.0
	pending = {}
	last = {}
	day_won = 0
	streak = 0
	hit_target = false
	sel = -1
	traps = Roulette.place_traps(rs, g.board, Roulette.trap_count(rs))
	# 첫날은 부적이 바로 보이게 (13차: 부적 = 룰렛 메멘토)
	if rs.games <= 1 and rs.offers.is_empty() and rs.charms.is_empty() and rs.bought == 0:
		rs.roll_offers()
	if fresh:
		var cash := Roulette.day_cash(rs)
		rs.add(cash)
		g.fx.emit("pop", {"sq": -1, "text": "%s +%d" % [T.s("day_cash"), cash], "delay": 0.4})
		g.fx.emit("sfx", {"k": "coin", "delay": 0.5})
	stake = _fit_stake(stake)
	g.go_state(Game.St.GAMBLE)
	g.say("gamble")
	g.fx.emit("channel", {"ch": 1})
	g.menu.save_run("gamble")

func rounds() -> int:
	return Roulette.rounds(g.run)

func spinning() -> bool:
	return spin_t >= 0.0

## 판돈: 가진 돈보다 크면 줄임 (돈이 없으면 0 = 기물 돈만 노림)
func _fit_stake(s: int) -> int:
	var c := g.run.coins
	if c < s:
		var best := 0
		for v in Roulette.stakes():
			if v <= c:
				best = v
		return best
	return s

func can_roll() -> bool:
	if spinning() or round >= rounds() or bet == "" or picking:
		return false
	if Roulette.needs_sq(bet) and bet_v < 0:
		return false
	return g.run.coins >= stake

func press(id: String) -> void:
	if id.begins_with("gstake:"):
		stake = _fit_stake(int(id.substr(7)))
	elif id.begins_with("gbet:"):
		if spinning():
			return
		bet = id.substr(5)
		picking = Roulette.needs_sq(bet)
		if not picking:
			bet_v = -1
	elif id == "groll":
		roll()
	elif id == "continue":
		if spinning():
			finish()
		g.shop.open()

## 판에서 칸을 누름 (칸 · 열 · 줄 내기)
func click(i: int) -> void:
	if i < 0:
		return
	if picking:
		bet_v = i
		picking = false
		g.fx.emit("sfx", {"k": "click"})
		return
	if spinning():
		return
	var b := g.board
	if sel < 0:
		if b.sq[i] != "":
			sel = i
			balls = []
			g.fx.emit("sfx", {"k": "click"})
		return
	if i != sel and not i in traps:
		# 옮기기 (빈 칸) · 바꾸기 (내 기물)
		var p := b.sq[i]
		b.sq[i] = b.sq[sel]
		b.sq[sel] = p
		g.fx.emit("sfx", {"k": "click"})
	sel = -1

func back() -> bool:
	if sel >= 0:
		sel = -1
		return true
	if picking:
		picking = false
		if bet_v < 0:
			bet = ""
		return true
	return false

## 굴리기: 판돈을 내고 공을 떨어뜨림 (돈은 연출이 끝나면)
func roll() -> void:
	if not can_roll():
		return
	var rs := g.run
	rs.coins -= stake
	sel = -1
	var used := {}
	balls = []
	for k in Roulette.balls(rs):
		balls.append(Roulette.drop(rs, g.board, used, traps))
	pending = Roulette.settle(rs, bet, bet_v, stake, balls)
	pending["stake"] = stake
	spin_t = 0.0
	round += 1
	g.fx.emit("sfx", {"k": "static"})
	g.fx.emit("lever", {})

## 연출 시간 (모든 공이 멈출 때까지)
func spin_len() -> float:
	var t := 0.0
	for k in balls.size():
		t = maxf(t, GAP * k + STEP * ((balls[k]["path"] as Array).size() + 1))
	return t + 0.3

func tick(dt: float) -> void:
	if spinning():
		spin_t += dt
		if spin_t >= spin_len():
			finish()

## 돈 주기: 내기 + 기물 돈 + 연승 · 쿠션 · 목표 부적
func finish() -> void:
	if not spinning():
		return
	spin_t = -1.0
	var rs := g.run
	var win := int(pending.get("win", 0))
	var st := int(pending.get("stake", 0))
	var coins := 0
	for b in balls:
		coins += int(b["coins"])
		for e in b["ev"]:
			match str(e[1]):
				"coin": g.fx.emit("pop", {"sq": e[0], "text": "+%d" % int(e[2])})
				"trap": g.fx.emit("pop", {"sq": e[0], "text": T.s("g_trap")})
				"antidote": g.fx.emit("pop", {"sq": e[0], "text": Charms.name_of("antidote", T.lang)})
	var extra := 0
	if win > 0:
		streak += 1
		var sb := Charms.total(rs, "streak") * streak
		if sb > 0:
			extra += sb
			g.fx.emit("charm", {"hits": Charms.slots_of(rs, "streak"), "labels": ["+%d" % sb]})
		g.fx.emit("sfx", {"k": "win"})
		g.fx.emit("glow", {"amt": 1.0})
		g.fx.emit("shake", {"amt": 6.0})
	else:
		streak = 0
		var cu := st * Charms.total(rs, "cushion") / 100
		if cu > 0:
			extra += cu
			g.fx.emit("charm", {"hits": Charms.slots_of(rs, "cushion"), "labels": ["+%d" % cu]})
		g.fx.emit("sfx", {"k": "lose"})
	var gain := win + coins + extra
	rs.add(gain)
	day_won += gain - st
	last = {"win": win, "hits": int(pending.get("hits", 0)), "coins": coins + extra, "gain": gain, "stake": st}
	pending = {}
	if gain > 0:
		g.fx.emit("pop", {"sq": -1, "text": "+%d" % gain, "delay": 0.2})
		g.fx.emit("sfx", {"k": "coin", "delay": 0.3})
	if logging_on():
		g.ev_log.append({"k": "spin", "bet": bet, "stake": st, "gain": gain})
	# 오늘 목표
	if not hit_target and day_won >= Roulette.target(rs):
		hit_target = true
		rs.free_charm = true
		var gb := Charms.total(rs, "goal")
		if gb > 0:
			rs.add(gb)
			g.fx.emit("charm", {"hits": Charms.slots_of(rs, "goal"), "labels": ["+%d" % gb]})
		g.fx.emit("pop", {"sq": -1, "text": T.s("g_target_hit"), "delay": 0.8})
		g.fx.emit("glow", {"amt": 1.0})
	stake = _fit_stake(stake)
	g.menu.save_run("gamble")

func logging_on() -> bool:
	return g.logging

## 공 k 가 지금 있는 자리 (화면 좌표는 GambleView): [칸 번호 (−1 = 판 위), 0..1 사이 보간, 끝났나]
func ball_at(k: int) -> Array:
	var path: Array = balls[k]["path"]
	if not spinning():
		return [path.size() - 1, 1.0, true]
	var t := spin_t - GAP * k
	if t < 0.0:
		return [-2, 0.0, false]
	var step := t / STEP
	var i := int(step)
	if i >= path.size():
		return [path.size() - 1, 1.0, true]
	return [i, step - i, false]
