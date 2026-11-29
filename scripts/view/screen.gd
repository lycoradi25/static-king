class_name TvScreen
extends Control
## TV 화면 속 (640×480): 판 · 평가 막대 · 글 · 상점 · 남길 것 고르기. 그리기만 하고, 눌림은 Game 에 넘김.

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

var game: Game
var piece_font: Font
var ui_font: Font
var _buttons: Array = []     # [Rect2, id]
var pops: Array = []          # {pos, text, t}
var flash := 0.0
var hover := Vector2(-1, -1)

func _ready() -> void:
	size = Vector2(W, H)
	piece_font = load("res://assets/fonts/DejaVuSans.ttf")
	ui_font = load("res://assets/fonts/Galmuri11-Bold.ttf")

func _process(dt: float) -> void:
	flash = maxf(0.0, flash - dt * 3.0)
	for p in pops:
		p["t"] += dt
	pops = pops.filter(func(p: Dictionary) -> bool: return p["t"] < 1.2)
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

func click(pos: Vector2) -> void:
	for b in _buttons:
		if (b[0] as Rect2).has_point(pos):
			game.press(b[1])
			return
	if game.state == Game.St.BOOT or game.state == Game.St.RESULT or game.state == Game.St.END:
		game.press("any")
		return
	if Rect2(BX, BY, SQ * 8, SQ * 8).has_point(pos):
		var f := int((pos.x - BX) / SQ)
		var r := 7 - int((pos.y - BY) / SQ)
		game.click_square(f + r * 8)

# ---------- 그리기 ----------
func txt(pos: Vector2, s: String, sz: int = 11, col: Color = C_TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, width: float = -1) -> void:
	draw_string(ui_font, pos, s, align, width, sz, col)

