class_name Game
extends Node
## 흐름: 켜기 → 도전 소개 → 두기 (16 대 16, 나 ↔ 기계) → 짐 (상점: 업그레이드 · 합체 → 다시 도전) / 이김 (끝).
## 규칙 판단은 Board · RunState · Monsters 에 묻는다. 여기는 순서 · 돈 · 연출 신호만 (능력 연출 = powers.gd).

signal fx(kind: String, data: Dictionary)   # shake · static · pop · sfx … (화면이 받음)

enum St { BOOT, INTRO, PLAY, THINK, RESULT, SHOP, END, GAMBLE }

var run: RunState
var board: Board
var engine: FishEngine
var rng := RandomNumberGenerator.new()
var state := St.BOOT
var state_t := 0.0
var selected := -1
var inspect := -1            # 오른쪽 설명에 보일 칸 (적 기물도)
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
var fuse := {}               # 합체 고르는 중: {"id", "core", "picks": [칸]}
var tree_root := ""          # 상점 진화 트리의 맨 위 ("" = 고른 칸의 기물)
var tree_node := ""          # 트리에서 누른 기물 ("" = 맨 위)
var earned := 0              # 이번 판에 번 돈 (대국 내기)
var caps_n := 0              # 이번 판 잡은 수 (눈덩이)
var resign_t := -1.0         # 기권 한 번 누른 때 (3초 안에 또 누르면 기권)
var broken: Array[String] = []   # 이번 판 끝에 사라진 부적 (시한폭탄)
var tactics_seen := {}       # 이번 판에 이미 돈 준 전술
var anim := {}               # {"from": i, "to": j, "p": 글자, "t": 0..1}
var engine_note := ""
var bonus := {}              # 한 번 더 두기: {"sq": 칸 (-1 = 아무 기물), "left": n, "caps": 잡는 수만}
var seen := {}               # 같은 판 몇 번 나왔나 (세 번 = 무승부)
var powers: Powers
var shop: ShopFlow
var tut: Tutorial
var money: MoneyFlow         # 판 안의 돈 (money_flow.gd)
var menu: MenuFlow           # 버튼 · 단축키 · 이어 하기 (menu_flow.gd)
var cheat: CheatFlow         # 판 중 사기 (cheat_flow.gd)
var machine: MachineFlow     # 엔진 일 · 기계 수 (machine_flow.gd)
var mission: MissionFlow     # 대국 내기 (mission_flow.gd)
var gamble: PinballFlow      # 아침 = 오른쪽 기계 (777 · 핀볼, pinball_flow.gd, 14차)
var lost_codes: Array = []   # 이번 판 잡힌 내 기물 → 다음 날 핀볼 장애물
var trophy_codes: Array = []  # 이번 판 잡은 기계 기물 이름 (쇠공에 새김)
var trophies := 0            # 이번 판 잡은 기계 기물 (폰 빼고) → 다음 날 공 +1
var last_moves := 0          # 지난 판 버틴 수 → 다음 날 레버
var resign_extra := 0        # 빨리 기권 → 장애물 +1
var broke := false           # 상납금을 못 내서 끝남 (END 화면)
var mods := {}               # 이번 판 가게 효과 (Store.on_start 가 꺼냄)
var shop_tab := "charm"      # (예전 상점 칸, 시험 호환)
var line: Array = []         # 이번 판 수 (기록용, PlayLog)
var eval_hist: Array = []    # 이번 판 평가 흐름 (주식 시세판)
var store_sel := ""          # 가게에서 누른 것 (설명)
var job := ""                # 엔진이 지금 하는 일: move 기계 수 · eval 평가 · hint 묻기
var machine_ms := 900        # 기계가 한 수에 생각하는 시간 (시험은 줄임)
var job_next: Array = []     # 엔진이 바쁠 때 기다리는 일 하나 [job, fen, moves, ms, variant]
var has_carry := false       # 하드 모드로 이어 갈 군대가 저장돼 있나
var ev_log: Array = []       # 돈 사건 기록 (시뮬레이션용, tests/econ.gd 가 켬)
var logging := false

func _ready() -> void:
	rng.seed = int(Time.get_unix_time_from_system())
	run = RunState.new(rng.randi())
	powers = Powers.new(self)
	shop = ShopFlow.new(self)
	tut = Tutorial.new(self)
	money = MoneyFlow.new(self)
	menu = MenuFlow.new(self)
	cheat = CheatFlow.new(self)
	machine = MachineFlow.new(self)
	mission = MissionFlow.new(self)
	gamble = PinballFlow.new(self)
	has_carry = not Save.get_carry().is_empty()
	engine = FishEngine.new()
	add_child(engine)
	engine.best_move.connect(machine.on_engine_move)
	engine.start()
	board = Board.from_fen(run.start_fen())
	say("boot")

