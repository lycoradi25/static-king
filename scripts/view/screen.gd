class_name TvScreen
extends Control
## TV 화면 속 (640×480): 판 · 평가 막대 · 글 · 결과. 오른쪽 칸 (설명 · 상점 · 진화 트리) = side.gd.
## 그리기만 하고, 눌림은 Game 에 넘김. 기물은 눌러서 두기 · 끌어서 두기 둘 다 됨.

const W := 640
const H := 480
const SQ := 48
const BX := 48
const BY := 48

const C_BG := Color(0.035, 0.06, 0.05)
const C_LIGHT := Color(0.50, 0.56, 0.42)
const C_DARK := Color(0.20, 0.30, 0.23)
const C_TEXT := Color(0.80, 0.95, 0.82)
const C_DIM := Color(0.45, 0.60, 0.50)
const C_ACCENT := Color(1.0, 0.78, 0.35)
const C_RED := Color(1.0, 0.33, 0.28)
const C_WHITE_P := Color(0.97, 0.93, 0.82)
const C_BLACK_P := Color(0.12, 0.07, 0.08)
const C_TUT := Color(0.55, 0.85, 1.0)      # 튜토리얼 글 · 반짝임

var game: Game
var piece_font: Font
var ui_font: Font
var _buttons: Array = []     # [Rect2, id]
var pops: Array = []          # {pos, text, t}
var flash := 0.0
var hover := Vector2(-1, -1)
var drag_from := -1           # 끌기 시작한 칸
var drag_start := Vector2()
var dragging := false
const HOLD := 0.45            # 트리 기물을 이만큼 누르고 있으면 사기 (휴대폰 · 터치, 11-30)
var hold_id := ""
var hold_t := 0.0
var hold_rect := Rect2()

func _ready() -> void:
	size = Vector2(W, H)
	piece_font = load("res://assets/fonts/DejaVuSans.ttf")
	ui_font = load("res://assets/fonts/Galmuri11-Bold.ttf")

func _process(dt: float) -> void:
	flash = maxf(0.0, flash - dt * 3.0)
	for p in pops:
		p["t"] += dt
	pops = pops.filter(func(p: Dictionary) -> bool: return p["t"] < 1.2)
	if hold_id != "":
		hold_t += dt
		if hold_t >= HOLD:
			var code := hold_id.substr(5)
			hold_id = ""
			game.press("buynode:" + code)
	queue_redraw()

func add_pop(sq_i: int, text: String) -> void:
	var pos := Vector2(W - 100, 24) if sq_i < 0 else sq_center(sq_i)
	pops.append({"pos": pos, "text": text, "t": 0.0})

func sq_rect(i: int) -> Rect2:
	var f := i % 8
	var r := i / 8
	return Rect2(BX + f * SQ, BY + (7 - r) * SQ, SQ, SQ)

func sq_center(i: int) -> Vector2:
	return sq_rect(i).get_center()

func board_sq(pos: Vector2) -> int:
	if not Rect2(BX, BY, SQ * 8, SQ * 8).has_point(pos):
		return -1
	return int((pos.x - BX) / SQ) + (7 - int((pos.y - BY) / SQ)) * 8

## dbl = 두 번 누르기 (트리 기물 = 바로 사기)
func click(pos: Vector2, dbl := false) -> void:
	for b in _buttons:
		if (b[0] as Rect2).has_point(pos):
			var id: String = b[1]
			if dbl and id.begins_with("node:"):
				game.press("buynode:" + id.substr(5))
			elif not dbl or not id.begins_with("node:"):
				game.press(id)
				# 길게 누르기 = 사기 (터치에는 두 번 누르기가 어려움)
				if id.begins_with("node:"):
					hold_id = id
					hold_t = 0.0
					hold_rect = b[0]
			return
	if game.state == Game.St.BOOT or game.state == Game.St.RESULT:
		game.press("any")
		return
	var i := board_sq(pos)
	if i >= 0:
		game.click_square(i)
		# 내 기물을 잡았으면 끌 수 있음 (놓은 칸으로 둠)
		if game.state == Game.St.PLAY and game.selected == i:
			drag_from = i
			drag_start = pos
			dragging = false

func motion(pos: Vector2) -> void:
	hover = pos
	if hold_id != "" and not hold_rect.grow(4).has_point(pos):
		hold_id = ""
	if drag_from >= 0 and pos.distance_to(drag_start) > 6.0:
		dragging = true

