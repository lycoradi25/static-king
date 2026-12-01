extends SceneTree
## 화면 흐름 시험 (엔진 없이): 기권 두 번 → CH 1 도박 → 상점 · 두 번 누르기 = 사기 · 되돌리기 · ESC · 튜토리얼 · 하드로 이어 가기 · 주간 미션 · 이어 하기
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
	# 첫 수에는 잡기 없음 (폰 대포 d2 → d8 퀸)
	g.board.sq[11] = "PCANNON"
	g.selected = -1
	var pc_ms := g.powers.my_moves(11)
	if Pinball.num("game", "first_no_capture", 0.0) > 0.0:
		check("첫 수: 대포가 d8 퀸을 못 잡음", not "d2d8" in pc_ms and not pc_ms.is_empty(), str(pc_ms))
	else:
		check("첫 수: 대포가 d8 퀸을 잡을 수 있음 (사용자 \"이건 허용하자\")", "d2d8" in pc_ms, str(pc_ms))
	g.moves_used = 1
	check("둘째 수부터는 잡음", "d2d8" in g.powers.my_moves(11))
	g.moves_used = 0
	g.board.sq[11] = "P"
	g.click_square(12)
	check("튜토리얼: 기물 누르면 다음 단계", g.tut.step == "move", g.tut.step)
	g.run.coins = 6
	g.press("resign")
	check("기권: 한 번은 묻기만", g.state == Game.St.PLAY and g.resign_t >= 0.0)
	g.press("resign")
	check("기권: 두 번이면 짐", g.state == Game.St.RESULT)
	check("기권해도 돈은 그대로", g.run.coins == 6, str(g.run.coins))
	g.press("next")
	var nball := int(Pinball.num("day", "balls", 3))
	check("지면 → 아침 기계: 티켓 2 · 쇠공 (cfg 수) 을 받음 (티켓을 안 넣으면 레버 잠김)", g.state == Game.St.GAMBLE and g.gamble.tix_wait.size() == 2 and g.gamble.balls_wait.size() == nball and not g.gamble.can_pull(), "%d %d %d" % [g.state, g.gamble.tix_wait.size(), g.gamble.balls_wait.size()])
	g.gamble.tick(2.0)
	check("쇠공은 저절로 통에 부어짐", g.gamble.balls_left == nball and not g.gamble.loading(), str(g.gamble.balls_left))
	check("티켓 넣기 → 초록 불 (레버 하나)", g.gamble.insert_ticket() and g.gamble.free_left == 1 and g.gamble.tix_wait.size() == 1 and g.gamble.can_pull())
	check("이미 넣었으면 또 못 넣음", not g.gamble.insert_ticket() and g.gamble.tix_wait.size() == 1)
	check("빨리 기권 = 가장 비싼 기물이 장애물", g.gamble.pb.pieces.values().any(func(p: Dictionary) -> bool: return bool(p["obst"])))
	g.press("pull")
	check("레버 → 티켓 하나 씀 · 릴 3개", g.gamble.free_left == 0 and g.gamble.reels.size() == 3 and g.run.coins == 6 + g.gamble.day_won)
	g.gamble.tick(2.0)
	check("티켓이 남았으면 돈으로 못 당김 (티켓부터)", not g.gamble.can_pull() and g.gamble.lever_price() == 0)
	# 손에 기물이 없으면 하나 넣어 둠 (♛ 만 나왔을 때)
	if g.gamble.tray.is_empty():
		g.gamble.tray.append({"code": "r", "gold": false})
	var nt: int = g.gamble.tray.size()
	g.gamble.click_tray(0)
	var dsq := Board.name_to_sq("d6")
	while not g.gamble.pb.can_place(dsq):
		dsq -= 1
	g.click_square(dsq)
	check("손 기물 → 칸 누르기 = 놓기", g.gamble.tray.size() == nt - 1 and g.gamble.pb.pieces.has(dsq) and not bool(g.gamble.pb.pieces[dsq]["obst"]))
	g.click_square(dsq)
	var dsq2 := dsq - 8
	while not g.gamble.pb.can_place(dsq2) or g.gamble.pb.pieces.has(dsq2):
		dsq2 -= 1
	g.click_square(dsq2)
	check("놓은 기물 누르고 → 다른 칸 = 옮기기 (손에 기물이 있어도)", g.gamble.pb.pieces.has(dsq2) and not g.gamble.pb.pieces.has(dsq))
	check("옮긴 뒤 다시 왼쪽 기물이 들림", g.gamble.tray.is_empty() or g.gamble.cur_tray() == 0)
	var cp0 := g.run.coins
	check("공 떨어뜨리기", g.gamble.drop(Pinball.center(dsq2).x) and g.gamble.spinning() and g.gamble.balls_left == nball - 1)
	check("공이 떨어진 뒤에는 레버 · 놓기 끝", not g.gamble.can_pull())
	g.gamble.finish()
	check("공이 끝나면 번 돈이 들어옴 · 배출구로 나올 돈이 쌓임", not g.gamble.spinning() and g.run.coins >= cp0 and g.gamble.payout <= g.gamble.day_won and g.gamble.payout >= g.run.coins - cp0, "%d %d %d" % [g.run.coins, cp0, g.gamble.payout])
	for k in nball - 1:
		g.gamble.key_next()
		g.gamble.finish()
	check("공 다 씀", g.gamble.done())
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
	# 오늘 밤 대국 보너스 (12-01): 아침 나이트 셋 → 그날 밤 판에 켄타우로스, 다음 판은 원래대로
	g.run = RunState.new(9)
	Tonight.grant(g.run, {"triple": "n", "best": "centaur", "jackpot": false})
	g.start_stage()
	check("777 보너스 → 오늘 밤 e2 = 켄타우로스", g.board.sq[Board.name_to_sq("e2")] == "CENTAUR" and g.run.army[Board.name_to_sq("e2")] == "p", g.board.sq[Board.name_to_sq("e2")])
	g.start_stage()
	check("다음 판은 원래 폰", g.board.sq[Board.name_to_sq("e2")] == "P")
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
	# 주간 미션: 판 시작에 5장, 비숍 잡으면 성공 → 돈 · 다음 날 레버 +1 · ★
	g.run.coins = 40
	g.start_stage()
	g.go_state(Game.St.PLAY)
	check("주간 미션: 5장", g.mission.list().size() == 5)
	g.run.stacks["weekly"] = [Weekly.make("triple1", true), Weekly.make("cap_b"), Weekly.make("fork2"), Weekly.make("survive45"), Weekly.make("pin60")]
	var c1 := g.run.coins
	var lb0 := int(g.run.stacks.get("lever_bonus", 0))
	var st0 := int(g.run.stacks.get("stars", 0))
	g.mission.on_capture(Board.name_to_sq("d5"), "b", "n")
	check("주간 미션: 비숍 잡기 성공 → 돈 · 레버 · 별", bool(g.mission.list()[1]["ok"]) and g.run.coins == c1 + Weekly.pay(g.mission.list()[1]) and int(g.run.stacks["lever_bonus"]) == lb0 + 1 and int(g.run.stacks["stars"]) == st0 + 1, "%d %d %s" % [c1, g.run.coins, g.run.stacks])
	var c2 := g.run.coins
	check("주간 미션: 바꾸기 3원", g.mission.reroll(2) and g.run.coins == c2 - 3)
	check("성공한 미션은 못 바꿈", not g.mission.can_reroll(1))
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
	g2.end_hold = 0.0
	g2.go_state(Game.St.RESULT)
	g2.press("next")
	check("이어 하기: 이기면 지움", Save.get_run().is_empty() and not g2.menu.can_resume())
	# 상납금: 5일째 밤에 못 내면 게임 끝
	var t := Game.new()
	root.add_child(t)
	await process_frame
	t.tut.step = ""
	t.end_hold = 0.0
	t.menu.autosave = false
	t.run.games = 5
	t.run.coins = 10
	t.start_stage()
	t.go_state(Game.St.PLAY)
	t._finish(false, "mated")
	t.press("next")
	check("상납: 5일째 밤 돈 모자람 → 게임 끝", t.state == Game.St.END and t.broke)
	t.press("new_normal")
	check("상납 실패 뒤 새로 시작 = 아침 기계", t.state == Game.St.GAMBLE and not t.broke and t.run.games == 1)
	t.run.games = 5
	t.run.coins = 100
	t.start_stage()
	t._finish(false, "mated")
	var due := t.mission.tribute_amount()
	t.press("next")
	check("상납: 돈이 있으면 냄 → 다음 날 (필수 못 함 = ×1.25)", t.state == Game.St.GAMBLE and due == 50 and t.run.coins == 50 and t.run.games == 6, "%d %d %d" % [due, t.run.coins, t.run.games])
	print("RESULT " + ("OK" if fails == 0 else "FAIL %d" % fails))
	quit(0)
