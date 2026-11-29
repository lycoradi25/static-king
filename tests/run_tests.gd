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
	var promo := Board.from_fen("7k/P7/8/8/8/8/8/K7 w - - 0 1")
	check("승급 = 퀸", "a7a8q" in promo.legal_moves())

func _run_state() -> void:
	var rs := RunState.new(7)
	check("단계 8개", rs.stage_count() == 8)
	for s in range(1, 9):
		var b := Board.from_fen(rs.stage_fen(s))
		check("단계 %d 판이 됨 (두 킹 · 백 차례 · 수 있음)" % s, b.king_sq(true) >= 0 and b.king_sq(false) >= 0 and b.white_to_move and not b.legal_moves().is_empty() and not b.copy().attacked(b.king_sq(false), true))
	rs.coins = 100
	check("나이트 → 아크비숍 사기", rs.buy("n_h"))
	check("나이트라이더 갈래는 닫힘", not "n_i" in rs.candidates())
	check("아크비숍 → 아마존 열림", "h_a" in rs.candidates())
	check("룩 → 챈슬러 사기", rs.buy("r_c"))
	var f4 := rs.stage_fen(4)
	check("4단계 g1 = 아크비숍, h1 = 챈슬러, 캐슬링 없음", f4.split(" ")[0].ends_with("2B1K1HC") and f4.split(" ")[2] == "k", f4)
	check("덤 나이트 사기", rs.buy("x_n"))
	var f1 := Board.from_fen(rs.stage_fen(1))
	check("덤 기물 = 강화 따라감 (b1 아크비숍)", f1.sq[Board.name_to_sq("b1")] == "H")
	check("남길 칸 처음 1", rs.keep_slots() == 1)
	rs.best = 3
	check("3단계 깨면 2칸", rs.keep_slots() == 2)
	rs.lose(["u:n"])
	check("지면 고른 것만 남음", rs.upgrades == {"n": "h"} and rs.extras.is_empty() and rs.stage == 1)
	var a := RunState.new(5).roll_offers()
	var b2 := RunState.new(5).roll_offers()
	check("상점 = 시드가 같으면 같음", a == b2, str(a))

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
	var fen := RunState.new(1).stage_fen(8)
	var b := Board.from_fen(fen)
	b.play("e2e4")
	e.think(b.to_fen())
	for i in 200:
		if not res.is_empty():
			break
		await create_timer(0.05).timeout
	check("엔진 수 = 우리 규칙에서 합법", not res.is_empty() and res[0][0] in b.legal_moves(), str(res))
	e.queue_free()