func release(pos: Vector2) -> void:
	hold_id = ""
	if drag_from >= 0 and dragging:
		var i := board_sq(pos)
		if i >= 0 and i != drag_from and game.selected == drag_from:
			game.click_square(i)
	drag_from = -1
	dragging = false

## 여러 줄 글 (폭 안에서 줄 바꿈). 돌려줌 = 쓴 높이
func para(pos: Vector2, s: String, sz: int, col: Color, width: float, max_lines: int = -1) -> float:
	if s == "":
		return 0.0
	draw_multiline_string(ui_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, width, sz, max_lines, col)
	var h := ui_font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, width, sz, max_lines).y
	return h

# ---------- 그리기 ----------
func txt(pos: Vector2, s: String, sz: int = 11, col: Color = C_TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, width: float = -1) -> void:
	draw_string(ui_font, pos, s, align, width, sz, col)

func button(r: Rect2, label: String, id: String, enabled := true, sz := 11) -> void:
	var hot := r.has_point(hover) and enabled
	draw_rect(r, Color(0.08, 0.16, 0.12) if not hot else Color(0.16, 0.30, 0.22))
	draw_rect(r, C_TEXT if enabled else C_DIM, false, 1.0)
	txt(Vector2(r.position.x, r.position.y + r.size.y / 2 + sz / 2.0 - 1), label, sz, C_TEXT if enabled else C_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if game != null and id != "" and id == game.tut.btn():
		draw_rect(r.grow(3), Color(C_TUT, 0.5 + 0.5 * sin(game.state_t * 6.0)), false, 2.0)
	_buttons.append([r, id])

func _draw() -> void:
	_buttons.clear()
	draw_rect(Rect2(0, 0, W, H), C_BG)
	if game == null:
		return
	match game.state:
		Game.St.BOOT:
			_draw_boot()
		Game.St.END:
			_draw_end()
		_:
			_draw_top()
			_draw_board()
			if game.state != Game.St.GAMBLE:
				_draw_eval()
			_draw_side()
			_draw_machine()
			match game.state:
				Game.St.INTRO: _draw_intro()
				Game.St.RESULT:
					if game.result_hold():
						_draw_mate_banner()
					else:
						_draw_result()
	for p in pops:
		var a: float = 1.0 - p["t"] / 1.2
		txt(p["pos"] + Vector2(-80, -10 - p["t"] * 40.0), p["text"], 16, Color(C_ACCENT, a), HORIZONTAL_ALIGNMENT_CENTER, 160)
	if hold_id != "" and hold_t > 0.1:
		# 길게 누르는 중: 기물 아래 막대가 차오름
		var hr := hold_rect
		draw_rect(Rect2(hr.position.x, hr.end.y + 1, hr.size.x * minf(1.0, hold_t / HOLD), 3), C_ACCENT)
	if flash > 0.0:
		draw_rect(Rect2(0, 0, W, H), Color(1, 0.3, 0.25, flash * 0.25))
	button(Rect2(W - 44, H - 26, 36, 18), T.s("lang"), "lang")

func _draw_boot() -> void:
	var t := game.state_t
	txt(Vector2(0, 200), T.s("title"), 44, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, W)
	draw_string(piece_font, Vector2(0, 252), "♔   vs   ♚♛♜♝♞♟", HORIZONTAL_ALIGNMENT_CENTER, W, 26, C_DIM)
	var eng_ok := game.engine.available()
	var line := T.s("press") if eng_ok else (game.engine_note if game.engine_note != "" else T.s("warming"))
	if fmod(t, 1.0) < 0.7 or not eng_ok:
		txt(Vector2(0, 320), line, 11, C_ACCENT if eng_ok else C_DIM, HORIZONTAL_ALIGNMENT_CENTER, W)
	var y := 350.0
	if game.menu.can_resume() and (eng_ok or t > 8.0):
		# 이어 하기 (11-30): 빈 곳 · 스페이스도 이어 하기
		var gn := int((game.menu.saved.get("run", {}) as Dictionary).get("games", 1))
		button(Rect2(W / 2 - 90, y, 180, 26), T.s("resume") % gn, "resume", true, 12)
		button(Rect2(W / 2 - 60, y + 32, 120, 20), T.s("new_run"), "new_run")
		y += 62
	if game.hard_unlocked() and (eng_ok or t > 8.0):
		button(Rect2(W / 2 - 80, y, 160, 24), T.s("carry_on") if game.has_carry else T.s("new_hard"), "new_hard")
	_draw_machine()

## 엔딩: 기계를 한 번 이기면 끝 → 하드 모드가 열림 (11-29 사용자)
func _draw_end() -> void:
	if game.broke:
		txt(Vector2(0, 150), T.s("broke_sub"), 14, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, W)
		txt(Vector2(0, 200), T.s("broke_title"), 33, C_RED, HORIZONTAL_ALIGNMENT_CENTER, W)
		txt(Vector2(0, 246), T.s("broke_line") % [game.run.games, game.mission.tribute_amount(), game.run.coins], 12, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, W)
		button(Rect2(W / 2 - 70, 300, 140, 28), T.s("new_normal"), "new_normal")
		_draw_machine()
		return
	txt(Vector2(0, 130), T.s("ending"), 16, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, W)
	txt(Vector2(0, 185), T.s("hard_title") if game.run.hard else T.s("end_title"), 33, C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, W)
	txt(Vector2(0, 230), T.s("end_tries") % game.run.games, 11, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, W)
	if not game.run.hard:
		txt(Vector2(0, 256), T.s("hard_open"), 11, C_RED, HORIZONTAL_ALIGNMENT_CENTER, W)
	button(Rect2(W / 2 - 150, 300, 140, 28), T.s("new_hard"), "new_hard")
	button(Rect2(W / 2 + 10, 300, 140, 28), T.s("new_normal"), "new_normal")
	_draw_machine()

func _draw_top() -> void:
	var rs := game.run
	txt(Vector2(BX, 30), "%s%s %d  ·  %s %d" % ["[%s] " % T.s("hard") if rs.hard else "", T.s("game_n"), rs.games, T.s("upgrades_n"), rs.bought], 11, C_RED if rs.hard else C_TEXT)
	txt(Vector2(448, 30), "%s  ● %d" % [T.s("coins"), rs.coins], 11, C_ACCENT)
	# 상납금: 남은 날 · 모자람 경고 (빨강)
	var sh := Tribute.short(rs.games, rs.coins)
	var tl := Tribute.days_left(rs.games)
	txt(Vector2(BX + 190, 30), (T.s("tribute_tonight") % Tribute.this_week(rs.games)) if tl == 0 else (T.s("tribute_in") % [tl, Tribute.this_week(rs.games)]), 11, C_RED if sh > 0 else C_DIM)
	var ch := 1 if game.state == Game.St.GAMBLE else (2 if game.state == Game.St.SHOP else 3)
	txt(Vector2(W - 70, 30), "CH %d" % ch, 11, C_DIM)

func _draw_board() -> void:
	var b := game.board
	for i in 64:
		var r := sq_rect(i)
		var light := (i % 8 + i / 8) % 2 == 1
		draw_rect(r, C_LIGHT if light else C_DARK)
	if game.last_move != "":
		for s in [game.last_move.substr(0, 2), game.last_move.substr(2, 2)]:
			draw_rect(sq_rect(Board.name_to_sq(s)), Color(1.0, 0.85, 0.3, 0.28))
	if b.in_check():
		draw_rect(sq_rect(b.king_sq(b.white_to_move)), Color(1, 0.2, 0.15, 0.55))
	if game.selected >= 0:
		draw_rect(sq_rect(game.selected), Color(1.0, 0.9, 0.4, 0.45))
	if game.inspect >= 0 and game.inspect != game.selected and game.state == Game.St.PLAY:
		draw_rect(sq_rect(game.inspect), Color(0.5, 0.8, 1.0, 0.3))
	var ts := game.tut.sq()
	if ts >= 0:
		draw_rect(sq_rect(ts).grow(-2), Color(C_TUT, 0.55 + 0.45 * sin(game.state_t * 6.0)), false, 3.0)
	if game.state == Game.St.SHOP:
		if game.shop_sel >= 0:
			draw_rect(sq_rect(game.shop_sel), Color(1.0, 0.9, 0.4, 0.45))
		if not game.fuse.is_empty():
			var fz: Dictionary = game.fuse
			for i in 64:
				if i in fz["picks"]:
					draw_rect(sq_rect(i), Color(1.0, 0.35, 0.25, 0.55))
				elif game.run.can_pick(fz["id"], fz["core"], fz["picks"], i):
					draw_rect(sq_rect(i), Color(0.35, 1.0, 0.6, 0.35))
	# 기절 · 거미줄
	for i in b.flags.get("frozen", []):
		draw_rect(sq_rect(i), Color(0.4, 0.7, 1.0, 0.35))
	for i in b.flags.get("web", []):
		var c := sq_center(i)
		draw_line(c - Vector2(10, 10), c + Vector2(10, 10), Color(0.9, 0.9, 0.9, 0.5), 1.0)
		draw_line(c - Vector2(10, -10), c + Vector2(10, -10), Color(0.9, 0.9, 0.9, 0.5), 1.0)
		draw_arc(c, 7.0, 0, TAU, 12, Color(0.9, 0.9, 0.9, 0.5), 1.0)
	if game.state != Game.St.GAMBLE:
		CheatView.marks(self)
	# 갈 수 있는 칸 (점 = 빈칸, 고리 = 잡기)
	for m in game.targets:
		var t := Board.name_to_sq(m.substr(2, 2))
		if b.sq[t] != "":
			draw_arc(sq_center(t), SQ * 0.42, 0, TAU, 24, Color(0.05, 0.05, 0.05, 0.55), 4.0)
		else:
			draw_circle(sq_center(t), 6.0, Color(0.05, 0.08, 0.06, 0.5))
	# 판 테두리 · 좌표
	draw_rect(Rect2(BX - 2, BY - 2, SQ * 8 + 4, SQ * 8 + 4), C_DIM, false, 2.0)
	for k in 8:
		txt(Vector2(BX + k * SQ + 2, BY + 8 * SQ - 2), "abcdefgh"[k], 11, Color(0.05, 0.1, 0.08, 0.6))
	for i in 64:
		var p := b.sq[i]
		if p == "" or (not game.anim.is_empty() and game.anim["to"] == i) or (dragging and i == drag_from):
			continue
		_piece(sq_rect(i).position, p)
		var mt: Dictionary = b.meta.get(i, {})
		if mt.get("wing", false):
			draw_string(piece_font, sq_rect(i).position + Vector2(2, 14), "✧", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.95, 1.0))
	if not game.anim.is_empty():
		var a: Dictionary = game.anim
		var t: float = ease(a["t"], -2.0)
		var pos: Vector2 = sq_rect(a["from"]).position.lerp(sq_rect(a["to"]).position, t)
		_piece(pos, b.sq[a["to"]] if b.sq[a["to"]] != "" else a["p"])
	if game.state == Game.St.GAMBLE:
		PinTv.board(self)
	if dragging and drag_from >= 0 and b.sq[drag_from] != "":
		_piece(hover - Vector2(SQ, SQ) * 0.5, b.sq[drag_from])