func say(kind: String) -> void:
	machine_line = T.machine(kind, rng)
	machine_shown = 0.0

func _process(dt: float) -> void:
	state_t += dt
	tut.tick(dt)
	machine_shown += dt * 28.0
	eval_cp = lerpf(eval_cp, eval_target, minf(1.0, dt * 5.0))
	if not anim.is_empty():
		anim["t"] = minf(1.0, anim["t"] + dt * 7.0)
		if anim["t"] >= 1.0:
			anim = {}
	match state:
		St.GAMBLE:
			gamble.tick(dt)
		St.INTRO:
			if state_t > (3.2 if not run.enemy_last.is_empty() else 1.6):
				go_state(St.PLAY)
				powers.show(Monsters.on_start(board), 1)
		St.THINK:
			if cheat.jam and state_t > 0.7:
				# 잡음: TV 를 쳐서 기계가 아무 수나 둠
				cheat.jam = false
				_random_move(true)
			elif not engine.available() and state_t > 0.5 and not engine.busy():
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
	menu.save_run("play")
	# 가게에서 산 것을 꺼냄 + 빚 갚기
	var st0 := Store.on_start(run)
	mods = st0["mods"]
	run.tonight_now = Tonight.take(run)
	if not run.tonight_now.is_empty():
		mods["tonight"] = run.tonight_now
	run.stacks.erase("hot")
	board = Board.from_fen(run.start_fen(mods))
	cheat.reset()
	money.reset()
	eval_hist.clear()
	line.clear()
	selected = -1
	inspect = -1
	targets.clear()
	last_move = ""
	moves_used = 0
	lost_codes.clear()
	trophies = 0
	trophy_codes.clear()
	resign_extra = 0
	earned = 0
	caps_n = 0
	broken.clear()
	resign_t = -1.0
	bonus = {}
	if mods.has("double"):
		bonus = {"sq": -1, "left": 2, "caps": false}
	seen.clear()
	tactics_seen.clear()
	eval_mate = 0
	mission.reset()
	say("start")
	machine.start_notes(st0)
	analyze()
	fx.emit("static", {"amt": 0.9})
	fx.emit("sfx", {"k": "static"})
	fx.emit("channel", {"ch": 3})
	go_state(St.INTRO)

# ---------- 엔진 일 (machine_flow.gd) ----------
func ask(j: String, fen: String, moves: Array = [], ms: int = 900, variant: bool = false) -> void:
	machine.ask(j, fen, moves, ms, variant)

func analyze() -> void:
	machine.analyze()

func _random_move(pure: bool = false) -> void:
	machine.random_move(pure)

# ---------- 내 수 ----------
func click_square(i: int) -> void:
	if state == St.SHOP:
		shop.click(i)
		return
	if state == St.GAMBLE:
		gamble.click(i)
		return
	if state != St.PLAY:
		return
	if cheat.aim != "":
		cheat.aim_click(i)
		return
	var p := board.sq[i]
	if selected >= 0:
		var to := Board.sq_name(i)
		for m in targets:
			if m.substr(2, 2) == to:
				_do_move(m, true)
				return
		# 킹을 고르고 내 룩 (갈래) 을 누르면 그쪽으로 캐슬링 (12-01 사용자 "가끔 캐슬링이 안될 때가 있어")
		if board.sq[selected] == "K" and (i == 0 or i == 7):
			var cm := Board.sq_name(selected) + Board.sq_name(selected + (2 if i == 7 else -2))
			if cm in targets:
				_do_move(cm, true)
				return
	inspect = i if p != "" else -1
	if p != "" and Board.is_white(p) and (bonus.is_empty() or int(bonus["sq"]) < 0 or int(bonus["sq"]) == i):
		selected = i
		targets = powers.my_moves(i)
		fx.emit("sfx", {"k": "click"})
		tut.on_select()
	else:
		selected = -1
		targets.clear()

