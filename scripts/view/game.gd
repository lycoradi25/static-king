class_name Game
extends Node
## 흐름: 켜기 → 첫 기물 고르기 → 단계 소개 → 두기 (나 ↔ 기계) → 이김 (기물 고르기 → 상점 → 다음 단계)
##       / 짐 (남길 것 고르기 → 기물 고르기 → 상점 → 1단계).
## 규칙 판단은 Board · RunState 에 묻는다. 여기는 순서 · 연출 신호만.

signal fx(kind: String, data: Dictionary)   # shake · static · pop · sfx … (화면이 받음)

enum St { BOOT, INTRO, PLAY, THINK, RESULT, KEEP, PICK, SHOP, END }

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
var offers: Array[String] = []
var picks: Array[String] = []   # 공짜로 고를 기물 묶음
var bought: Array[String] = []
var keep_pick: Array[String] = []
var anim := {}               # {"from": i, "to": j, "p": 글자, "t": 0..1}
var engine_note := ""
var queen_charge := 1        # 검은 여왕 두 번 두기 (단계마다 1)
var seen := {}               # 같은 판 몇 번 나왔나 (세 번 = 무승부)

func _ready() -> void:
	rng.seed = int(Time.get_unix_time_from_system())
	run = RunState.new(rng.randi())
	engine = FishEngine.new()
	add_child(engine)
	engine.best_move.connect(_on_engine_move)
	engine.start()
	board = Board.from_fen(run.stage_fen(1))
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
	board = Board.from_fen(run.stage_fen(run.stage))
	selected = -1
	targets.clear()
	last_move = ""
	moves_used = 0
	queen_charge = 1
	seen.clear()
	eval_target = 0.0
	eval_mate = 0
	say("start")
	fx.emit("static", {"amt": 0.9})
	fx.emit("sfx", {"k": "static"})
	go_state(St.INTRO)

func moves_left() -> int:
	return int(run.stage_value(run.stage, "moves", 60)) - moves_used

# ---------- 내 수 ----------
func click_square(i: int) -> void:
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
	# 검은 여왕: 단계마다 한 번, 상대가 체크가 아니면 한 번 더 둠
	if mine and board.sq[to].to_lower() == "w" and queen_charge > 0 and not board.in_check() \
			and not board.legal_moves().is_empty() and moves_left() > 0:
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
		var label := T.s("fork") if board.sq[Board.name_to_sq(m.substr(2, 2))].to_lower() == "f" else T.s("pierce")
		fx.emit("pop", {"sq": h[0], "text": "%s +%d" % [label, v]})
		fx.emit("shake", {"amt": 12.0})
		fx.emit("static", {"amt": 0.35})
		fx.emit("sfx", {"k": "capture", "delay": 0.15})
		fx.emit("sfx", {"k": "coin", "delay": 0.3})
	if not hits.is_empty():
		say("losing")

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
		if moves_left() <= 0:
			_finish(false, "out_of_moves")
			return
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
		say("win" if run.stage < run.stage_count() else "end")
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
				_open_pick()
		St.RESULT:
			if result_win:
				var bonus := run.on_win()
				fx.emit("pop", {"sq": -1, "text": "+%d" % bonus})
				if run.finished():
					go_state(St.END)
				else:
					_open_pick()
			else:
				keep_pick.clear()
				if run.owned().is_empty():
					run.lose([])
					_open_pick()
				else:
					go_state(St.KEEP)
		St.KEEP:
			if id.begins_with("keep:"):
				var item := id.substr(5)
				if item in keep_pick:
					keep_pick.erase(item)
				elif keep_pick.size() < run.keep_slots():
					keep_pick.append(item)
			elif id == "confirm":
				run.lose(keep_pick)
				_open_pick()
		St.PICK:
			if id.begins_with("pick:"):
				run.take(picks[int(id.substr(5))])
				fx.emit("sfx", {"k": "coin"})
				fx.emit("glow", {"amt": 0.5})
				board = Board.from_fen(run.stage_fen(run.stage))
				if run.coins > 0:
					_open_shop()
				else:
					start_stage()
		St.SHOP:
			if id.begins_with("buy:"):
				var item2 := id.substr(4)
				if run.buy(item2):
					board = Board.from_fen(run.stage_fen(run.stage))
					bought.append(item2)
					offers.erase(item2)
					fx.emit("sfx", {"k": "coin"})
					fx.emit("glow", {"amt": 0.5})
			elif id == "reroll" and run.coins >= run.reroll_price():
				run.coins -= run.reroll_price()
				offers = run.roll_offers()
			elif id == "continue":
				start_stage()
		St.END:
			run = RunState.new(rng.randi())
			start_stage()

func _open_pick() -> void:
	picks = run.pick_offers()
	board = Board.from_fen(run.stage_fen(run.stage))
	go_state(St.PICK)

func _open_shop() -> void:
	offers = run.roll_offers()
	bought.clear()
	board = Board.from_fen(run.stage_fen(run.stage))
	go_state(St.SHOP)