func _piece(pos: Vector2, p: String, scale_k: float = 1.0) -> void:
	var white := Board.is_white(p)
	var g := Pieces.glyph(p)
	var fs := int(38 * scale_k)
	var base := pos + Vector2(0, SQ * scale_k * 0.80)
	var fill := C_WHITE_P if white else C_BLACK_P
	var edge := Color(0.08, 0.06, 0.05) if white else Color(0.85, 0.75, 0.60)
	draw_string_outline(piece_font, base, g, HORIZONTAL_ALIGNMENT_CENTER, SQ * scale_k, fs, 4, edge)
	draw_string(piece_font, base, g, HORIZONTAL_ALIGNMENT_CENTER, SQ * scale_k, fs, fill)
	var bd := Pieces.badge(p)
	if bd != "":
		var bp := pos + Vector2(SQ * scale_k * 0.62, SQ * scale_k * 0.36)
		var bc := Color(0.35, 0.95, 0.85) if white else C_RED
		draw_circle(bp + Vector2(7, -5) * scale_k, 9.0 * scale_k, Color(0.03, 0.05, 0.04, 0.85))
		draw_string(piece_font, bp + Vector2(0, 0), bd, HORIZONTAL_ALIGNMENT_CENTER, 14 * scale_k, int(13 * scale_k), bc)

