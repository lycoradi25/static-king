class_name MoneyFlow
extends RefCounted
## 대국 안의 돈 (13차, 11-30): 대국에서는 돈을 벌지 않음 — 돈은 CH 1 도박 (체스판 룰렛) 에서만.
## (11-30 사용자 "도박으로 돈을 벌고, 그걸로 스테이지(스톡피쉬)를 이기는 걸 중심으로 … 지금 돈 버는 메커니즘이 너무 난잡")
## 여기 남은 것: 잡은 수 세기 (처음 잡기 내기) · 사기에 쓴 돈 · 대국 내기 수당 (pay) · 지면 위로금 부적 · 기록 (econ).

var g: Game
var spent := 0               # 이번 판 사기에 쓴 돈
var back := 0                # 판이 끝난 뒤 받은 돈 (대국 내기 · 위로금) — 결과 화면

func _init(game: Game) -> void:
	g = game

func reset() -> void:
	spent = 0
	back = 0

## 무르기용
func snap() -> Dictionary:
	return {"spent": spent}

func unsnap(d: Dictionary) -> void:
	spent = d["spent"]

## 기계가 내 기물을 잡음
func lost_piece(_to: int, cap: String) -> void:
	if g.logging:
		g.ev_log.append({"k": "lost", "v": Pieces.value(cap), "moves": g.moves_used})

## 내가 잡음 (돈은 없음)
func capture(_to: int, cap: String, mover: String) -> void:
	g.caps_n += 1
	if g.logging:
		g.ev_log.append({"k": "cap", "v": Pieces.value(cap), "mover": mover, "moves": g.moves_used})

## 전술 (포크 …): 대국 내기 (포크 미션) 에만 알림
func tactics(before: Board, m: String) -> void:
	var cost := {"check": 1, "fork": 1, "discover": 1, "discover_check": 1}
	for t in Tactics.after_move(before, g.board, m, cost, g.tactics_seen):
		g.mission.on_tactic(t[0], t[2])

## 돈을 줌 (대국 내기) + 뜨는 글 · 소리
func pay(sq_i: int, label: String, n: int, delay: float = 0.0) -> void:
	if n <= 0:
		return
	g.run.add(n)
	g.earned += n
	g.fx.emit("pop", {"sq": sq_i, "text": ("%s +%d" % [label, n]).strip_edges(), "delay": delay})
	g.fx.emit("sfx", {"k": "coin", "delay": 0.15 + delay})

## 짐: 위로금 상자 부적
func on_loss() -> void:
	var n := Charms.total(g.run, "consolation")
	if n > 0:
		g.run.add(n)
		back += n
		g.fx.emit("pop", {"sq": -1, "text": "%s +%d" % [Charms.name_of("consolation", T.lang), n], "delay": 0.6})
		g.fx.emit("charm", {"hits": Charms.slots_of(g.run, "consolation"), "labels": ["+%d" % n], "delay": 0.6})
