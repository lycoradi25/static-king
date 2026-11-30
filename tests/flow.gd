extends SceneTree
## 화면 흐름 시험 (엔진 없이): 상점 두 번 누르기 = 사기 · 되돌리기 · ESC · 기권 두 번 · 저금 손해 · 위로금 · 튜토리얼 · 하드로 이어 가기 · 이어 하기
## 사용: godot --headless --path . -s res://tests/flow.gd

var fails := 0

func check(n: String, ok: bool, d: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("" if ok else "  " + d))
	if not ok:
		fails += 1

func _init() -> void:
	var g := Game.new()
	root.add_child(g)
	await process_frame
	g.tut.step = "select"
	# 첫 판: 지면 저금 안 한 돈의 절반을 잃고, 위로금으로 5원
	g.start_stage()
	g.go_state(Game.St.PLAY)
	g.click_square(12)
	check("튜토리얼: 기물 누르면 다음 단계", g.tut.step == "move", g.tut.step)
	g.earned = 6
	g.banked = 2
	g.run.coins = 6
	g.press("resign")
	check("기권: 한 번은 묻기만", g.state == Game.St.PLAY and g.resign_t >= 0.0)
	g.press("resign")
	check("기권: 두 번이면 짐", g.state == Game.St.RESULT)
	check("저금 안 한 돈 4 의 절반 = 2 잃음", g.lost == 2, str(g.lost))
	check("첫 판 위로금 → 5원", g.run.coins == 5 and g.comfort == 1, "%d %d" % [g.run.coins, g.comfort])
	g.press("next")
	check("상점 열림 · 튜토리얼 = 폰 고르기", g.state == Game.St.SHOP and g.tut.step == "pick", g.tut.step)
	g.click_square(12)
	check("폰 고르면 트리", g.shop_sel == 12 and g.tut.step == "tree")
	g.press("buynode:lance")
	check("두 번 누르기 = 사기", g.run.army[12] == "lance" and g.run.coins == 0 and g.tut.step == "again", "%s %d" % [g.run.army[12], g.run.coins])
	g.shop.do_undo()
	check("되돌리기", g.run.army[12] == "p" and g.run.coins == 5 and g.run.bought == 0)
	g.press("buynode:lance")
	g.back()
	check("ESC: 고른 칸 닫기", g.shop_sel == -1)
	g.key_next()
	check("스페이스: 다시 도전", g.state == Game.St.INTRO and g.tut.step == "newpiece", g.tut.step)
	# 저금: 10수마다
	g.go_state(Game.St.PLAY)
	g.moves_used = 9
	g.earned = 7
	g.money.bank()
	check("저금 없음 (9수)", g.banks == 0)
	g.moves_used = 10
	g.money.bank()
	check("10수 = 저금 + 버팀 1", g.banks == 1 and g.banked == 8 and g.earned == 8, "%d %d" % [g.banked, g.earned])
	# 하드로 이어 가기
	g.run.coins = 33
	g.run.charms.assign(["bounty"])
	g.menu.start_hard(g.run.snapshot())
	check("하드 이어 가기: 창병 · 돈 · 부적", g.run.hard and g.run.army[12] == "lance" and g.run.coins == 33 and g.run.charms == ["bounty"] and g.run.games == 1)
	# 사기 (11-30): 무르기 · 잡음 · 얼리기 · 매수 · 예언 · 되감기
	g.run = RunState.new(8)
	g.run.games = 3
	g.run.coins = 100
	g.start_stage()
	g.go_state(Game.St.PLAY)
	g.click_square(Board.name_to_sq("e2"))
	g.click_square(Board.name_to_sq("e4"))
	g.state = Game.St.PLAY
	g.board.white_to_move = true
	var c0 := g.run.coins
	g.press("cheat:undo")
	check("무르기: e2 폰이 돌아옴 · 3원", g.board.sq[Board.name_to_sq("e2")] == "P" and g.run.coins == c0 - 3 and g.moves_used == 0, "%d %d" % [g.run.coins, g.moves_used])
	g.run.cards = {"freeze": 1, "bribe": 1, "jam": 1}
	g.press("cheat:freeze")
	check("얼리기: 고르는 중", g.cheat.aim == "freeze")
	g.click_square(Board.name_to_sq("g8"))
	check("얼리기: g8 묶임", Board.name_to_sq("g8") in g.board.flags.get("frozen", []))
	g.press("cheat:bribe")
	g.click_square(Board.name_to_sq("b8"))
	check("매수 카드: b8 나이트가 내 편", g.board.sq[Board.name_to_sq("b8")] == "N" and g.cheat.uses.get("bribe", 0) == 1)
	g.press("cheat:jam")
	check("잡음: 켜짐", g.cheat.jam)
	check("사기에 쓴 돈 · 관객", g.money.spent == 3 and g.run.cards.is_empty() and g.money.viewers == 4, "%d %d" % [g.money.spent, g.money.viewers])
	g.mods["rewind"] = 1
	g.cheat.push_hist()
	g.board = Board.from_fen("k7/8/8/8/8/8/5PPP/r5K1 w - - 0 1")
	check("되감기: 메이트를 한 번 무름", g._check_end(false) and g.state == Game.St.PLAY and not g.mods.has("rewind"))
	# 가게 → 상점 평가 · 용병
	g.run.coins = 50
	g.go_state(Game.St.SHOP)
	g.press("tab_store")
	g.press("ibuy:merc")
	check("가게: 용병 → 판에 d3 폰", g.shop_tab == "store" and g.board.sq[Board.name_to_sq("d3")] == "P", "%s %s %d" % [g.shop_tab, g.board.sq[Board.name_to_sq("d3")], g.run.mercs])
	# 내기 (돈 기계): 상점에서 걸면 다음 판에 걸려 있음
	var c1 := g.run.coins
	g.press("stake:5")
	g.press("bet:bet_check:me")
	check("내기: 판돈이 빠짐", g.run.coins == c1 - 5 and g.run.bets.has("bet_check"), "%d %s" % [g.run.coins, g.run.bets])
	g.press("view")
	check("돈 기계로 넘김", g.view == "money")
	g.press("view")
	check("TV 로 돌아옴", g.view == "tv")
	g.start_stage()
	check("내기: 판에 걸림", g.money.bets.has("bet_check") and g.run.bets.is_empty())
	# 이어 하기: 상점을 열면 저장 → 새로 켜면 첫 화면에서 그 상점으로
	g.run = RunState.new(5)
	g.run.games = 4
	g.run.coins = 21
	g.shop.open()
	check("이어 하기: 상점에서 저장", Save.get_run().get("where", "") == "shop")
	var g2 := Game.new()
	root.add_child(g2)
	await process_frame
	check("이어 하기: 첫 화면에 버튼", g2.menu.can_resume())
	g2.state_t = 9.0
	g2.key_next()
	check("이어 하기: 스페이스 = 그 상점", g2.state == Game.St.SHOP and g2.run.games == 4 and g2.run.coins == 21, "%d %d %d" % [g2.state, g2.run.games, g2.run.coins])
	g2.press("continue")
	check("이어 하기: 다시 도전하면 '판' 으로 저장", Save.get_run().get("where", "") == "play")
	g2.result_win = true
	g2.go_state(Game.St.RESULT)
	g2.press("next")
	check("이어 하기: 이기면 지움", Save.get_run().is_empty() and not g2.menu.can_resume())
	print("RESULT " + ("OK" if fails == 0 else "FAIL %d" % fails))
	quit(0)
