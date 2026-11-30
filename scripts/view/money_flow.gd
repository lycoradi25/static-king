class_name MoneyFlow
extends RefCounted
## 판 안의 돈 흐름 (game.gd 에서 나눔, 300줄 규칙): 잡기 · 전술 · 저금 · 지면 잃는 돈 · 판 시작 돈 · 유리 대포 벌금.
## 돈의 뜻 (11-30): 잡아서 벌고 (주 수입), 버텨서 지킨다 (저금), 전술은 실력 보너스. 숫자 판단은 Charms · RunState.
## 이번 판 숫자 (earned · banked · banks · caps_n · lost · comfort) 는 Game 에 둠 (화면이 읽음).

var g: Game
var viewers := 0             # 관객 (전술 · 연쇄 · 능력 · 사기마다 +1, 관객 부적이 돈으로)
var spent := 0               # 이번 판 사기에 쓴 돈 (위조지폐)
var last_lost := {}          # 방금 잃은 내 기물 {"v": 값, "at": 수} (희생 환급)
var safe_from := 0           # 마지막으로 기물을 잃은 수 (무사고)
var insured := false         # 기물 보험을 이미 받았나
var wagered := false         # 판돈을 이미 받았나
var back := 0                # 지고 돌려받은 돈 (주식 · 위조지폐 · 관객 · 내기) — 결과 화면
var bets := {}               # 이번 판 내기 {종류: [고른 것, 건 돈]} (돈 기계에서 걸어 둠)

func _init(game: Game) -> void:
	g = game

func reset() -> void:
	viewers = 0
	spent = 0
	last_lost = {}
	safe_from = 0
	insured = false
	wagered = false
	back = 0
	bets = {}

## 무르기용
func snap() -> Dictionary:
	return {"viewers": viewers, "spent": spent, "last_lost": last_lost.duplicate(), "safe_from": safe_from, "insured": insured, "wagered": wagered, "bets": bets.duplicate(true)}

func unsnap(d: Dictionary) -> void:
	viewers = d["viewers"]
	spent = d["spent"]
	last_lost = (d["last_lost"] as Dictionary).duplicate()
	safe_from = d["safe_from"]
	insured = d["insured"]
	wagered = d["wagered"]
	bets = (d["bets"] as Dictionary).duplicate(true)

## 판 시작 돈 (이자 · 진화의 표): 저금한 돈으로 셈 (지면 안 잃음)
func on_start() -> void:
	var st := Charms.on_start(g.run)
	if int(st["n"]) <= 0:
		return
	var n := Charms.final(g.run, st["n"])
	g.run.add(n)
	g.fx.emit("pop", {"sq": -1, "text": "%s +%d" % [T.s("charm_start"), n], "delay": 1.0})
	g.fx.emit("charm", {"hits": st["hits"], "labels": st["labels"], "delay": 1.0})

## 기계가 내 기물을 잡음 → 유리 대포 벌금 · 기물 보험 · 희생 환급 준비 · 무사고 끊김
func lost_piece(to: int, cap: String) -> void:
	var v := Pieces.value(cap)
	last_lost = {"v": v, "at": g.moves_used}
	safe_from = g.moves_used
	if g.mods.has("insure") and not insured:
		insured = true
		pay(to, Store.name_of("insure", T.lang), v * int(Store.rule("insure_mul", 3)), 0.3)
	var fine := mini(g.run.coins, Charms.on_lost_piece(g.run))
	if fine > 0:
		g.run.coins -= fine
		g.earned -= fine
		g.fx.emit("pop", {"sq": to, "text": "-%d" % fine})
		g.fx.emit("charm", {"hits": Charms.slots_of(g.run, "glass"), "labels": ["-%d" % fine]})
	if g.logging:
		g.ev_log.append({"k": "lost", "v": Pieces.value(cap), "moves": g.moves_used})

## 주 수입 = 잡기 (부적: 현상금 · 큰 사냥 · 폰의 꿈 · 연쇄 · 늦은 밤 · 처형 · 굴욕 · 배신자 · 희생 환급 …)
func capture(to: int, cap: String, mover: String, mult: int, again: bool) -> void:
	var v := Pieces.value(cap) * mult
	var refund := 0
	if not last_lost.is_empty() and g.moves_used - int(last_lost["at"]) <= 3 and Pieces.value(cap) > int(last_lost["v"]):
		refund = int(last_lost["v"])
		last_lost = {}
	if again:
		viewers += 1
	var turn := bool((g.board.meta.get(to, {}) as Dictionary).get("turncoat", false))
	if g.logging:
		g.ev_log.append({"k": "cap", "v": v, "mover": mover, "look": Pieces.look(mover), "moves": g.moves_used, "again": again, "eval": g.eval_target})
	g.caps_n += 1
	if g.caps_n == 1 and bets.has("bet_first"):
		_settle("bet_first", Store.first_cat(cap) == str(bets["bet_first"][0]), to)
	var c := Charms.capture(g.run, v, {"mover": mover, "look": Pieces.look(mover), "moves": g.moves_used, "again": again, "k": g.caps_n, "eval": g.eval_target,
		"up": Pieces.tier(cap) > 0, "turn": turn, "refund": refund})
	pay(to, "", c["n"], 0.0, c["hits"], c["labels"])