func _draw_eval() -> void:
	var r := Rect2(20, BY, 14, SQ * 8)
	draw_rect(r, C_BLACK_P)
	var v := clampf(game.eval_cp / 1000.0, -1.0, 1.0)
	var white_h := r.size.y * (0.5 + 0.5 * v)
	draw_rect(Rect2(r.position.x, r.end.y - white_h, r.size.x, white_h), C_WHITE_P)
	draw_rect(r, C_DIM, false, 1.0)
	draw_line(Vector2(r.position.x - 3, r.get_center().y), Vector2(r.end.x + 3, r.get_center().y), C_ACCENT, 1.0)
	var label := ("M%d" % abs(game.eval_mate)) if game.eval_mate != 0 else ("%+.1f" % (game.eval_target / 100.0))
	txt(Vector2(4, BY - 6), label, 11, C_ACCENT)

func _draw_side() -> void:
	if game.state == Game.St.GAMBLE:
		PinTv.side(self)
	elif game.state == Game.St.SHOP:
		SidePanel.shop(self)
	else:
		SidePanel.play(self)

func _draw_machine() -> void:
	# 튜토리얼 한 줄이 있으면 기계 대사 대신 (하늘색)
	var tl := game.tut.line()
	if tl != "":
		txt(Vector2(BX, 462), "? " + tl, 11, C_TUT, HORIZONTAL_ALIGNMENT_LEFT, W - BX - 54)
		return
	var s := game.machine_line.substr(0, int(game.machine_shown))
	txt(Vector2(BX, 462), "▶ " + s + ("_" if fmod(game.state_t, 0.8) < 0.4 else ""), 11, C_ACCENT)

