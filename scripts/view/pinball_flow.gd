class_name PinballFlow
extends RefCounted
## 아침 = 오른쪽 기계 (14차, docs/핀볼_설계.md): 레버 (777) → 나온 내 기물을 핀볼판에 직접 놓음 → 공 떨어뜨리기 (돈).
## 하루 = 기계 (여기) → 상점 → 대국. 규칙 = rules/pinball.gd · rules/slot.gd. 여기는 순서 · 돈 · 연출 신호만.
## (11-30 사용자 "플레이어 기물은 직접 드래그나 클릭 두번으로 배치" · "장애물은 막기만 … 랜덤배치")
## Game 은 예전 이름 그대로 g.gamble 로 부름 (St.GAMBLE = 기계 시간).

const REEL_T := 1.3          # 릴이 다 멈추는 시간 (연출)

var g: Game
var pb: Pinball
var rng := RandomNumberGenerator.new()
var syms: Array = []
var reels: Array = []        # 마지막 당긴 그림 3개
var judge := {}              # 마지막 맞춤 판정
var reel_t := 9.0            # 당긴 뒤 시간 (연출)
var pulls := 0               # 오늘 당긴 수
var free_left := 0           # 넣은 티켓 (0 · 1): 레버 하나에 티켓 하나 (12-01 사용자 "레버 내리기 전에 핀볼 티켓 넣는거")
var paid := 0                # 오늘 돈 내고 당긴 수
var tray: Array = []         # 손에 든 기물 [{"code", "gold"}] (아직 판에 안 놓음)
var sel_tray := -1           # 고른 손 기물
var sel_sq := -1             # 옮기려고 고른 판 위 기물
var tix_wait: Array = []      # 아직 기계에 안 넣은 레버 티켓 (갈래) = 받침대 위
var balls_wait: Array = []    # 아직 통에 안 부은 쇠공 (아침 처음에 저절로 부음)
var _pour_t := 0.0
var payout := 0               # 아직 배출구로 안 나온 돈 (공이 다 끝나면 화면이 꺼내 감 = 동전 와르르)
var balls_left := 3
var balls_total := 3
var started := false         # 첫 공을 떨어뜨림 → 레버 · 놓기 끝
var _group: Array = []       # 지금 함께 떨어지는 공 묶음 (끝난 공 포함) · 묶음 시작 때 판 · RNG (공을 더하면 묶음 전체를 다시 계산)
var _group_t := 0.0
var _base := {}
var _base_rng := 0
var balls: Array = []        # 떨어지는 공들: {"res", "t", "paid": 돈 준 부딪힘 수, "x"} (12-01 사용자 "그냥 공 추가하는 식이 타격감 측면에서 좋을 것 같아" → 여러 개 함께)
var ball: Dictionary:        # 가장 최근 공 (예전 이름, 시험 · 화면 찍기)
	get:
		return balls.back() if not balls.is_empty() else {}
var shown := {}              # 화면에 보이는 판 기물 (공이 지나가며 깨지는 것까지)
var day_won := 0
var last_x := 4.0            # 마지막 발사 자리
var hits_n := 0               # 오늘 부딪힌 수 (기록용)
var hit_log: Array = []      # 방금 부딪힌 것 (화면 연출이 꺼내 감) [{"sq", "coins", "broke", "pos"}]
var note := ""               # 기계 전광판 한 줄 (맞춤 · 잭팟 …)

func _init(game: Game) -> void:
	g = game

static func n(sec: String, key: String, def: float) -> float:
	return Pinball.num(sec, key, def)

