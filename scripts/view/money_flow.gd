class_name MoneyFlow
extends RefCounted
## 대국 안의 돈 (14차, 11-30): 잡기 = 기물 값 · 전술 = 포크 +3 · 디스커버드 +3 · 체크 +1 (12차 되살림).
## (11-30 사용자 "상대 기물 잡거나 전술 터트리면 돈 주는게 더 쾌감이 있어")
## + 다음 날 기계에 넘길 것: 잡힌 내 기물 (장애물) · 잡은 기계 기물 (트로피 공).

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
	g.lost_codes.append(cap.to_lower())
	if g.logging:
		g.ev_log.append({"k": "lost", "v": Pieces.value(cap), "moves": g.moves_used})

## 내가 잡음 → 기물 값만큼 돈 · 폰이 아니면 다음 날 트로피 공
func capture(to: int, cap: String, mover: String) -> void:
	g.caps_n += 1
	if Pieces.look(cap) != "p":
		g.trophies += 1
		g.trophy_codes.append(cap.to_lower())
	pay(to, "", maxi(1, Pieces.value(cap)) + Charms.total(g.run, "bounty"))
	if g.logging:
		g.ev_log.append({"k": "cap", "v": Pieces.value(cap), "mover": mover, "moves": g.moves_used})

## 전술 돈: 포크 +3 · 디스커버드 +3 · 체크 +1 (+ 대국 내기에 알림)
func tactics(before: Board, m: String) -> void:
	var cost := {"check": 1, "fork": 3, "discover": 3, "discover_check": 3}
	var k := 0
	for t in Tactics.after_move(before, g.board, m, cost, g.tactics_seen):
		g.mission.on_tactic(t[0], t[2])
		pay(int(t[2]), T.s(str(t[0])), int(t[1]) * maxi(1, Charms.total(g.run, "tactician")), 0.2 * (k + 1))
		k += 1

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
