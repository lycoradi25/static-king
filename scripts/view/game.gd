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
var tactics_seen := {}       # 이번 판에 이미 돈 준 전술
var anim := {}               # {"from": i, "to": j, "p": 글자, "t": 0..1}
var engine_note := ""
var bonus := {}              # 한 번 더 두기: {"sq": 칸 (-1 = 아무 기물), "left": n, "caps": 잡는 수만}
var seen := {}               # 같은 판 몇 번 나왔나 (세 번 = 무승부)
var powers: Powers

func _ready() -> void:
	rng.seed = int(Time.get_unix_time_from_system())
	run = RunState.new(rng.randi())
	powers = Powers.new(self)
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
	board = Board.from_fen(run.start_fen())
	var v := Pieces.build_engine(run.engine_codes())
	engine.set_variant(v[0], v[1])
	selected = -1
	inspect = -1
	targets.clear()
	last_move = ""
	moves_used = 0
	earned = 0
	bonus = {}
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
		_shop_click(i)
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
		targets = my_moves(i)
		fx.emit("sfx", {"k": "click"})
	else:
		selected = -1
		targets.clear()

## 이 칸 내 기물이 지금 둘 수 있는 수 (한 번 더 두기 중이면 잡는 수만 등)
func my_moves(i: int) -> Array[String]:
	# 킹은 잡는 게 아니라 메이트로 이김 (대포가 처음부터 킹을 노릴 수 있음)
	var ms: Array[String] = []
	for m in board.legal_from(i):
		var c := board.captured_by(m)
		if c != "k" and (bonus.is_empty() or not bonus["caps"] or c != ""):
			ms.append(m)
	return ms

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
		powers.show(Monsters.after_black(before, board, m), 1)
		_after_move(false)
		return
	var mult := 2 if mover == "seer" else 1
	moves_used += 1
	if cap != "":
		_pay(to, "", Pieces.value(cap) * mult)
		if rng.randf() < 0.5:
			say("capture")
	var evs := Monsters.after_white(before, board, m)
	powers.show(evs, mult)
	_tactics(before, m, mover, mult)
	var every := int(run.cfg("survive_every", 10))
	if every > 0 and moves_used % every == 0:
		_pay(-1, T.s("survive"), int(run.cfg("survive_bonus", 2)))
	_update_bonus(evs, to)
	if not bonus.is_empty():
		board.white_to_move = true
		board.ep = -1
		fx.emit("pop", {"sq": to, "text": T.s("again")})
		fx.emit("glow", {"amt": 0.8})
		if not _check_end(true):
			go_state(St.PLAY)
		return
	_after_move(true)

## 한 번 더 두기: 새로 생기거나 하나 줄이고, 둘 수가 없으면 끝
func _update_bonus(evs: Array, to: int) -> void:
	if not bonus.is_empty():
		bonus["left"] = int(bonus["left"]) - 1
		if int(bonus["sq"]) >= 0:
			bonus["sq"] = to
	else:
		for e in evs:
			if e["k"] == "again":
				bonus = {"sq": e["sq"] if int(e["sq"]) < 0 else to, "left": e["n"], "caps": e["caps"]}
				break
	if bonus.is_empty():
		return
	var ok := int(bonus["left"]) > 0 and not board.in_check()
	if ok:
		var w := board.copy()
		w.white_to_move = true
		w.ep = -1
		var any := false
		for mv in w.legal_moves():
			var f := Board.name_to_sq(mv.substr(0, 2))
			if (int(bonus["sq"]) < 0 or f == int(bonus["sq"])) and (not bonus["caps"] or w.captured_by(mv) != "") and w.captured_by(mv).to_lower() != "k":
				any = true
				break
		ok = any
	if not ok:
		bonus = {}

## 한 번 더 두기를 그만둠 (넘기기 버튼)
func end_bonus() -> void:
	bonus = {}
	selected = -1
	targets.clear()
	board.white_to_move = false
	_after_move(true)

## 전술 돈 (체크 · 포크 · 디스커버드). 점술사 ×2 · 여제 체크 ×3
func _tactics(before: Board, m: String, mover: String, mult: int) -> void:
	var pay := {"check": run.cfg("check", 1), "fork": run.cfg("fork", 3), "discover": run.cfg("discover", 3), "discover_check": run.cfg("discover_check", 5)}
	var k := 0
	for t in Tactics.after_move(before, board, m, pay, tactics_seen):
		var n: int = t[1] * mult
		if mover == "tsarina" and t[0] in ["check", "disc_check"]:
			n *= 3
		_pay(t[2], T.s(t[0]), n, 0.12 * k)
		k += 1