## 하루 시작 (fresh = false 면 이어 하기)
func begin(_fresh: bool = true) -> void:
	var rs := g.run
	rng.seed = rs.rng.randi()
	pb = Pinball.new(rng.randi())
	g.mission.new_week_if_needed()
	syms = _syms()
	pb.tribe = Odds.tribe(rs).duplicate()
	pb.mods = _mods()
	reels = []
	judge = {}
	reel_t = 9.0
	pulls = 0
	paid = 0
	tray.clear()
	sel_tray = -1
	sel_sq = -1
	started = false
	balls.clear()
	day_won = 0
	hit_log.clear()
	hits_n = 0
	note = ""
	# 레버 · 공 = 어젯밤에 받은 티켓 · 쇠공 (tomorrow). 아침에 기계에 넣어야 씀 (12-01 사용자 "티켓과 공을 받아서 그걸 넣어서 돌린단 느낌")
	var tm := tomorrow()
	rs.stacks.erase("lever_bonus")
	tix_wait = tm["tickets"].duplicate()
	balls_wait = tm["balls"].duplicate()
	free_left = 0
	balls_total = balls_wait.size()
	balls_left = 0
	_pour_t = -0.8
	payout = 0
	# 기계 구멍 · 잡혀 간 내 기물 (장애물)
	pb.dig_holes(maxi(0, hole_count() - Charms.total(rs, "plug")) + (2 if Charms.has(rs, "cursed_dice") else 0))
	var lost := g.lost_codes.duplicate()
	lost.sort_custom(func(a: String, b: String) -> bool: return Pieces.value(a) + Pieces.tier(a) > Pieces.value(b) + Pieces.tier(b))
	pb.scatter_obstacles(lost.slice(0, maxi(0, int(n("day", "obstacles", 3)) + g.resign_extra - Charms.total(rs, "cleaner"))))
	# 이자 (부적): 아침마다 가진 돈 10원당 +1
	if _fresh and Charms.has(rs, "interest"):
		var it := mini(Charms.total(rs, "interest"), rs.coins / 10)
		if it > 0:
			rs.add(it)
			g.fx.emit("charm", {"hits": Charms.slots_of(rs, "interest"), "labels": ["+%d" % it], "delay": 0.8})
	shown = pb.pieces.duplicate(true)
	g.board = Board.from_fen("8/8/8/8/8/8/8/8 w - - 0 1")
	g.last_move = ""
	g.selected = -1
	g.inspect = -1
	g.targets.clear()
	g.go_state(Game.St.GAMBLE)
	g.say("gamble")
	g.fx.emit("view", {"to": "machine"})
	g.menu.save_run("gamble")

## 기계 구멍 수: 기계 강화 수 + 3판마다 하나 (최대 4)
func hole_count() -> int:
	var k := 0
	for i in g.run.enemy:
		if Pieces.tier(str(g.run.enemy[i])) > 0:
			k += 1
	k += maxi(0, g.run.games - 1) / 3
	return mini(k, int(n("day", "holes_max", 4)))

## 단말기에서 바꾸면 바로 (공을 떨어뜨리기 전) 릴 · 종족 반영
func refresh() -> void:
	if pb == null:
		return
	syms = _syms()
	pb.tribe = Odds.tribe(g.run).duplicate()
	pb.mods = _mods()

## 릴 그림 (단말기 + 부적: 행운의 별 · 부적 거울)
func _syms() -> Array:
	return Odds.symbols(g.run)

func _mods() -> Dictionary:
	var rs := g.run
	return {"tough": Charms.total(rs, "tough"), "pawn": Charms.total(rs, "piggy"), "combo": Charms.total(rs, "combo_up"),
		"queen": Charms.total(rs, "queen_ball"), "safety": Charms.total(rs, "safety")}

## 내일 아침 받을 것 (대국 결과 화면에서도 씀, 바꾸지 않음):
## tickets = 레버 티켓 갈래 ["day" 공짜 · "red" 버티기 · "gold" 미션 · 부적], balls = 쇠공 ["" 보통 · 잡은 기물 이름 = 그 모양 새김]
func tomorrow() -> Dictionary:
	var rs := g.run
	var tk: Array = []
	for k in int(n("day", "free_levers", 2)):
		tk.append("day")
	for m in Pinball.num_s("day", "survive", "20,40").split(","):
		if g.last_moves >= int(m) - Charms.total(rs, "survivor"):
			tk.append("red")
	for k in int(rs.stacks.get("lever_bonus", 0)) + Charms.total(rs, "regular"):
		tk.append("gold")
	tk = tk.slice(0, mini(int(n("day", "free_max", 3)), int(n("day", "max_levers", 5))))
	var bl: Array = []
	for k in int(n("day", "balls", 3)) + Charms.total(rs, "ball_plus") + Charms.total(rs, "cursed_dice"):
		bl.append("")
	var tc: Array = g.trophy_codes.slice(0, int(n("day", "trophy_max", 5)))
	for c in tc:
		bl.append(str(c))
	for k in mini(g.trophies, int(n("day", "trophy_max", 5))) - tc.size():
		bl.append("n")
	return {"tickets": tk, "balls": bl}

## 쇠공을 아직 통에 붓는 중인가 (아침 처음, 저절로)
func loading() -> bool:
	return not balls_wait.is_empty()

func pour_one() -> void:
	if balls_wait.is_empty():
		return
	balls_wait.pop_front()
	balls_left += 1
	g.fx.emit("sfx", {"k": "move"})

func pour_all() -> void:
	while loading():
		pour_one()

