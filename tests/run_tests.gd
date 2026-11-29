extends SceneTree
## 규칙 시험. tools/test.sh 가 돌림. 엔진 시험은 엔진 (node 또는 실행 파일) 이 있을 때만.

var fails := 0

func check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("PASS ", name)
	else:
		fails += 1
		print("FAIL ", name, "  ", detail)

func _init() -> void:
	_rules()
	_monsters()
	_run_state()
	await _engine()
	print("RESULT ", "OK" if fails == 0 else "%d FAIL" % fails)
	quit(1 if fails > 0 else 0)

func _rules() -> void:
	var start := Board.from_fen("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
	check("perft 처음 1", start.perft(1) == 20)
	check("perft 처음 2", start.perft(2) == 400)
	var p3 := start.perft(3)
	check("perft 처음 3", p3 == 8902, str(p3))
	var kiwi := Board.from_fen("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")
	var k1 := kiwi.perft(1)
	check("perft 키위피트 1 (캐슬링 · 앙파상)", k1 == 48, str(k1))
	var k2 := kiwi.perft(2)
	check("perft 키위피트 2", k2 == 2039, str(k2))
	# 요정 기물: 빈 판 가운데 (d4) 에서 닿는 칸 수
	for pair in [["A", 27 + 8], ["H", 13 + 8], ["C", 14 + 8], ["I", 12], ["M", 13 + 4]]:
		var b := Board.from_fen("k7/8/8/8/3%s4/8/8/7K w - - 0 1" % pair[0])
		var n := b.legal_from(Board.name_to_sq("d4")).size()
		check("요정 행마 %s d4" % pair[0], n == pair[1], str(n))
	# 아마존 체크 (나이트 걸음으로)
	var am := Board.from_fen("4k3/8/3A4/8/8/8/8/4K3 b - - 0 1")
	check("아마존 나이트 걸음 체크", am.in_check())
	var mate := Board.from_fen("4k3/4Q3/4K3/8/8/8/8/8 b - - 0 1")
	check("메이트 알아봄", mate.is_mate())
	check("킹 대 킹 = 무승부", Board.from_fen("4k3/8/8/8/8/8/8/4K3 w - - 0 1").is_dead_draw())
	check("킹+나이트 대 킹 = 무승부", Board.from_fen("4k3/8/8/8/8/8/8/3NK3 b - - 0 1").is_dead_draw())
	check("킹+룩 대 킹 ≠ 무승부", not Board.from_fen("4k3/8/8/8/8/8/8/3RK3 b - - 0 1").is_dead_draw())
	check("킹+폰 대 킹 ≠ 무승부", not Board.from_fen("4k3/8/8/8/8/8/3P4/4K3 b - - 0 1").is_dead_draw())
	check("백 킹만 남음", Board.from_fen("4k3/6pp/8/8/8/8/8/4K3 w - - 0 1").only_king(true))
	var promo := Board.from_fen("7k/P7/8/8/8/8/8/K7 w - - 0 1")
	check("승급 = 퀸", "a7a8q" in promo.legal_moves())

func _monsters() -> void:
	# 갈래 기수: c2→d4 (나이트 걸음). d4 에서 c6 룩 · f5 퀸을 같이 노림 → 비싼 퀸을 바로 잡음
	var b3 := Board.from_fen("4k3/8/2r5/5q2/8/8/2F5/4K3 w - - 0 1")
	b3.play("c2d4")
	var hits := Monsters.after_move(b3, "c2d4", false)
	check("갈래 기수 포크 → 퀸 바로 잡음", hits.size() == 1 and hits[0][1] == "q" and b3.sq[Board.name_to_sq("f5")] == "", str(hits))
	var b4 := Board.from_fen("4k3/8/8/3p4/3n4/8/8/3GK3 w - - 0 1")
	b4.play("d1d4")
	var h4 := Monsters.after_move(b4, "d1d4", true)
	check("공성탑 관통 → 뒤 폰도 잡음", h4.size() == 1 and h4[0][1] == "p", str(h4))
	var b5 := Board.from_fen("4k3/8/8/8/8/8/8/2W1K1F1 w - - 0 1")
	check("엔진 판 = 괴물을 요정 기물로", b5.to_engine_fen().begins_with("4k3/8/8/8/8/8/8/2A1K1I1"), b5.to_engine_fen())
	var rs := RunState.new(3)
	rs.coins = 200
	rs.take("n")
	check("나이트 → 나이트라이더 → 갈래 기수", rs.buy("n_i") and rs.buy("i_f") and rs.army == ["f"])
	rs.take("q")
	check("퀸 → 아마존 → 검은 여왕", rs.buy("q_a") and rs.buy("a_w") and rs.army == ["f", "w"])

func _run_state() -> void:
	var rs := RunState.new(7)
	check("단계 8개", rs.stage_count() == 8)
	check("처음 = 킹 하나", rs.army.is_empty() and Board.from_fen(rs.stage_fen(1)).sq.count("K") == 1)
	check("첫 고르기 = 메이트할 수 있는 기물", rs.pick_offers() == ["r", "q", "c"], str(rs.pick_offers()))
	rs.take("r")
	var po := rs.pick_offers()
	check("다음 고르기 = 3개, 서로 다름", po.size() == 3 and po[0] != po[1] and po[1] != po[2] and po[0] != po[2], str(po))
	# 여러 회차 · 여러 군대에서 모든 단계 판이 말이 됨
	var ok := true
	var why := ""
	for sd in 25:
		var r := RunState.new(sd)
		r.take("rnbqpp".substr(0, sd % 7))
		r.take("pppppppnbr".substr(0, sd % 11))
		for s in range(1, 9):
			var b := Board.from_fen(r.stage_fen(s))
			var good := b.king_sq(true) == 4 and b.king_sq(false) >= 56 and b.white_to_move and not b.in_check() \
				and not b.legal_moves().is_empty() and not b.copy().attacked(b.king_sq(false), true)
			for i in 64:
				if b.sq[i].to_lower() == "p" and (i < 8 or i >= 56):
					good = false
			if not good:
				ok = false
				why = "%d %d %s" % [sd, s, r.stage_fen(s)]
	check("단계 판이 됨 (25 회차 × 8 단계)", ok, why)
	var a1 := RunState.new(11)
	var f1 := a1.stage_fen(3)
	check("같은 회차 = 같은 판", f1 == a1.stage_fen(3))
	a1.lose([])
	check("지면 상대 배치가 바뀜", f1 != a1.stage_fen(3) or a1.stage_fen(4) != RunState.new(11).stage_fen(4))
	check("8단계 = 흑 처음 배치", RunState.new(5).stage_fen(8).begins_with("rnbqkbnr/pppppppp/8/8/8/8/8/"))
	var c := RunState.new(4)
	c.take("n")
	check("상점 = 기물 2 + 업그레이드 1", c.roll_offers().size() == 3 and not c.is_piece(c.roll_offers()[2]))
	c.coins = 100
	check("가진 기물만 업그레이드", not c.buy("b_m") and c.buy("n_h") and c.army == ["h"])
	check("기물 사기 (폰 2개)", c.buy("pc_p") and c.army == ["h", "p", "p"])
	check("남길 칸 처음 1", c.keep_slots() == 1)
	c.best = 3
	check("3단계 깨면 2칸", c.keep_slots() == 2)
	c.lose(["a:0", "a:2"])
	check("지면 고른 것만 남음", c.army == ["h", "p"] and c.stage == 1)
	var x := RunState.new(5)
	x.take("r")
	var y := RunState.new(5)
	y.take("r")
	check("상점 = 시드가 같으면 같음", x.roll_offers() == y.roll_offers())

func _engine() -> void:
	var e := FishEngine.new()
	e.think_ms = 300
	root.add_child(e)
	e.start()
	for i in 200:
		if e.available():
			break
		await process_frame
		await create_timer(0.05).timeout
	if not e.available():
		print("SKIP 엔진 없음 (node 또는 engine/native/fairy-stockfish)")
		return
	check("엔진 준비", true)
	# 아마존을 알아보나: 백 아마존 a1 → 메이트 2 (a1g7)
	var res := []
	e.best_move.connect(func(m: String, cp: int, mt: int) -> void: res.append([m, cp, mt]))
	e.think("4k3/6pp/8/8/8/8/8/A3K3 w - - 0 1")
	for i in 200:
		if not res.is_empty():
			break
		await create_timer(0.05).timeout
	check("엔진이 아마존 걸음을 앎 (메이트 수)", not res.is_empty() and res[0][2] > 0, str(res))
	# 흑 차례: 둔 수가 우리 규칙에서도 합법
	res.clear()
	var rs8 := RunState.new(1)
	rs8.take("rnbqbnrpppppppp")
	var fen := rs8.stage_fen(8)
	var b := Board.from_fen(fen)
	b.play("e2e4")
	e.think(b.to_fen())
	for i in 200:
		if not res.is_empty():
			break
		await create_timer(0.05).timeout
	check("엔진 수 = 우리 규칙에서 합법", not res.is_empty() and res[0][0] in b.legal_moves(), str(res))
	e.queue_free()