## 전술 돈 (체크 · 포크 · 디스커버드). 점술사 ×2 · 여제 체크 ×3
func tactics(before: Board, m: String, mover: String, mult: int) -> void:
	var rs := g.run
	var cost := {"check": rs.cfg("check", 1), "fork": rs.cfg("fork", 3), "discover": rs.cfg("discover", 3), "discover_check": rs.cfg("discover_check", 5)}
	var k := 0
	for t in Tactics.after_move(before, g.board, m, cost, g.tactics_seen):
		var n: int = t[1] * mult
		if mover == "tsarina" and t[0] in ["check", "disc_check"]:
			n *= 3
		if g.logging:
			g.ev_log.append({"k": "tac", "kind": t[0], "v": n, "moves": g.moves_used})
		viewers += 1
		var c := Charms.tactic(rs, t[0], n)
		pay(t[2], T.s(t[0]), c["n"], 0.12 * k, c["hits"], c["labels"])
		k += 1

## 저금: bank_every 수마다 이번 판에 번 돈이 안전해지고, 버팀 돈 (1, 2, 3 …) 을 받음.
## 지면 저금 안 한 돈의 loss_pct % 를 잃음 (11-30: 잡아서 벌고, 버텨서 지킨다)
func bank() -> void:
	var every := Charms.bank_every(g.run)
	if g.moves_used % every != 0:
		return
	g.banks += 1
	if g.logging:
		g.ev_log.append({"k": "bank", "n": g.banks, "moves": g.moves_used, "pieces": my_count()})
	var c := Charms.bank_pay(g.run, g.banks, my_count(), g.moves_used - safe_from)
	pay(-1, T.s("survive"), c["n"], 0.25, c["hits"], c["labels"])
	g.banked = g.earned
	g.fx.emit("pop", {"sq": -1, "text": T.s("banked"), "delay": 0.0})
	g.fx.emit("glow", {"amt": 0.5})

## 판 위 내 기물 수 (킹 빼고)
func my_count() -> int:
	var n := 0
	for p in g.board.sq:
		if p != "" and Board.is_white(p) and p != "K":
			n += 1
	return n

## 저금까지 남은 수
func to_bank() -> int:
	var every := Charms.bank_every(g.run)
	return every - g.moves_used % every

## 돈을 줌 (악마의 계약까지 셈) + 뜨는 글 · 소리 · 부적 흔들기
func pay(sq_i: int, label: String, n: int, delay: float = 0.0, hits: Array = [], labels: Array = []) -> void:
	if n <= 0:
		return
	n = Charms.final(g.run, n)
	g.run.add(n)
	g.earned += n
	g.fx.emit("pop", {"sq": sq_i, "text": ("%s +%d" % [label, n]).strip_edges(), "delay": delay})
	g.fx.emit("sfx", {"k": "coin", "delay": 0.15 + delay})
	if not hits.is_empty():
		g.fx.emit("charm", {"hits": hits, "labels": labels, "delay": delay})

## 평가가 크게 움직임 (기계 분노 · 공매도). prev · now = 백 기준 센티폰
func swing(prev: float, now: float) -> void:
	var c := Charms.swing(g.run, now - prev)
	if int(c["n"]) > 0:
		pay(-1, T.s("swing"), c["n"], 0.4, c["hits"], c["labels"])

## 판돈: 이만큼 버티면 ×배수
func check_wager() -> void:
	if wagered or not g.mods.has("wager") or g.moves_used < int(Store.rule("wager_moves", 35)):
		return
	wagered = true
	var n := int(g.mods["wager"]) * int(Store.rule("wager_mul", 3)) * Charms.roller_mul(g.run)
	pay(-1, Store.name_of("wager", T.lang), n, 0.2, Charms.slots_of(g.run, "highroller"), [])
	g.fx.emit("glow", {"amt": 1.0})