## 티켓 하나를 구멍에 넣음 → 초록 불 · 레버 풀림 (이미 넣었거나 남은 티켓이 없으면 안 됨)
func insert_ticket() -> bool:
	if started or free_left > 0 or tix_wait.is_empty() or pulls >= max_levers() or reel_t < REEL_T:
		return false
	tix_wait.pop_front()
	free_left = 1
	g.fx.emit("sfx", {"k": "click"})
	return true

## 레버를 누름: 티켓이 안 들어 있으면 먼저 넣고 (다음에 당김), 들어 있으면 당김
func lever() -> String:
	if free_left <= 0 and insert_ticket():
		return "ticket"
	return "pull" if pull() else ""

## 넣고 당기기 한 번에 (스페이스)
func insert_pull() -> bool:
	insert_ticket()
	return pull()

## 하위 호환 (화면 찍기 · 예전 시험): 붓기 끝
func insert_all() -> void:
	pour_all()

func max_levers() -> int:
	return int(n("day", "max_levers", 5))

func lever_price() -> int:
	return 0 if free_left > 0 or not tix_wait.is_empty() else Slot.lever_price(paid)

## 티켓이 남아 있으면 티켓을 넣어야 당김. 다 쓰면 돈을 내고 당김
func can_pull() -> bool:
	return not started and pulls < max_levers() and reel_t >= REEL_T and (free_left > 0 or (tix_wait.is_empty() and g.run.coins >= lever_price()))

## 레버 당기기 → 나온 내 기물 3개가 손에 들어옴
func pull() -> bool:
	if not can_pull():
		return false
	pour_all()
	var rs := g.run
	if free_left > 0:
		free_left -= 1
	else:
		rs.coins -= Slot.lever_price(paid)
		paid += 1
	pulls += 1
	rs.stacks["jackpot"] = int(rs.stacks.get("jackpot", n("slot", "jackpot_start", 10))) + 1 + Charms.total(rs, "jackpot_up")
	reels = Slot.pull(syms, rng)
	judge = Slot.judge(reels)
	reel_t = 0.0
	note = ""
	for k in 3:
		var s: Dictionary = reels[k]
		if s["id"] == Slot.QUEEN or s["id"] == Slot.STAR:
			continue
		tray.append({"code": str(s["code"]), "gold": k in judge["gold"] or (pulls == 1 and Charms.has(rs, "gilded"))})
	var tl: String = judge["triple"]
	if bool(judge["jackpot"]):
		var jp := int(rs.stacks["jackpot"]) + 2 * Odds.tribe_lv(rs, "k")
		rs.add(jp)
		day_won += jp
		payout += jp
		rs.stacks["jackpot"] = int(n("slot", "jackpot_start", 10))
		note = "JACKPOT +%d" % jp
		Tonight.grant(rs, judge)
		note += " · " + T.s("tonight_jam")
		g.fx.emit("sfx", {"k": "win", "delay": REEL_T})
	elif tl != "":
		pb.flags[tl] = true
		if tl == "n":
			balls_left += 1
			balls_total += 1
		note = T.s("pin_triple_" + tl)
		var tb := Tonight.grant(rs, judge)
		if str(tb["kind"]) == "piece":
			note += " · " + T.s("tonight_piece") % [Board.sq_name(int(tb["sq"])), Pieces.name_of(str(tb["code"]), T.lang)]
		elif str(tb["kind"]) == "extra":
			note += " · " + T.s("tonight_extra") % [Pieces.name_of(str(tb["code"]), T.lang), Board.sq_name(int(tb["sq"]))]
		g.mission.on_pin("triple")
		g.fx.emit("sfx", {"k": "charm", "delay": REEL_T})
	elif not judge["gold"].is_empty():
		note = T.s("pin_pair")
		g.fx.emit("sfx", {"k": "coin", "delay": REEL_T})
	var qn := int(judge["queens"])
	if qn > 0:
		if pb.holes.size() < int(n("day", "holes_max", 4)):
			pb.dig_holes(1)
		if qn >= 3:
			balls_left = maxi(1, balls_left - 1)
			balls_total = maxi(1, balls_total - 1)
		note = T.s("pin_queen3") if qn >= 3 else T.s("pin_queen")
		g.fx.emit("sfx", {"k": "lose" if qn >= 3 else "static", "delay": REEL_T})
	g.fx.emit("lever", {})
	PlayLog.add(g, "lever", {"reels": reels.map(func(r: Dictionary) -> String: return str(r["id"])), "triple": tl, "jackpot": bool(judge["jackpot"]), "paid_n": paid, "free_left": free_left})
	return true

