class_name Game
extends Node
## 흐름: 켜기 → 도전 소개 → 두기 (16 대 16, 나 ↔ 기계) → 짐 (상점: 업그레이드 · 합체 → 다시 도전) / 이김 (끝).
## 규칙 판단은 Board · RunState · Monsters 에 묻는다. 여기는 순서 · 돈 · 연출 신호만 (능력 연출 = powers.gd).

signal fx(kind: String, data: Dictionary)   # shake · static · pop · sfx … (화면이 받음)

enum St { BOOT, INTRO, PLAY, THINK, RESULT, SHOP, END }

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
var earned := 0              # 이번 판에 번 돈
var banked := 0              # 이번 판에 저금한 돈 (지면 안 잃음)
var banks := 0               # 이번 판 저금 횟수
var caps_n := 0              # 이번 판 잡은 수 (눈덩이)
var lost := 0                # 이번 판 지고 잃은 돈
var comfort := 0             # 첫 판 위로금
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
	has_carry = not Save.get_carry().is_empty()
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
	tut.tick(dt)
	machine_shown += dt * 28.0
	eval_cp = lerpf(eval_cp, eval_target, minf(1.0, dt * 5.0))
	if not anim.is_empty():
		anim["t"] = minf(1.0, anim["t"] + dt * 7.0)
		if anim["t"] >= 1.0:
			anim = {}
	match state:
		St.INTRO:
			if state_t > (3.2 if not run.enemy_last.is_empty() else 1.6):
				go_state(St.PLAY)
				powers.show(Monsters.on_start(board), 1)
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
	menu.save_run("play")
	board = Board.from_fen(run.start_fen())
	var v := Pieces.build_engine(run.engine_codes())
	engine.set_variant(v[0], v[1])
	selected = -1
	inspect = -1
	targets.clear()
	last_move = ""
	moves_used = 0
	earned = 0
	banked = 0
	banks = 0
	caps_n = 0
	lost = 0
	comfort = 0
	broken.clear()
	resign_t = -1.0
	bonus = {}
	seen.clear()
	tactics_seen.clear()
	eval_target = 0.0
	eval_mate = 0
	say("start")
	money.on_start()
	fx.emit("static", {"amt": 0.9})
	fx.emit("sfx", {"k": "static"})
	go_state(St.INTRO)

# ---------- 내 수 ----------
func click_square(i: int) -> void:
	if state == St.SHOP:
		shop.click(i)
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
	inspect = -1
	anim = {"from": from, "to": to, "p": board.sq[from], "t": 0.0}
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
		fx.emit("sfx", {"k": "check"})
		fx.emit("flash", {})
	if not mine:
		if cap != "":
			money.lost_piece(to, cap)
		powers.show(Monsters.after_black(before, board, m), 1)
		_after_move(false)
		return
	var mult := 2 if mover == "seer" else 1
	var again := not bonus.is_empty()
	moves_used += 1
	tut.on_move()
	if cap != "":
		money.capture(to, cap, mover, mult, again)
		if rng.randf() < 0.5:
			say("capture")
	var evs := Monsters.after_white(before, board, m)
	powers.show(evs, mult)
	money.tactics(before, m, mover, mult)
	money.bank()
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
		engine.think(board.to_engine_fen(), Monsters.black_moves(board))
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
	var allowed := Monsters.black_moves(board)
	if not allowed.is_empty() and not m in allowed:
		_random_move()
	elif m in board.legal_moves() or m in board._pseudo():
		_do_move(m, false)
	else:
		_random_move()

func _random_move() -> void:
	var ms := Monsters.black_moves(board)
	if ms.is_empty():
		ms = board.legal_moves()
	if ms.is_empty():
		return
	var caps := ms.filter(func(x: String) -> bool: return board.captured_by(x) != "")
	_do_move(caps[0] if not caps.is_empty() else ms[rng.randi_range(0, ms.size() - 1)], false)

func _finish(white_won: bool, reason: String) -> void:
	result_win = white_won
	result_reason = reason
	bonus = {}
	if not white_won:
		money.on_loss()
	tut.on_result(white_won)
	broken = Charms.on_end(run, white_won)
	if logging:
		ev_log.append({"k": "end", "moves": moves_used, "win": white_won, "earned": earned, "banked": banked, "reason": reason})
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

func to_bank() -> int:
	return money.to_bank()

# ---------- 상점 (shop_flow.gd) ----------
func _open_shop() -> void:
	shop.open()

## 트리 맨 위 기물
func tree_top() -> String:
	if tree_root != "":
		return tree_root
	return run.army.get(shop_sel, "")