func _panel() -> Rect2:
	var r := Rect2(BX + 8, BY + 8, SQ * 8 - 16, SQ * 8 - 16)
	draw_rect(r, Color(0.02, 0.04, 0.03, 0.92))
	draw_rect(r, C_DIM, false, 1.0)
	return r

func _draw_intro() -> void:
	var r := _panel()
	txt(Vector2(r.position.x, r.position.y + 140), T.s("start_pos"), 16, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(Vector2(r.position.x, r.position.y + 190), "%s %d" % [T.s("game_n"), game.run.games], 33, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var el: Array = game.run.enemy_last
	if not el.is_empty():
		txt(Vector2(r.position.x, r.position.y + 236), T.s("enemy_up"), 16, C_RED, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		txt(Vector2(r.position.x, r.position.y + 258), "%s %s → %s" % [Board.sq_name(el[0]), Pieces.name_of(el[1], T.lang), Pieces.name_of(el[2], T.lang)], 11, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

## 판 끝 직후: 판 (마지막 수 표시) 은 그대로, 아래에 띠 하나만
func _draw_mate_banner() -> void:
	var r := Rect2(BX, BY + SQ * 8 + 4, SQ * 8, 26)
	var win := game.result_win
	draw_rect(r, Color(0, 0, 0, 0.75))
	var key := "mate_banner_win" if win else ("mate_banner_lose" if game.result_reason == "mated" else "mate_banner_end")
	txt(r.position + Vector2(0, 18), T.s(key), 15, C_ACCENT if win else C_RED, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _draw_result() -> void:
	var r := _panel()
	txt(Vector2(r.position.x, r.position.y + 130), T.s("win") if game.result_win else T.s("lose"), 44, C_ACCENT if game.result_win else C_RED, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if not game.result_win or game.result_reason == "king_taken":
		txt(Vector2(r.position.x, r.position.y + 170), T.s(game.result_reason), 11, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(Vector2(r.position.x, r.position.y + 200), "%s  ● %d" % [T.s("earned"), game.earned], 16, C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var y := r.position.y + 220
	if game.money.back > 0:
		txt(Vector2(r.position.x, y), T.s("back_line") % game.money.back, 11, CheatView.C_CHEAT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		y += 16
	if not game.broken.is_empty():
		var nm: Array[String] = []
		for id in game.broken:
			nm.append(Charms.name_of(id, T.lang))
		txt(Vector2(r.position.x, y), T.s("broken") % ", ".join(nm), 11, C_RED, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		y += 16
	if not game.result_win and Tribute.due(game.run.games):
		var amt := game.mission.tribute_amount()
		txt(Vector2(r.position.x, y), T.s("tribute_now") % [amt, game.run.coins], 12, C_RED if game.run.coins < amt else C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		y += 18
		if amt > Tribute.this_week(game.run.games):
			txt(Vector2(r.position.x, y), T.s("wk_tax"), 11, C_RED, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			y += 16
	button(Rect2(r.get_center().x - 60, maxf(r.position.y + 236, y + 4), 120, 28), T.s("continue"), "next")