func _do_move(m: String, mine: bool) -> void:
	var from := Board.name_to_sq(m.substr(0, 2))
	var to := Board.name_to_sq(m.substr(2, 2))
	var cap := board.captured_by(m)
	var before := board.copy()
	var mover := board.sq[from].to_lower()
	if mine:
		cheat.push_hist()
	cheat.hint = ""
	inspect = -1
	anim = {"from": from, "to": to, "p": board.sq[from], "t": 0.0}
	line.append(m)
	board._apply(m)
	last_move = m
	selected = -1
	targets.clear()
	if cap != "":
		fx.emit("shake", {"amt": 6.0 if mine else 9.0})
		fx.emit("sfx", {"k": "capture"})
	else:
		fx.emit("sfx", {"k": "move"})
	if board.in_check():
		if mine:
			mission.on_check(to, mover)
		fx.emit("sfx", {"k": "check"})
		fx.emit("flash", {})
	if not mine:
		cheat.on_machine_move(from, to)
		if cap != "":
			money.lost_piece(to, cap)
			mission.on_lost(to, cap)
		powers.show(Monsters.after_black(before, board, m), 1)
		_after_move(false)
		return
	var mult := 2 if mover == "seer" else 1
	moves_used += 1
	tut.on_move()
	mission.on_my_move(mover)
	if cap != "":
		money.capture(to, cap, mover)
		mission.on_capture(to, cap, mover)
		if rng.randf() < 0.5:
			say("capture")
	var evs := Monsters.after_white(before, board, m)
	powers.show(evs, mult)
	money.tactics(before, m)
	powers.update_bonus(evs, to)
	if not bonus.is_empty():
		board.white_to_move = true
		board.ep = -1
		fx.emit("pop", {"sq": to, "text": T.s("again")})
		fx.emit("glow", {"amt": 0.8})
		if not _check_end(true):
			go_state(St.PLAY)
		return
	_after_move(true)

## 판이 끝났나 (끝났으면 true)
func _check_end(mine: bool) -> bool:
	# (킹은 잡지 않음: 내 차례에 기계 킹이 노려져 있어도 그냥 두고, 이기는 건 메이트로만)
	if board.king_sq(false) < 0:
		_finish(true, "king_taken")
		return true
	if board.is_mate():
		if not mine and cheat.try_rewind():
			return true
		_finish(mine, "mated")
		return true
	if board.is_stalemate():
		_finish(false, "stalemate")
		return true
	# 무승부 · 이길 길 없음 → 바로 끝냄 (11-29 사용자 "무승부 되는 상황이 되면 빨리 끝내는 거")
	if board.is_dead_draw():
		_finish(false, "dead_draw")
		return true
	if board.only_king(true):
		_finish(false, "no_army")
		return true
	return false

func _after_move(mine: bool) -> void:
	if _check_end(mine):
		return
	var key := board.position_key()
	seen[key] = int(seen.get(key, 0)) + 1
	if seen[key] >= 3:
		_finish(false, "repetition")
		return
	if mine and Monsters.skip_turn(board, moves_used, int(run.cfg("clock_every", 20))):
		board.white_to_move = true
		board.ep = -1
		fx.emit("pop", {"sq": board.sq.find("CLOCK"), "text": T.s("skip")})
		fx.emit("static", {"amt": 0.6})
		go_state(St.PLAY)
		return
	if mine:
		go_state(St.THINK)
		if not cheat.jam:
			ask("move", board.to_engine_fen(), Monsters.black_moves(board), machine.move_ms())
	else:
		go_state(St.PLAY)

## 판이 끝나도 잠깐 판을 그대로 보여 줌 (12-01 사용자 "체크메이트 당할 때 순식간에 화면 전환돼서 상대가 어떤 수 뒀는지가 안보여")
var end_hold := 2.4
func result_hold() -> bool:
	return state == St.RESULT and state_t < end_hold and result_reason in ["mated", "stalemate", "repetition", "dead_draw", "no_army"]

func _finish(white_won: bool, reason: String) -> void:
	result_win = white_won
	result_reason = reason
	last_moves = moves_used
	# 빨리 기권 (15수 전) = 항복의 대가: 남은 기물 중 가장 비싼 것도 장애물로 (💡)
	if reason == "resigned" and moves_used < 15:
		resign_extra = 1
		var best := ""
		for i in 64:
			var p := board.sq[i]
			if p != "" and Board.is_white(p) and p != "K" and (best == "" or Pieces.value(p) > Pieces.value(best)):
				best = p
		if best != "":
			lost_codes.append(best.to_lower())
	bonus = {}
	# 미션 끝 (판 끝 · 버티기 성공, 남은 줄 실패 · 저주 벌금) → 지면 잃는 돈 · 위로금
	mission.on_end(white_won, reason)
	if not white_won:
		money.on_loss()
	tut.on_result(white_won)
	PlayLog.game_end(self, white_won, reason)
	if logging:
		ev_log.append({"k": "end", "moves": moves_used, "win": white_won, "earned": earned, "reason": reason})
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

# ---------- 버튼 · 돈 (menu_flow.gd · money_flow.gd) ----------
func press(id: String) -> void:
	menu.press(id)

func back() -> void:
	menu.back()

func key_next() -> void:
	menu.key_next()

func hard_unlocked() -> bool:
	return menu.hard_unlocked()

# ---------- 상점 (shop_flow.gd) ----------
func _open_shop() -> void:
	shop.open()

## 트리 맨 위 기물
func tree_top() -> String:
	if tree_root != "":
		return tree_root
	return run.army.get(shop_sel, "")
