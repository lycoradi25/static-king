class_name Powers
extends RefCounted
## 괴물 능력이 일으킨 일 (Monsters 의 event) → 돈 · 글 · 흔들림. 규칙은 판단하지 않고 보여 주기만.
## 아래쪽: 한 번 더 두기 (bonus) · 누르는 능력 (핵폭탄 · 블랙홀) 흐름.

var game: Game

func _init(g: Game) -> void:
	game = g

## mult = 돈 배수 (점술사 ×2). big = 큰 능력 (화면 크게 흔듦)
func show(evs: Array, mult: int = 1, big: bool = false) -> void:
	var k := 0
	var kills := 0
	for e in evs:
		var d := 0.12 * k
		match e["k"]:
			"kill":
				var v := Pieces.value(e["p"]) * mult
				if e.get("half", false):
					v = int(ceil(v / 2.0))
				if game.logging:
					game.ev_log.append({"k": "cap", "v": v, "mover": "", "look": "", "moves": game.moves_used, "again": not game.bonus.is_empty(), "power": true, "eval": game.eval_target})
				# 능력으로 잡음 (13차: 대국에서는 돈 없음). 주간 미션 "잡기" 에는 셈 (12-01)
				game.caps_n += 1
				if str(e["p"]) != "" and not Board.is_white(str(e["p"])):
					game.mission.on_capture(int(e["sq"]), str(e["p"]), "")
				_pop(e["sq"], T.s(e["label"]), d)
				game.fx.emit("sfx", {"k": "capture", "delay": 0.1 + d})
				kills += 1
			"stun":
				_pop(e["sq"], T.s("stun"), d)
			"save":
				_pop(e["sq"], T.s(e["label"]), d)
				game.fx.emit("glow", {"amt": 0.7})
			"spawn":
				_pop(e["sq"], "+" + Pieces.name_of(e["p"], T.lang), d)
			"grow", "note":
				_pop(e["sq"], T.s(e["label"]), d)
			_:
				continue
		k += 1
	if kills > 0 or big:
		game.fx.emit("shake", {"amt": 12.0 + 3.0 * kills})
		game.fx.emit("static", {"amt": 0.35 + 0.1 * kills})
		game.say("losing")
	if big or kills >= 3:
		game.fx.emit("flash", {})
		game.machine_line = T.s("no_rule")
		game.machine_shown = 0.0

func _pop(sq_i: int, text: String, delay: float) -> void:
	game.fx.emit("pop", {"sq": sq_i, "text": text, "delay": delay})

# ---------- 한 번 더 두기 · 누르는 능력 (game.gd 에서 옮김) ----------
## 이 칸 내 기물이 지금 둘 수 있는 수 (한 번 더 두기 중이면 잡는 수만 등)
func my_moves(i: int) -> Array[String]:
	# 킹은 잡는 게 아니라 메이트로 이김 (대포가 처음부터 킹을 노릴 수 있음)
	var ms: Array[String] = []
	# 첫 수에는 잡기 없음 (12-01 기록: 폰에서 키운 대포가 첫 수에 d2 → d8 로 퀸을 잡음, 💡 data/pinball.cfg [game])
	var no_cap := game.moves_used == 0 and Pinball.num("game", "first_no_capture", 1.0) > 0.0
	for m in game.board.legal_from(i):
		var c := game.board.captured_by(m)
		if no_cap and c != "":
			continue
		if c != "k" and (game.bonus.is_empty() or not game.bonus["caps"] or c != ""):
			ms.append(m)
	return ms

## 한 번 더 두기: 새로 생기거나 하나 줄이고, 둘 수가 없으면 끝
func update_bonus(evs: Array, to: int) -> void:
	if not game.bonus.is_empty():
		game.bonus["left"] = int(game.bonus["left"]) - 1
		if int(game.bonus["sq"]) >= 0:
			game.bonus["sq"] = to
	else:
		for e in evs:
			if e["k"] == "again":
				game.bonus = {"sq": e["sq"] if int(e["sq"]) < 0 else to, "left": e["n"], "caps": e["caps"]}
				break
	if game.bonus.is_empty():
		return
	var ok := int(game.bonus["left"]) > 0 and not game.board.in_check()
	if ok:
		var w := game.board.copy()
		w.white_to_move = true
		w.ep = -1
		var any := false
		for mv in w.legal_moves():
			var f := Board.name_to_sq(mv.substr(0, 2))
			if (int(game.bonus["sq"]) < 0 or f == int(game.bonus["sq"])) and (not game.bonus["caps"] or w.captured_by(mv) != "") and w.captured_by(mv).to_lower() != "k":
				any = true
				break
		ok = any
	if not ok:
		game.bonus = {}

## 한 번 더 두기를 그만둠 (넘기기 버튼)
func end_bonus() -> void:
	game.bonus = {}
	game.selected = -1
	game.targets.clear()
	game.board.white_to_move = false
	game._after_move(true)

## 누르는 능력 (핵폭탄 · 블랙홀): 한 수를 씀
func use_power() -> void:
	if game.selected < 0 or not Monsters.can_press(game.board, game.selected) or not game.bonus.is_empty():
		return
	var evs := Monsters.press(game.board, game.selected)
	show(evs, 1, true)
	game.moves_used += 1
	game.selected = -1
	game.targets.clear()
	game.board.white_to_move = false
	game.board.ep = -1
	game._after_move(true)
