extends SceneTree
## 화면 흐름 시험 (엔진 없이): 기권 두 번 → CH 1 도박 → 상점 · 두 번 누르기 = 사기 · 되돌리기 · ESC · 튜토리얼 · 하드로 이어 가기 · 대국 내기 · 이어 하기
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
	# 첫 판: 지면 → 도박 (CH 1) → 상점 (CH 2)
	g.start_stage()
	g.go_state(Game.St.PLAY)
	g.click_square(12)
	check("튜토리얼: 기물 누르면 다음 단계", g.tut.step == "move", g.tut.step)
	g.run.coins = 6
	g.press("resign")
	check("기권: 한 번은 묻기만", g.state == Game.St.PLAY and g.resign_t >= 0.0)
	g.press("resign")
	check("기권: 두 번이면 짐", g.state == Game.St.RESULT)
	check("대국에서는 돈이 안 바뀜", g.run.coins == 6, str(g.run.coins))
	g.press("next")
	check("지면 → CH 1 도박 · 밑천 +6", g.state == Game.St.GAMBLE and g.run.coins == 12, "%d %d" % [g.state, g.run.coins])
	var nb := 0
	for i in 64:
		if g.board.sq[i] != "" and not Board.is_white(g.board.sq[i]):
			nb += 1
	check("도박판 = 내 기물만", nb == 0)
	# 자유 배치: e2 폰을 e5 로
	g.click_square(Board.name_to_sq("e2"))
	g.click_square(Board.name_to_sq("e5"))
	check("도박: 기물 옮기기", g.board.sq[Board.name_to_sq("e5")] == "P" and g.board.sq[Board.name_to_sq("e2")] == "")
	g.press("gbet:dark")
	g.press("gstake:3")
	check("도박: 굴릴 수 있음", g.gamble.can_roll())
	g.press("groll")
	check("도박: 판돈 3 냄 · 공 3개", g.run.coins == 9 and g.gamble.balls.size() == 3 and g.gamble.spinning(), str(g.run.coins))
	g.gamble.tick(99.0)
	check("도박: 연출 끝 → 돈 계산", not g.gamble.spinning() and not g.gamble.last.is_empty() and g.run.coins == 9 + int(g.gamble.last["gain"]))
	g.gamble.day_won = 100
	g.press("groll")
	g.gamble.finish()
	check("도박: 목표 채우면 부적 공짜", g.gamble.hit_target and g.run.free_charm)
	g.run.free_charm = false
	g.press("continue")
	g.run.coins = 5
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
	check("사기에 쓴 돈", g.money.spent == 3 and g.run.cards.is_empty(), "%d" % g.money.spent)
	g.mods["rewind"] = 1
	g.cheat.push_hist()
	g.board = Board.from_fen("k7/8/8/8/8/8/5PPP/r5K1 w - - 0 1")
	check("되감기: 메이트를 한 번 무름", g._check_end(false) and g.state == Game.St.PLAY and not g.mods.has("rewind"))
	# 상점 탭
	g.go_state(Game.St.SHOP)
	g.press("tab_store")
	check("상점: 가게 탭", g.shop_tab == "store")
	g.press("tab_charm")
	# 대국 내기: 판 시작에 한 줄, 첫 수 전 다시 · 판돈, 맞으면 판돈 × 배당
	g.run.coins = 40
	g.start_stage()
	g.go_state(Game.St.PLAY)
	check("대국 내기: 판 시작에 1줄", g.mission.lines.size() == 1)
	g.press("mspin:0")
	check("대국 내기: 다시 돌리기 1원", g.run.coins == 39, str(g.run.coins))
	g.mission.lines[0] = {"w": "w_cap", "side": "enemy", "pc": "p_any", "at": "a_any", "v": 0, "b": "b_x2", "sp": "", "n": 0, "st": "", "stake": 0, "hold": [false, false, false, false], "prog": 0}
	g.press("mstake:0")
	var sk := int(g.mission.lines[0]["stake"])
	check("대국 내기: 판돈 얹음", sk > 0 and g.run.coins == 39 - sk, "%d %d" % [sk, g.run.coins])
	var c1 := g.run.coins
	g.caps_n = 1
	g.mission.on_capture(Board.name_to_sq("d5"), "p", "n")
	check("대국 내기: 맞으면 판돈 × 배당", str(g.mission.lines[0]["st"]) == "ok" and g.run.coins == c1 + sk * Missions.odds(g.run, g.mission.lines[0]), "%s %d %d" % [g.mission.lines[0]["st"], c1, g.run.coins])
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