func button(r: Rect2, label: String, id: String, enabled := true, sz := 11) -> void:
	var hot := r.has_point(hover) and enabled
	draw_rect(r, Color(0.08, 0.16, 0.12) if not hot else Color(0.16, 0.30, 0.22))
	draw_rect(r, C_TEXT if enabled else C_DIM, false, 1.0)
	txt(Vector2(r.position.x, r.position.y + r.size.y / 2 + sz / 2.0 - 1), label, sz, C_TEXT if enabled else C_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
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
			_draw_eval()
			_draw_side()
			_draw_machine()
			match game.state:
				Game.St.INTRO: _draw_intro()
				Game.St.RESULT: _draw_result()
				Game.St.SHOP: _draw_shop()
				Game.St.PICK: _draw_pick()
				Game.St.KEEP: _draw_keep()
	for p in pops:
		var a: float = 1.0 - p["t"] / 1.2
		txt(p["pos"] + Vector2(-30, -10 - p["t"] * 40.0), p["text"], 22, Color(C_ACCENT, a), HORIZONTAL_ALIGNMENT_CENTER, 60)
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
	_draw_machine()

func _draw_end() -> void:
	txt(Vector2(0, 200), T.s("end_title"), 33, C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, W)
	txt(Vector2(0, 260), T.s("end_hint"), 11, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, W)
	_draw_machine()

func _draw_top() -> void:
	var rs := game.run
	txt(Vector2(BX, 30), "%s %d/%d  ·  %s" % [T.s("stage"), rs.stage, rs.stage_count(), rs.stage_name(min(rs.stage, rs.stage_count()), T.lang)], 11, C_TEXT)
	txt(Vector2(448, 30), "%s  ● %d" % [T.s("coins"), rs.coins], 11, C_ACCENT)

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
		if p == "" or (not game.anim.is_empty() and game.anim["to"] == i):
			continue
		_piece(sq_rect(i).position, p)
	if not game.anim.is_empty():
		var a: Dictionary = game.anim
		var t: float = ease(a["t"], -2.0)
		var pos: Vector2 = sq_rect(a["from"]).position.lerp(sq_rect(a["to"]).position, t)
		_piece(pos, b.sq[a["to"]] if b.sq[a["to"]] != "" else a["p"])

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
	var x := 448.0
	var y := 70.0
	var st := T.s("your_move") if game.state == Game.St.PLAY else ""
	var col := C_TEXT
	if game.state == Game.St.THINK:
		st = T.s("thinking") + ".".repeat(int(game.state_t * 3.0) % 4)
		col = C_RED
	txt(Vector2(x, y), st, 22, col)
	y += 30
	txt(Vector2(x, y), "%s %d" % [T.s("moves_left"), game.moves_left()], 11, C_DIM)
	y += 30
	txt(Vector2(x, y), T.s("army"), 11, C_ACCENT)
	y += 6
	var rs := game.run
	y += 4
	if rs.army.is_empty():
		txt(Vector2(x, y + 16), T.s("only_king"), 11, C_DIM)
	for k in rs.army.size():
		_piece(Vector2(x + (k % 5) * 34, y + (k / 5) * 36), rs.army[k].to_upper(), 0.7)
	if game.engine_note != "":
		txt(Vector2(x, 420), game.engine_note, 11, C_RED, HORIZONTAL_ALIGNMENT_LEFT, 180)

func _draw_machine() -> void:
	var s := game.machine_line.substr(0, int(game.machine_shown))
	txt(Vector2(BX, 462), "▶ " + s + ("_" if fmod(game.state_t, 0.8) < 0.4 else ""), 11, C_ACCENT)

func _panel() -> Rect2:
	var r := Rect2(BX + 8, BY + 8, SQ * 8 - 16, SQ * 8 - 16)
	draw_rect(r, Color(0.02, 0.04, 0.03, 0.92))
	draw_rect(r, C_DIM, false, 1.0)
	return r

func _draw_intro() -> void:
	var r := _panel()
	txt(Vector2(r.position.x, r.position.y + 140), "%s %d" % [T.s("stage"), game.run.stage], 22, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(Vector2(r.position.x, r.position.y + 190), game.run.stage_name(game.run.stage, T.lang), 33, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _draw_result() -> void:
	var r := _panel()
	txt(Vector2(r.position.x, r.position.y + 130), T.s("win") if game.result_win else T.s("lose"), 44, C_ACCENT if game.result_win else C_RED, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if not game.result_win:
		txt(Vector2(r.position.x, r.position.y + 170), T.s(game.result_reason), 11, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	button(Rect2(r.get_center().x - 60, r.position.y + 230, 120, 28), T.s("continue"), "next")

## 물건 카드 하나 (상점 · 고르기 같이 씀). letters = 기물 묶음, from = 업그레이드 전 글자
func _card(cr: Rect2, letters: String, from: String, hot: bool, tag: String) -> void:
	draw_rect(cr, Color(0.05, 0.10, 0.08))
	draw_rect(cr, C_ACCENT if hot else C_DIM, false, 1.0)
	var letter := letters.substr(0, 1)
	var cw := cr.size.x
	if from != "":
		_piece(cr.position + Vector2(4, 8), from.to_upper(), 0.7)
		txt(cr.position + Vector2(40, 34), "→", 11, C_DIM)
		_piece(cr.position + Vector2(52, 2), letter.to_upper(), 1.0)
	else:
		_piece(cr.position + Vector2(28, 2), letter.to_upper(), 1.0)
		if letters.length() > 1:
			txt(cr.position + Vector2(70, 40), "×%d" % letters.length(), 13, C_ACCENT)
	txt(cr.position + Vector2(0, 66), tag, 11, C_ACCENT if from != "" else C_DIM, HORIZONTAL_ALIGNMENT_CENTER, cw)
	txt(cr.position + Vector2(0, 92), Pieces.name_of(letter, T.lang), 11, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, cw)
	txt(cr.position + Vector2(0, 112), T.desc(letter), 11, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, cw)

func _draw_pick() -> void:
	var r := _panel()
	var rs := game.run
	var first := not rs.has_mater()
	txt(Vector2(r.position.x, r.position.y + 28), T.s("pick_first") if first else T.s("pick_title"), 22 if not first else 16, C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(Vector2(r.position.x, r.position.y + 48), T.s("pick_hint"), 11, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var cw := 104.0
	var gap := (r.size.x - cw * 3) / 4.0
	for k in mini(game.picks.size(), 3):
		var cr := Rect2(r.position.x + gap + k * (cw + gap), r.position.y + 66, cw, 196)
		_card(cr, game.picks[k], "", true, T.s("new_piece"))
		button(Rect2(cr.position.x + 10, cr.end.y - 34, cw - 20, 24), T.s("take"), "pick:%d" % k)

func _draw_shop() -> void:
	var r := _panel()
	var rs := game.run
	txt(Vector2(r.position.x, r.position.y + 28), T.s("shop"), 22, C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var cw := 104.0
	var gap := (r.size.x - cw * 3) / 4.0
	var items: Array = game.offers + game.bought
	for k in mini(items.size(), 3):
		var id: String = items[k]
		var cr := Rect2(r.position.x + gap + k * (cw + gap), r.position.y + 48, cw, 196)
		var sold := id in game.bought
		var can := not sold and rs.can_buy(id)
		var letters := rs.item_letter(id).repeat(rs.item_count(id))
		_card(cr, letters, rs.item_from(id), can, T.s("upgrade") if rs.item_from(id) != "" else T.s("new_piece"))
		var lab := T.s("sold") if sold else ("● %d" % rs.price(id))
		button(Rect2(cr.position.x + 10, cr.end.y - 34, cw - 20, 24), lab, "buy:" + id, can)
	button(Rect2(r.position.x + 30, r.end.y - 44, 130, 26), "%s ● %d" % [T.s("reroll"), rs.reroll_price()], "reroll", rs.coins >= rs.reroll_price())
	button(Rect2(r.end.x - 160, r.end.y - 44, 130, 26), T.s("continue") + " ▶", "continue")

func _draw_keep() -> void:
	var r := _panel()
	var rs := game.run
	txt(Vector2(r.position.x, r.position.y + 28), T.s("keep_title"), 22, C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(Vector2(r.position.x, r.position.y + 48), "%s  %d / %d  ·  %s" % [T.s("keep_n"), game.keep_pick.size(), rs.keep_slots(), T.s("keep_hint")], 11, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var items := rs.owned()
	for k in items.size():
		var cr := Rect2(r.position.x + 12 + (k % 5) * 70, r.position.y + 62 + (k / 5) * 82, 64, 76)
		var on: bool = items[k] in game.keep_pick
		draw_rect(cr, Color(0.12, 0.22, 0.15) if on else Color(0.05, 0.10, 0.08))
		draw_rect(cr, C_ACCENT if on else C_DIM, false, 2.0 if on else 1.0)
		var letter := rs.owned_letter(items[k])
		_piece(cr.position + Vector2(14, 4), letter.to_upper(), 0.8)
		txt(cr.position + Vector2(0, 66), Pieces.name_of(letter, T.lang), 9, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
		_buttons.append([cr, "keep:" + items[k]])
	button(Rect2(r.get_center().x - 60, r.end.y - 44, 120, 26), T.s("confirm"), "confirm")