func _pay(sq_i: int, label: String, n: int, delay: float = 0.0) -> void:
	if n <= 0:
		return
	run.add(n)
	earned += n
	fx.emit("pop", {"sq": sq_i, "text": ("%s +%d" % [label, n]).strip_edges(), "delay": delay})
	fx.emit("sfx", {"k": "coin", "delay": 0.15 + delay})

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

## 누르는 능력 (핵폭탄 · 블랙홀): 한 수를 씀
func use_power() -> void:
	if selected < 0 or not Monsters.can_press(board, selected) or not bonus.is_empty():
		return
	var evs := Monsters.press(board, selected)
	powers.show(evs, 1, true)
	moves_used += 1
	selected = -1
	targets.clear()
	board.white_to_move = false
	board.ep = -1
	_after_move(true)

# ---------- 버튼 ----------
func press(id: String) -> void:
	if id == "noop":
		return
	fx.emit("sfx", {"k": "click"})
	if id == "lang":
		T.lang = 1 - T.lang
		return
	match state:
		St.BOOT:
			if engine.available() or state_t > 8.0:
				if id == "new_hard" and hard_unlocked():
					run.set_hard()
				start_stage()
		St.PLAY:
			match id:
				"resign": _finish(false, "resigned")
				"skip": end_bonus()
				"power": use_power()
		St.RESULT:
			if result_win:
				Save.set_flag("hard_cleared" if run.hard else "cleared")
				go_state(St.END)
			else:
				run.lose()
				_open_shop()
		St.SHOP:
			_shop_press(id)
		St.END:
			if id == "new_hard" or id == "new_normal":
				run = RunState.new(rng.randi())
				if id == "new_hard":
					run.set_hard()
				start_stage()

## 엔딩을 봤나 (= 하드 모드가 열림)
func hard_unlocked() -> bool:
	return Save.get_flag("cleared") or Save.get_flag("hard_cleared")

# ---------- 상점 ----------
func _open_shop() -> void:
	board = Board.from_fen(run.start_fen())
	last_move = ""
	shop_sel = -1
	fuse = {}
	go_state(St.SHOP)

func _shop_click(i: int) -> void:
	fx.emit("sfx", {"k": "click"})
	if not fuse.is_empty():
		var picks: Array = fuse["picks"]
		if i in picks:
			picks.erase(i)
		elif run.can_pick(fuse["id"], fuse["core"], picks, i):
			picks.append(i)
		return
	shop_sel = i if run.army.has(i) else -1
	tree_root = ""
	tree_node = ""

func _shop_press(id: String) -> void:
	if id.begins_with("node:"):
		var code := id.substr(5)
		tree_node = code
		# 처음 기물 (예: 폰 → 나이트) 은 접혀 있음 → 누르면 그 기물부터 나무를 다시 그림
		if Pieces.tier(code) == 0 and code != tree_top():
			tree_root = code
		return
	if id == "tree_back":
		tree_root = ""
		tree_node = ""
		return
	if id == "tree_close":
		shop_sel = -1
		tree_root = ""
		tree_node = ""
		return
	if id.begins_with("up:") and shop_sel >= 0:
		if run.buy(id.substr(3), shop_sel):
			_bought(shop_sel)
	elif id.begins_with("fuse:") and shop_sel >= 0:
		fuse = {"id": id.substr(5), "core": shop_sel, "picks": []}
		# 재료가 하나뿐인 칸은 미리 골라 둠 (같은 재료가 딱 필요한 만큼 있을 때)
		for m in run.mats(fuse["id"]):
			var have: Array[int] = []
			for i in run.army:
				if i != shop_sel and run.army[i] == m:
					have.append(i)
			if have.size() == run.mats(fuse["id"]).count(m):
				for i in have:
					if not i in fuse["picks"]:
						fuse["picks"].append(i)
	elif id == "fuse_ok" and not fuse.is_empty():
		if run.fuse(fuse["id"], fuse["core"], fuse["picks"]):
			var core: int = fuse["core"]
			fuse = {}
			fx.emit("shake", {"amt": 12.0})
			fx.emit("static", {"amt": 0.8})
			_bought(core)
	elif id == "fuse_cancel":
		fuse = {}
	elif id == "continue":
		fuse = {}
		start_stage()

## 트리 맨 위 기물
func tree_top() -> String:
	if tree_root != "":
		return tree_root
	return run.army.get(shop_sel, "")

func _bought(i: int) -> void:
	tree_root = ""
	tree_node = ""
	board = Board.from_fen(run.start_fen())
	fx.emit("sfx", {"k": "coin"})
	fx.emit("glow", {"amt": 0.6})
	fx.emit("pop", {"sq": i, "text": Pieces.name_of(run.army[i], T.lang)})