## 손 기물이 저절로 갈 자리 (12-01 사용자 "자동으로 지정되고 클릭하면 순서대로 배치되게"): 가운데부터 엇갈린 핀볼 모양
const AUTO := ["d6", "e5", "c5", "f6", "d4", "f4", "b6", "c7", "e7", "g5", "b4", "e3", "c3", "g7", "a5", "h5", "d2", "f2", "b2", "g3", "a3", "h3"]

## 손 기물 순서대로 갈 칸 (놓을 수 없는 칸 · 이미 있는 칸은 건너뜀)
func plan() -> Array[int]:
	var out: Array[int] = []
	for nm in AUTO:
		if out.size() >= tray.size():
			break
		var i := Board.name_to_sq(nm)
		if pb.can_place(i) and not pb.pieces.has(i):
			out.append(i)
	for i in pb.free_squares():
		if out.size() >= tray.size():
			break
		if not i in out and i >= 8:
			out.append(i)
	return out

## 손 기물 하나를 정해 둔 칸에 (누를 때마다 하나씩)
func place_next() -> bool:
	if started or tray.is_empty() or reel_t < REEL_T:
		return false
	var p := plan()
	if p.is_empty():
		return false
	return place_from_tray(0, p[0])

## 지금 든 손 기물 (12-01 사용자 "기물 가장 왼쪽 것이 자동으로 선택 된 상태라서 원하는 자리 클릭 만으로 배치"):
## 따로 고른 것이 없으면 가장 왼쪽 (0). 손이 비었으면 -1
func cur_tray() -> int:
	if started or tray.is_empty() or sel_sq >= 0:
		return -1
	if sel_tray >= 0 and sel_tray < tray.size():
		return sel_tray
	return 0

## 판 칸을 누름 (TV 판 · 기계 판 둘 다): 손에 기물이 있으면 든 기물을 그 칸에 → 다음 왼쪽 기물이 저절로 들림.
## 이미 놓은 내 기물을 누르면 그 기물을 고름 (다음 누른 칸으로 옮김 · 끌기도 됨)
func click(i: int) -> void:
	if i < 0 or started:
		return
	var mine := pb.pieces.has(i) and not bool(pb.pieces[i]["obst"])
	if cur_tray() >= 0 and not mine:
		place_from_tray(cur_tray(), i)
		return
	if sel_sq >= 0:
		if i != sel_sq and pb.can_place(i):
			var a: Dictionary = pb.pieces[sel_sq]
			if mine:
				pb.pieces[sel_sq] = pb.pieces[i]
			else:
				pb.pieces.erase(sel_sq)
			pb.pieces[i] = a
			g.fx.emit("sfx", {"k": "move"})
		sel_sq = -1
		shown = pb.pieces.duplicate(true)
		return
	if mine:
		sel_sq = i
		g.fx.emit("sfx", {"k": "click"})

func click_tray(k: int) -> void:
	if started:
		return
	if sel_sq >= 0:
		# 판 위 기물을 손으로 되돌림
		var pc: Dictionary = pb.pieces[sel_sq]
		tray.append({"code": pc["code"], "gold": pc["gold"]})
		pb.pieces.erase(sel_sq)
		sel_sq = -1
		shown = pb.pieces.duplicate(true)
		return
	if k < 0 or k >= tray.size():
		sel_tray = -1
		return
	sel_tray = k
	g.fx.emit("sfx", {"k": "click"})

## 손 기물 k 를 칸 i 에 (끌어 놓기 · 두 번 누르기). 내 기물이 있던 칸이면 그 기물은 손으로
func place_from_tray(k: int, i: int) -> bool:
	sel_tray = -1
	if started or k < 0 or k >= tray.size() or not pb.can_place(i):
		return false
	var t: Dictionary = tray[k]
	tray.remove_at(k)
	if pb.pieces.has(i):
		tray.append({"code": pb.pieces[i]["code"], "gold": pb.pieces[i]["gold"]})
	pb.place(i, t["code"], t["gold"])
	shown = pb.pieces.duplicate(true)
	g.fx.emit("sfx", {"k": "move"})
	return true

func spinning() -> bool:
	return not balls.is_empty()

func can_drop() -> bool:
	return balls_left + balls_wait.size() > 0 and reel_t >= REEL_T

