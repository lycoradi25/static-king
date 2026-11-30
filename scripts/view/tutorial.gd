class_name Tutorial
extends RefCounted
## 첫 3분 안내 (11-30 사용자 "3분 튜토리얼은 너가 알아서"). 설명 화면 없이, 하면서 한 줄씩:
## 기물 누르기 → 두기 → 잡기 = 돈 · 저금 → 짐 (정상) → 상점에서 폰 → 트리 → 사기 → 다시 도전 → 산 기물 보기 → 끝.
## 처음 한 번만 (Save "tut_done"). 합체 · 부적은 처음 나올 때 한 줄씩 (Save "hint_fuse" · "hint_charm").
## 화면: line() = 아래 줄 (기계 대사 자리, 하늘색), sq() = 반짝이는 칸, btn() = 반짝이는 버튼 id

var g: Game
var step := ""               # "" = 꺼짐
var t := 0.0                 # 이 단계 시간
var hint := ""               # 한 번만 나오는 한 줄 (합체 · 부적)
var hint_t := 0.0
var new_sq := -1             # 두 번째 판: 방금 산 기물 칸

func _init(game: Game) -> void:
	g = game
	if not Save.get_flag("tut_done"):
		step = "select"

func active() -> bool:
	return step != "" or hint != ""

func tick(dt: float) -> void:
	t += dt
	if hint != "":
		hint_t += dt
		if hint_t > 7.0:
			hint = ""
	if step == "earn" and t > 9.0:
		_go("")
	if step == "newpiece" and t > 10.0:
		_finish()

func _go(s: String) -> void:
	step = s
	t = 0.0

func _finish() -> void:
	step = ""
	Save.set_flag("tut_done")

func skip() -> void:
	_finish()
	hint = ""

func _hint_once(flag: String) -> void:
	if Save.get_flag(flag):
		return
	Save.set_flag(flag)
	hint = T.s(flag)
	hint_t = 0.0

# ---------- 신호 ----------
func on_select() -> void:
	match step:
		"select": _go("move")
		"newpiece": _finish()

func on_move() -> void:
	if step == "move":
		_go("earn")

func on_result(win: bool) -> void:
	if step != "" and not win and g.run.games == 1:
		_go("lost")

func on_shop() -> void:
	if step == "lost" or step == "earn" or step == "move" or step == "select":
		_go("pick")
	if not g.run.offers.is_empty():
		_hint_once("hint_charm")

func on_shop_select() -> void:
	if step == "pick":
		_go("tree")
	var cur: String = g.run.army.get(g.shop_sel, "")
	if cur != "" and not g.run.fusions_for(cur).is_empty():
		_hint_once("hint_fuse")

func on_buy() -> void:
	if step == "tree" or step == "pick":
		new_sq = g.shop_sel
		_go("again")

func on_continue() -> void:
	if step == "again":
		_go("newpiece")
	elif step != "":
		_finish()

# ---------- 화면 ----------
func line() -> String:
	if hint != "":
		return hint
	match step:
		"select":
			if g.state == Game.St.GAMBLE:
				return T.s("tut_gamble")
			return T.s("tut_select") if g.state == Game.St.PLAY else ""
		"move":
			return T.s("tut_move") if g.state == Game.St.PLAY else ""
		"earn":
			return T.s("tut_earn") if g.state in [Game.St.PLAY, Game.St.THINK] else ""
		"lost":
			return T.s("tut_lost") if g.state == Game.St.RESULT else ""
		"pick":
			return T.s("tut_pick") if g.state == Game.St.SHOP else ""
		"tree":
			return T.s("tut_tree") if g.state == Game.St.SHOP else ""
		"again":
			return T.s("tut_again") if g.state == Game.St.SHOP else ""
		"newpiece":
			return T.s("tut_new") if g.state == Game.St.PLAY else ""
	return ""

## 반짝일 칸
func sq() -> int:
	match step:
		"select":
			return 12 if g.state == Game.St.PLAY and g.board.sq[12] != "" and Board.is_white(g.board.sq[12]) else -1
		"pick":
			if g.state == Game.St.SHOP and g.shop_sel < 0:
				for i in [12, 11, 13, 10, 14]:
					if g.run.army.get(i, "") == "p":
						return i
		"newpiece":
			if g.state == Game.St.PLAY and new_sq >= 0 and g.selected < 0:
				return new_sq
	return -1

## 반짝일 버튼
func btn() -> String:
	match step:
		"lost":
			return "next"
		"again":
			return "continue"
	return ""
