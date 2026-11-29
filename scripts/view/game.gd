class_name Game
extends Node
## 흐름: 켜기 → 도전 소개 → 두기 (16 대 16, 나 ↔ 기계) → 짐 (상점에서 내 기물 업그레이드 → 다시 도전) / 이김 (끝).
## 규칙 판단은 Board · RunState 에 묻는다. 여기는 순서 · 연출 신호만.

signal fx(kind: String, data: Dictionary)   # shake · static · pop · sfx … (화면이 받음)

enum St { BOOT, INTRO, PLAY, THINK, RESULT, SHOP, END }

var run: RunState
var board: Board
var engine: FishEngine
var rng := RandomNumberGenerator.new()
var state := St.BOOT
var state_t := 0.0
var selected := -1
var targets: Array[String] = []
var last_move := ""
var eval_cp := 0.0          # 백 기준 (화면 막대가 따라감)
var eval_target := 0.0
var eval_mate := 0
var machine_line := ""
var machine_shown := 0.0     # 글자 타자 효과
var moves_used := 0
var result_win := false
var result_reason := ""
var shop_sel := -1           # 상점에서 고른 내 기물 칸
var earned := 0              # 이번 판에 번 돈
var tactics_seen := {}       # 이번 판에 이미 돈 준 전술
var anim := {}               # {"from": i, "to": j, "p": 글자, "t": 0..1}
var engine_note := ""
var queen_charge := 1        # 검은 여왕 두 번 두기 (판마다 1)
var seen := {}               # 같은 판 몇 번 나왔나 (세 번 = 무승부)

func _ready() -> void:
	rng.seed = int(Time.get_unix_time_from_system())
	run = RunState.new(rng.randi())
	engine = FishEngine.new()
	add_child(engine)
	engine.best_move.connect(_on_engine_move)
	engine.start()
	board = Board.from_fen(run.start_fen())
	say("boot")

func say(kind: String) -> void:
	machine_line = T.machine(kind, rng)
	machine_shown = 0.0

func _process(dt: float) -> void:
	state_t += dt
	machine_shown += dt * 28.0
	eval_cp = lerpf(eval_cp, eval_target, minf(1.0, dt * 5.0))
	if not anim.is_empty():
		anim["t"] = minf(1.0, anim["t"] + dt * 7.0)
		if anim["t"] >= 1.0:
			anim = {}
	match state:
		St.INTRO:
			if state_t > 1.6:
				go_state(St.PLAY)
		St.THINK:
			if not engine.available() and state_t > 0.5 and not engine.busy():
				_random_move()
	if engine_note == "" and OS.has_feature("web") and state_t > 6.0 and not engine.available():
		var err: Variant = JavaScriptBridge.eval("SK.err", true)
		if err is String and err != "":
			engine_note = T.s("no_sab") if "no-sab" in err else T.s("no_engine")

func go_state(s: St) -> void:
	state = s
	state_t = 0.0

# ---------- 단계 ----------
func start_stage() -> void:
	board = Board.from_fen(run.start_fen())
	selected = -1
	targets.clear()
	last_move = ""
	moves_used = 0
	earned = 0
	queen_charge = 1
	seen.clear()
	tactics_seen.clear()
	eval_target = 0.0
	eval_mate = 0
	say("start")
	fx.emit("static", {"amt": 0.9})
	fx.emit("sfx", {"k": "static"})
	go_state(St.INTRO)

# ---------- 내 수 ----------
func click_square(i: int) -> void:
	if state == St.SHOP:
		shop_sel = i if run.army.has(i) else -1
		fx.emit("sfx", {"k": "click"})
		return
	if state != St.PLAY:
		return
	var p := board.sq[i]
	if selected >= 0:
		var to := Board.sq_name(i)
		for m in targets:
			if m.substr(2, 2) == to:
				_do_move(m, true)
				return
	if p != "" and Board.is_white(p):
		selected = i
		targets = board.legal_from(i)
		fx.emit("sfx", {"k": "click"})
	else:
		selected = -1
		targets.clear()

func _do_move(m: String, mine: bool) -> void:
	var from := Board.name_to_sq(m.substr(0, 2))
	var to := Board.name_to_sq(m.substr(2, 2))
	var cap := board.captured_by(m)
	var before := board.copy()
	anim = {"from": from, "to": to, "p": board.sq[from], "t": 0.0}
	board.play(m)
	last_move = m
	selected = -1
	targets.clear()
	if cap != "":
		fx.emit("shake", {"amt": 6.0 if mine else 9.0})
		fx.emit("sfx", {"k": "capture"})
		if mine:
			var v := run.on_capture(cap)
			earned += v
			fx.emit("pop", {"sq": to, "text": "+%d" % v})
			fx.emit("sfx", {"k": "coin", "delay": 0.12})
			if rng.randf() < 0.5:
				say("capture")
	else:
		fx.emit("sfx", {"k": "move"})
	if board.in_check():
		fx.emit("sfx", {"k": "check"})
		fx.emit("flash", {})
	if mine:
		moves_used += 1
		_monsters(m, cap != "")
		_tactics(before, m)
		var every := int(run.cfg("survive_every", 10))
		if every > 0 and moves_used % every == 0:
			_pay(-1, T.s("survive"), int(run.cfg("survive_bonus", 2)))
	# 검은 여왕: 단계마다 한 번, 상대가 체크가 아니면 한 번 더 둠
	if mine and board.sq[to].to_lower() == "w" and queen_charge > 0 and not board.in_check() \
			and not board.legal_moves().is_empty():
		queen_charge -= 1
		board.white_to_move = true
		board.ep = -1
		fx.emit("pop", {"sq": to, "text": T.s("again")})
		fx.emit("glow", {"amt": 0.8})
		go_state(St.PLAY)
		return
	_after_move(mine)