## 판 끝 (이기든 지든): 관객 돈
func on_end() -> void:
	var a := Charms.audience_pay(g.run)
	if a > 0 and viewers > 0:
		var n := Charms.final(g.run, viewers * a)
		g.run.add(n)
		back += n
		g.fx.emit("pop", {"sq": -1, "text": "%s %d → +%d" % [T.s("fans"), viewers, n], "delay": 0.6})
		g.fx.emit("charm", {"hits": Charms.slots_of(g.run, "audience"), "labels": ["+%d" % n], "delay": 0.6})

## 짐: 저금 안 한 돈의 일부를 잃음 (보험 부적 = 0) → 보험금 → 주식 · 위조지폐 (질 때 버는 돈) → 첫 판 위로금
func on_loss() -> void:
	var rs := g.run
	var pct := Charms.loss_pct(rs)
	var at_risk := g.earned - g.banked
	g.lost = clampi(int(ceil(at_risk * pct / 100.0)), 0, rs.coins)
	rs.coins -= g.lost
	var ins := Charms.insurance_pay(rs)
	if ins > 0:
		rs.add(ins)
		g.fx.emit("pop", {"sq": -1, "text": "%s +%d" % [Charms.name_of("insurance", T.lang), ins], "delay": 0.4})
		g.fx.emit("charm", {"hits": Charms.slots_of(rs, "insurance"), "labels": ["+%d" % ins], "delay": 0.4})
	# 기계 주식: 판이 끝난 평가로 저절로 팖 (메이트 = 가장 비쌈)
	if rs.stock > 0:
		var ev := -1500.0 if g.result_reason == "mated" else g.eval_target
		var n := rs.stock * Store.stock_price(ev) * Charms.stock_mul(rs)
		rs.stock = 0
		rs.add(n)
		back += n
		g.fx.emit("pop", {"sq": -1, "text": "%s +%d" % [Store.name_of("stock", T.lang), n], "delay": 0.8})
		if Charms.has(rs, "holder"):
			g.fx.emit("charm", {"hits": Charms.slots_of(rs, "holder"), "labels": ["+%d" % n], "delay": 0.8})
	# 위조지폐: 사기에 쓴 돈의 일부
	var cp := Charms.counterfeit_pct(rs)
	if cp > 0 and spent > 0:
		var n2 := int(ceil(spent * cp / 100.0))
		rs.add(n2)
		back += n2
		g.fx.emit("charm", {"hits": Charms.slots_of(rs, "counterfeit"), "labels": ["+%d" % n2], "delay": 1.0})
	# 첫 판 위로금: 무엇이든 하나는 살 수 있게
	if rs.games == 1 and not rs.hard:
		g.comfort = maxi(0, int(rs.cfg("first_comfort", 5)) - rs.coins)
		rs.coins += g.comfort

# ---------- 내기 (돈 기계, 11-30) ----------
## 맞으면 건 돈 × 배수 (큰손 ×), 틀리면 사라짐. safe = 판이 끝난 뒤 (지는 돈에 안 섞임)
func _settle(id: String, ok: bool, sq_i: int = -1, safe: bool = false) -> void:
	var b: Array = bets[id]
	bets.erase(id)
	if not ok:
		g.fx.emit("pop", {"sq": sq_i, "text": "%s ✕" % Store.name_of(id, T.lang), "delay": 0.3})
		return
	var n := int(b[1]) * Store.pay_of(id, str(b[0])) * Charms.roller_mul(g.run)
	viewers += 1
	if safe:
		g.run.add(n)
		back += n
		g.fx.emit("pop", {"sq": sq_i, "text": "%s +%d" % [Store.name_of(id, T.lang), n], "delay": 0.5})
		g.fx.emit("sfx", {"k": "win", "delay": 0.5})
	else:
		pay(sq_i, Store.name_of(id, T.lang), n, 0.3, Charms.slots_of(g.run, "highroller"), [])
	g.fx.emit("glow", {"amt": 1.0})

## 체크가 났음 (mine = 내가 함)
func on_check(mine: bool) -> void:
	if bets.has("bet_check"):
		_settle("bet_check", str(bets["bet_check"][0]) == ("me" if mine else "machine"))

## 내 수마다: 버틸 수 내기
func on_my_move() -> void:
	if bets.has("bet_moves") and g.moves_used >= int(bets["bet_moves"][0]):
		_settle("bet_moves", true)

## 판 끝: 킹 열 · 남은 내기 정리 (이기면 버틸 수는 맞음)
func settle_end(white_won: bool, reason: String) -> void:
	if bets.has("bet_file"):
		var ok := false
		if reason == "mated":
			var k := g.board.king_sq(not white_won)
			ok = k >= 0 and "abcdefgh"[k % 8] == str(bets["bet_file"][0])
		_settle("bet_file", ok, -1, true)
	if bets.has("bet_moves"):
		_settle("bet_moves", white_won, -1, true)
	for id in bets.keys():
		_settle(id, false)