## x = 판 위 발사 자리 (0 ~ 8)
func drop(x: float) -> bool:
	if not can_drop():
		return false
	pour_all()
	free_left = 0
	started = true
	sel_tray = -1
	sel_sq = -1
	tray.clear()
	last_x = x
	balls_left -= 1
	if balls.is_empty():
		shown = pb.pieces.duplicate(true)
		_group.clear()
		_group_t = 0.0
		_base = pb.pieces.duplicate(true)
		_base_rng = pb.rng.state
	var nb := {"res": {}, "t": 0.0, "paid": 0, "x": x, "at": _group_t, "won": 0}
	_group.append(nb)
	balls.append(nb)
	# 떨어지는 공을 모두 한 판에서 다시 계산 (앞 공의 지난 길은 그대로, 깨질 기물을 서로 앎)
	pb.pieces = _base.duplicate(true)
	pb.rng.state = _base_rng
	var res := pb.drop_group(_group.map(func(o: Dictionary) -> Dictionary: return {"x": o["x"], "at": o["at"]}))
	for k in _group.size():
		_group[k]["res"] = res[k]
	g.fx.emit("sfx", {"k": "click"})
	return true

func tick(dt: float) -> void:
	reel_t += dt
	if loading():
		_pour_t += dt
		while _pour_t >= 0.0 and loading():
			_pour_t -= 0.12
			pour_one()
	if not balls.is_empty():
		_group_t += dt
	for b in balls.duplicate():
		b["t"] = float(b["t"]) + dt
		var res: Dictionary = b["res"]
		var hs: Array = res["hits"]
		while int(b["paid"]) < hs.size() and float(hs[int(b["paid"])]["t"]) <= float(b["t"]):
			b["won"] = int(b["won"]) + _pay(hs[int(b["paid"])])
			b["paid"] = int(b["paid"]) + 1
		if float(b["t"]) >= float(res["time"]) + 0.3:
			_end_ball(b)

## 연출 넘기기 (시험 · 상점으로 넘어갈 때)
func finish() -> void:
	if balls.is_empty():
		return
	tick(999.0)

func _pay(h: Dictionary) -> int:
	var c := int(h["coins"])
	# 소리: 연속 배수가 오를수록 음이 올라감 (12-01 💡 도파민 "점점 커지는 피드백")
	var pitch := 1.0 + 0.18 * (float(h.get("mult", 1.0)) - 1.0)
	if c > 0:
		g.run.add(c)
		day_won += c
		g.fx.emit("sfx", {"k": "coin", "pitch": pitch})
	elif int(h["sq"]) == -4:
		g.fx.emit("sfx", {"k": "click", "pitch": pitch})
	elif int(h["sq"]) == -3:
		g.fx.emit("sfx", {"k": "static"})
	var sq := int(h["sq"])
	if shown.has(sq):
		shown[sq]["heat"] = int(shown[sq].get("heat", 0)) + 1
	if bool(h["broke"]):
		shown.erase(sq)
		g.fx.emit("sfx", {"k": "capture"})
	hit_log.append(h)
	hits_n += 1
	return maxi(0, c)

func _end_ball(b: Dictionary) -> void:
	var res: Dictionary = b["res"]
	balls.erase(b)
	payout += int(b.get("won", 0))
	if balls.is_empty():
		shown = pb.pieces.duplicate(true)
	if float(res["promo_t"]) >= 0.0:
		g.mission.on_pin("promo")
	g.mission.on_pin("pin_day", day_won)
	if res["end"] == "hole":
		g.fx.emit("sfx", {"k": "lose"})
		g.fx.emit("shake", {"amt": 4.0})
	if balls_left <= 0:
		g.menu.save_run("gamble")

func done() -> bool:
	return balls_left <= 0 and balls.is_empty()

func can_roll() -> bool:
	return false

## 스페이스: 손 기물 놓기 (하나씩) → 티켓이 남았으면 넣고 당기기 → 공 (떨어지는 중에 또 누르면 공 하나 더) → 상점
func key_next() -> void:
	if not started and not tray.is_empty() and reel_t >= REEL_T:
		place_next()
	elif not started and tray.is_empty() and (free_left > 0 or not tix_wait.is_empty()) and reel_t >= REEL_T and pulls < max_levers():
		insert_pull()
	elif can_drop():
		drop(last_x)
	elif done():
		press("continue")

func _obst_n() -> int:
	var k := 0
	for i in pb.pieces:
		if bool(pb.pieces[i]["obst"]):
			k += 1
	return k

func press(id: String) -> void:
	match id:
		"pull": pull()
		"drop": drop(last_x)
		"continue":
			finish()
			PlayLog.add(g, "morning", {"won": day_won, "pulls": pulls, "paid": paid, "balls": balls_total, "balls_left": balls_left, "hits": hits_n, "free": pulls - paid, "pieces": pb.pieces.size(), "obst": _obst_n()})
			g.shop.open()
		_:
			if id.begins_with("tray:"):
				click_tray(int(id.substr(5)))

func back() -> bool:
	if sel_tray >= 0 or sel_sq >= 0:
		sel_tray = -1
		sel_sq = -1
		return true
	return false