## 괴물 능력으로 더 잡은 것: 돈 · 연출
func _monsters(m: String, was_capture: bool) -> void:
	var hits := Monsters.after_move(board, m, was_capture)
	for h in hits:
		var v := run.on_capture(h[1])
		earned += v
		var label := T.s("fork") if board.sq[Board.name_to_sq(m.substr(2, 2))].to_lower() == "f" else T.s("pierce")
		fx.emit("pop", {"sq": h[0], "text": "%s +%d" % [label, v]})
		fx.emit("shake", {"amt": 12.0})
		fx.emit("static", {"amt": 0.35})
		fx.emit("sfx", {"k": "capture", "delay": 0.15})
		fx.emit("sfx", {"k": "coin", "delay": 0.3})
	if not hits.is_empty():
		say("losing")

## 전술 돈 (체크 · 포크 · 디스커버드)
func _tactics(before: Board, m: String) -> void:
	var pay := {"check": run.cfg("check", 1), "fork": run.cfg("fork", 3), "discover": run.cfg("discover", 3), "discover_check": run.cfg("discover_check", 5)}
	var k := 0
	for t in Tactics.after_move(before, board, m, pay, tactics_seen):
		_pay(t[2], T.s(t[0]), t[1], 0.12 * k)
		k += 1

func _pay(sq_i: int, label: String, n: int, delay: float = 0.0) -> void:
	run.add(n)
	earned += n
	fx.emit("pop", {"sq": sq_i, "text": "%s +%d" % [label, n], "delay": delay})
	fx.emit("sfx", {"k": "coin", "delay": 0.15 + delay})

func _after_move(mine: bool) -> void:
	if board.is_mate():
		_finish(mine, "mated")
		return
	if board.is_stalemate():
		_finish(false, "stalemate")
		return
	# 무승부 · 이길 길 없음 → 바로 끝냄 (11-29 사용자 "무승부 되는 상황이 되면 빨리 끝내는 거")
	if board.is_dead_draw():
		_finish(false, "dead_draw")
		return
	if board.only_king(true):
		_finish(false, "no_army")
		return
	var key := board.position_key()
	seen[key] = int(seen.get(key, 0)) + 1
	if seen[key] >= 3:
		_finish(false, "repetition")
		return
	if mine:
		go_state(St.THINK)
		engine.think(board.to_engine_fen())
	else:
		go_state(St.PLAY)

func _on_engine_move(m: String, cp: int, mate: int) -> void:
	if state != St.THINK:
		return
	eval_mate = mate
	eval_target = clampf(cp, -1500, 1500) if mate == 0 else (1500.0 if mate > 0 else -1500.0)
	if mate < 0 or cp < -300:
		if rng.randf() < 0.35:
			say("winning")
	elif mate > 0 or cp > 300:
		if rng.randf() < 0.35:
			say("losing")
	if m in board.legal_moves():
		_do_move(m, false)
	else:
		_random_move()

func _random_move() -> void:
	var ms := board.legal_moves()
	if ms.is_empty():
		return
	var caps := ms.filter(func(x: String) -> bool: return board.captured_by(x) != "")
	_do_move(caps[0] if not caps.is_empty() else ms[rng.randi_range(0, ms.size() - 1)], false)

func _finish(white_won: bool, reason: String) -> void:
	result_win = white_won
	result_reason = reason
	go_state(St.RESULT)
	if white_won:
		fx.emit("sfx", {"k": "win"})
		fx.emit("glow", {"amt": 1.0})
		say("end")
	else:
		fx.emit("sfx", {"k": "lose"})
		fx.emit("static", {"amt": 1.0})
		fx.emit("shake", {"amt": 14.0})
		say("lose")

# ---------- 버튼 ----------
func press(id: String) -> void:
	fx.emit("sfx", {"k": "click"})
	if id == "lang":
		T.lang = 1 - T.lang
		return
	match state:
		St.BOOT:
			if engine.available() or state_t > 8.0:
				start_stage()
		St.PLAY:
			if id == "resign":
				_finish(false, "resigned")
		St.RESULT:
			if result_win:
				go_state(St.END)
			else:
				run.lose()
				_open_shop()
		St.SHOP:
			if id.begins_with("up:") and shop_sel >= 0:
				if run.buy(id.substr(3), shop_sel):
					board = Board.from_fen(run.start_fen())
					fx.emit("sfx", {"k": "coin"})
					fx.emit("glow", {"amt": 0.6})
					fx.emit("pop", {"sq": shop_sel, "text": Pieces.name_of(run.army[shop_sel], T.lang)})
			elif id == "continue":
				start_stage()
		St.END:
			run = RunState.new(rng.randi())
			start_stage()

func _open_shop() -> void:
	board = Board.from_fen(run.start_fen())
	last_move = ""
	shop_sel = -1
	go_state(St.SHOP)
