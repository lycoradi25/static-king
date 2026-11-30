class_name TermScreen
extends Control
## 확률 단말기 화면 (14차, 뒤 벽 가운데 초록 모니터 속, SubViewport): 777 릴 기물 무게 · 기계 퀸 줄이기 · 종족 강화.
## 규칙 = rules/odds.gd. 바꾸면 아침 기계에 바로 반영 (공을 떨어뜨리기 전).

const W := 720                  # 12-01 사용자 "텍스트 밀도 비해 너무 좁아" → 480 x 360 에서 넓힘
const H := 420
const C_BG := Color(0.02, 0.07, 0.04)
const C_FG := Color(0.45, 1.0, 0.55)
const C_DIM := Color(0.25, 0.55, 0.3)
const C_HOT := Color(1.0, 0.85, 0.4)
const C_RED := Color(1.0, 0.4, 0.35)
const LOOKS := ["p", "n", "b", "r", "q", "k"]

var game: Game
var font: Font
var pfont: Font
var _buttons: Array = []
var hover := Vector2(-1, -1)

func _ready() -> void:
	size = Vector2(W, H)
	font = B3.font_ui()
	pfont = B3.font_piece()

func _process(_dt: float) -> void:
	queue_redraw()

func _t(p: Vector2, s: String, sz: int, col: Color, w: float = -1, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, p, s, al, w, sz, col)

func _btn(r: Rect2, label: String, id: String, on: bool, sz: int = 13) -> void:
	var hot := r.has_point(hover) and on
	draw_rect(r, Color(C_FG, 0.25 if hot else 0.1) if on else Color(0.2, 0.2, 0.2, 0.2))
	draw_rect(r, C_FG if on else C_DIM, false, 1.0)
	_t(r.position + Vector2(0, r.size.y * 0.5 + sz * 0.36), label, sz, C_FG if on else C_DIM, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if on:
		_buttons.append([r, id])

func _draw() -> void:
	_buttons.clear()
	draw_rect(Rect2(0, 0, W, H), C_BG)
	if game == null:
		return
	var rs := game.run
	_t(Vector2(16, 28), T.s("term_title"), 20, C_FG)
	_t(Vector2(W - 170, 28), "● %d" % rs.coins, 18, C_HOT, 154, HORIZONTAL_ALIGNMENT_RIGHT)
	_t(Vector2(16, 48), T.s("term_help") % Odds.tune_price(rs), 12, C_DIM)
	draw_line(Vector2(16, 56), Vector2(W - 16, 56), Color(C_DIM, 0.5), 1.0)
	# 기물 무게 (2 칸 x 8 줄)
	var syms := Odds.symbols(rs)
	var k := 0
	for s in syms:
		if s["id"] == Slot.QUEEN or s["id"] == Slot.STAR:
			continue
		var x := 16.0 + (k / 8) * 350.0
		var y := 62.0 + (k % 8) * 25.0
		var id := str(s["id"])
		var w := Odds.weight(rs, id)
		var col := C_FG if w > 0 else C_DIM
		draw_string(pfont, Vector2(x, y + 19), Pieces.glyph(str(s["code"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
		_t(Vector2(x + 26, y + 17), "%s %s" % [Board.sq_name(int(id)), Pieces.name_of(str(s["code"]), T.lang)], 13, col, 128)
		var pc := Slot.chance(syms, id)
		draw_rect(Rect2(x + 158, y + 8, 80, 9), Color(C_DIM, 0.4))
		draw_rect(Rect2(x + 158, y + 8, 80 * minf(1.0, pc * 5.0), 9), C_FG)
		_t(Vector2(x + 240, y + 18), "%d%%" % int(round(pc * 100)), 12, C_HOT, 40, HORIZONTAL_ALIGNMENT_RIGHT)
		_btn(Rect2(x + 286, y + 2, 24, 21), "−", "odds:%s:-1" % id, Odds.can_tune(rs, id, -1), 15)
		_btn(Rect2(x + 314, y + 2, 24, 21), "+", "odds:%s:1" % id, Odds.can_tune(rs, id, 1), 15)
		k += 1
	# 기계 퀸
	var y2 := 62.0 + 8 * 25.0 + 6
	draw_line(Vector2(16, y2 - 3), Vector2(W - 16, y2 - 3), Color(C_DIM, 0.5), 1.0)
	draw_string(pfont, Vector2(16, y2 + 21), "♛", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, C_RED)
	_t(Vector2(42, y2 + 19), T.s("term_queen") % int(round(Slot.chance(syms, Slot.QUEEN) * 100)), 14, C_RED)
	_btn(Rect2(W - 236, y2 + 2, 220, 24), T.s("term_cut") % Odds.queen_price(rs), "cutq", Odds.can_cut_queen(rs))
	# 종족 강화
	var y3 := y2 + 34
	_t(Vector2(16, y3 + 14), T.s("term_tribe"), 14, C_FG)
	y3 += 22
	for j in LOOKS.size():
		var lk: String = LOOKS[j]
		var r := Rect2(16 + j * 115, y3, 108, 74)
		var lv := Odds.tribe_lv(rs, lk)
		draw_rect(r, Color(C_FG, 0.06))
		draw_rect(r, C_DIM, false, 1.0)
		draw_string(pfont, r.position + Vector2(6, 24), Pieces.glyph(lk), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C_FG)
		_t(r.position + Vector2(34, 20), "Lv%d" % lv, 14, C_HOT if lv > 0 else C_DIM)
		_t(r.position + Vector2(6, 42), T.s("tribe_" + lk), 10, C_DIM, 100)
		var p := Odds.tribe_price(rs, lk)
		_btn(Rect2(r.position.x + 6, r.position.y + 50, 96, 20), ("● %d" % p) if p >= 0 else "MAX", "tribe:" + lk, Odds.can_tribe(rs, lk), 12)
	_t(Vector2(16, H - 8), T.s("term_note"), 11, C_DIM)

func click(p: Vector2) -> void:
	hover = p
	for b in _buttons:
		if (b[0] as Rect2).has_point(p):
			_press(str(b[1]))
			return

func _press(id: String) -> void:
	var rs := game.run
	var ok := false
	if id.begins_with("odds:"):
		var bits := id.split(":")
		ok = Odds.tune(rs, bits[1], int(bits[2]))
	elif id == "cutq":
		ok = Odds.cut_queen(rs)
	elif id.begins_with("tribe:"):
		ok = Odds.up_tribe(rs, id.substr(6))
	if ok:
		game.gamble.refresh()
		game.fx.emit("sfx", {"k": "coin"})
		game.menu.save_run("gamble" if game.state == Game.St.GAMBLE else ("shop" if game.state == Game.St.SHOP else "play"))
