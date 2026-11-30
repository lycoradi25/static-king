class_name MoneyFlow
extends RefCounted
## 판 안의 돈 흐름 (game.gd 에서 나눔, 300줄 규칙): 잡기 · 전술 · 저금 · 지면 잃는 돈 · 판 시작 돈 · 유리 대포 벌금.
## 돈의 뜻 (11-30): 잡아서 벌고 (주 수입), 버텨서 지킨다 (저금), 전술은 실력 보너스. 숫자 판단은 Charms · RunState.
## 이번 판 숫자 (earned · banked · banks · caps_n · lost · comfort) 는 Game 에 둠 (화면이 읽음).

var g: Game

func _init(game: Game) -> void:
	g = game

## 판 시작 돈 (이자 · 진화의 표): 저금한 돈으로 셈 (지면 안 잃음)
func on_start() -> void:
	var st := Charms.on_start(g.run)
	if int(st["n"]) <= 0:
		return
	var n := Charms.final(g.run, st["n"])
	g.run.add(n)
	g.fx.emit("pop", {"sq": -1, "text": "%s +%d" % [T.s("charm_start"), n], "delay": 1.0})
	g.fx.emit("charm", {"hits": st["hits"], "labels": st["labels"], "delay": 1.0})

## 기계가 내 기물을 잡음 → 유리 대포 벌금
func lost_piece(to: int, cap: String) -> void:
	var fine := mini(g.run.coins, Charms.on_lost_piece(g.run))
	if fine > 0:
		g.run.coins -= fine
		g.earned -= fine
		g.fx.emit("pop", {"sq": to, "text": "-%d" % fine})
		g.fx.emit("charm", {"hits": Charms.slots_of(g.run, "glass"), "labels": ["-%d" % fine]})
	if g.logging:
		g.ev_log.append({"k": "lost", "v": Pieces.value(cap), "moves": g.moves_used})

## 주 수입 = 잡기 (부적: 현상금 · 큰 사냥 · 폰의 꿈 · 연쇄 · 늦은 밤 …)
func capture(to: int, cap: String, mover: String, mult: int, again: bool) -> void:
	var v := Pieces.value(cap) * mult
	if g.logging:
		g.ev_log.append({"k": "cap", "v": v, "mover": mover, "look": Pieces.look(mover), "moves": g.moves_used, "again": again, "eval": g.eval_target})
	g.caps_n += 1
	var c := Charms.capture(g.run, v, {"mover": mover, "look": Pieces.look(mover), "moves": g.moves_used, "again": again, "k": g.caps_n, "eval": g.eval_target})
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
	var c := Charms.bank_pay(g.run, g.banks, my_count())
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

## 짐: 저금 안 한 돈의 일부를 잃음 (보험 부적 = 0) → 보험금 → 첫 판 위로금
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
	# 첫 판 위로금: 무엇이든 하나는 살 수 있게
	if rs.games == 1 and not rs.hard:
		g.comfort = maxi(0, int(rs.cfg("first_comfort", 5)) - rs.coins)
		rs.coins += g.comfort
