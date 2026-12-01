class_name MachineFlow
extends RefCounted
## 엔진 일 (game.gd 에서 나눔, 300줄 규칙): 기계 수 · 시작 배치 평가 (상점에서도 막대가 움직임) · 묻기 · 잡음 · 판 시작 알림.
## 엔진은 한 번에 하나만 → 바쁘면 하나를 기다리게 둠 (job_next).

var g: Game

func _init(game: Game) -> void:
	g = game

## 판 시작 알림: 가게 효과 · 빚
func start_notes(st0: Dictionary) -> void:
	var k := 0
	for id in g.mods:
		if Store.kind(id) == "item" and id != "devil_deal" and id != "spy":
			g.fx.emit("pop", {"sq": -1, "text": Store.name_of(id, T.lang) + "!", "delay": 0.4 + 0.35 * k})
			k += 1
	for e in g.run.tonight_now:
		g.fx.emit("pop", {"sq": int(e["sq"]), "text": T.s("tonight_pop"), "delay": 0.4 + 0.35 * k})
		k += 1
	if int(st0["paid"]) > 0:
		g.fx.emit("pop", {"sq": -1, "text": T.s("debt_paid") % int(st0["paid"]), "delay": 0.4 + 0.35 * k})
	elif st0["missed"]:
		g.fx.emit("pop", {"sq": -1, "text": T.s("debt_up") if st0["upgraded"] else T.s("debt_missed"), "delay": 0.4 + 0.35 * k})
		g.fx.emit("shake", {"amt": 8.0})

# ---------- 엔진 일 (기계 수 · 평가 · 묻기) ----------
## 엔진에 일을 맡김. 바쁘면 하나만 기다림 (마지막 것). variant = 내 군대가 바뀌었으면 엔진 설정부터
func ask(j: String, fen: String, moves: Array = [], ms: int = 900, variant: bool = false) -> void:
	if g.engine.busy():
		# 기다리던 일이 엔진 설정을 바꿔야 했으면 그것도 이어받음
		var keep_v: bool = variant or (not g.job_next.is_empty() and bool(g.job_next[4]))
		g.job_next = [j, fen, moves, ms, keep_v]
		return
	if variant:
		var v := Pieces.build_engine(g.run.engine_codes())
		g.engine.set_variant(v[0], v[1])
	if not g.engine.available():
		return
	g.job = j
	g.engine.think_ms = ms
	g.engine.think(fen, moves)

## 시작 배치 평가 (상점에서 사거나 되돌릴 때마다, 판 시작 때) → 평가 막대가 바로 움직임
func analyze() -> void:
	ask("eval", g.board.to_engine_fen(), [], 300, true)

## 기계 수 생각 시간 (전압 낮추기면 아주 짧게)
func move_ms() -> int:
	return int(Store.rule("brown_ms", 60)) if g.mods.has("brown") else g.machine_ms


func on_engine_move(m: String, cp: int, mate: int) -> void:
	var j := g.job
	g.job = ""
	var ev := clampf(cp, -1500, 1500) if mate == 0 else (1500.0 if mate > 0 else -1500.0)
	match j:
		"eval":
			if g.state == Game.St.SHOP or g.state == Game.St.INTRO or (g.state == Game.St.PLAY and g.moves_used == 0):
				g.eval_target = ev
				g.eval_mate = mate
		"hint":
			g.cheat.on_hint(m)
		"move":
			machine_move(m, ev, mate)
	if not g.job_next.is_empty() and not g.engine.busy():
		var n: Array = g.job_next
		g.job_next = []
		ask(n[0], n[1], n[2], n[3], n[4])

func machine_move(m: String, ev: float, mate: int) -> void:
	if g.state != Game.St.THINK:
		return
	var prev := g.eval_target
	g.eval_mate = mate
	g.eval_target = ev
	g.eval_hist.append(ev)
	if mate < 0 or ev < -300:
		if g.rng.randf() < 0.35:
			g.say("winning")
	elif mate > 0 or ev > 300:
		if g.rng.randf() < 0.35:
			g.say("losing")
	var allowed := Monsters.black_moves(g.board)
	if not allowed.is_empty() and not m in allowed:
		random_move()
	elif m in g.board.legal_moves() or m in g.board._pseudo():
		g._do_move(m, false)
	else:
		random_move()

## 엔진 없이 기계 수 (pure = 잡음: 정말 아무 수)
func random_move(pure: bool = false) -> void:
	var ms := Monsters.black_moves(g.board)
	if ms.is_empty():
		ms = g.board.legal_moves()
	if ms.is_empty():
		return
	var caps := ms.filter(func(x: String) -> bool: return g.board.captured_by(x) != "")
	g._do_move(caps[0] if not caps.is_empty() and not pure else ms[g.rng.randi_range(0, ms.size() - 1)], false)
