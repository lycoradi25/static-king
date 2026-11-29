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
	_tactics()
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
	rs.coins = 1000
	var g1 := Board.name_to_sq("g1")
	check("나이트 → 나이트라이더 → 갈래 기수", rs.buy("n_i", g1) and rs.buy("i_f", g1) and rs.army[g1] == "f")
	var d1 := Board.name_to_sq("d1")
	check("퀸 → 아마존 → 검은 여왕", rs.buy("q_a", d1) and rs.buy("a_w", d1) and rs.army[d1] == "w")

func _tactics() -> void:
	var pay := {"check": 1, "fork": 3, "discover": 3, "discover_check": 5}
	# 나이트 포크: e5 → c6? 아니고 d5→c7 이 킹 e8 · 룩 a8 을 같이 노림
	var b := Board.from_fen("r3k3/8/8/3N4/8/8/8/4K3 w - - 0 1")
	var before := b.copy()
	b.play("d5c7")
	var got := Tactics.after_move(before, b, "d5c7", pay, {})
	var kinds := got.map(func(t: Array) -> String: return t[0])
	check("포크 + 체크 찾음", "fork" in kinds and "check" in kinds, str(got))
	var seen := {}
	Tactics.after_move(before, b, "d5c7", pay, seen)
	check("같은 포크는 한 번만", Tactics.after_move(before, b, "d5c7", pay, seen).filter(func(t: Array) -> bool: return t[0] == "fork").is_empty())
	# 디스커버드: 비숍 b2 앞 나이트 c3 이 비켜서 h8 룩을 노림
	var b2 := Board.from_fen("k6r/8/8/8/8/2N5/1B6/K7 w - - 0 1")
	var bf2 := b2.copy()
	b2.play("c3b5")
	var g2 := Tactics.after_move(bf2, b2, "c3b5", pay, {})
	check("디스커버드 어택 찾음", g2.any(func(t: Array) -> bool: return t[0] == "discover"), str(g2))
	# 디스커버드 체크: 룩 e1 앞 나이트 e4 가 비킴 → 킹 e8
	var b3 := Board.from_fen("4k3/8/8/8/4N3/8/8/K3R3 w - - 0 1")
	var bf3 := b3.copy()
	b3.play("e4c5")
	var g3 := Tactics.after_move(bf3, b3, "e4c5", pay, {})
	check("디스커버드 체크 찾음", g3.any(func(t: Array) -> bool: return t[0] == "disc_check"), str(g3))
	# 아무 일 없는 수
	var b4 := Board.from_fen(RunState.START)
	var bf4 := b4.copy()
	b4.play("e2e4")
	check("평범한 수 = 돈 없음", Tactics.after_move(bf4, b4, "e2e4", pay, {}).is_empty(), str(Tactics.after_move(bf4, b4, "e2e4", pay, {})))

func _run_state() -> void:
	var rs := RunState.new(7)
	check("처음 = 처음 배치 그대로", rs.start_fen() == RunState.START, rs.start_fen())
	check("군대 15개", rs.army.size() == 15)
	var g1 := Board.name_to_sq("g1")
	var a2 := Board.name_to_sq("a2")
	check("g1 나이트 업그레이드 = 나이트라이더 · 아크비숍", rs.upgrades_for(g1) == ["n_i", "n_h"], str(rs.upgrades_for(g1)))
	check("돈 없으면 못 삼", not rs.buy("n_h", g1))
	rs.coins = 100
	var p1 := rs.price("n_h")
	check("g1 나이트 → 아크비숍", rs.buy("n_h", g1) and rs.army[g1] == "h")
	check("b1 나이트는 그대로", rs.army[Board.name_to_sq("b1")] == "n")
	check("값이 오름 (산 수만큼)", rs.price("n_h") > p1, "%d → %d" % [p1, rs.price("n_h")])
	check("폰 → 나이트", rs.buy("p_n", a2) and rs.army[a2] == "n")
	check("다른 기물 업그레이드는 안 됨", not rs.buy("q_a", g1))
	var f := Board.from_fen(rs.start_fen())
	check("판 = g1 아크비숍 · a2 나이트", f.sq[g1] == "H" and f.sq[a2] == "N", rs.start_fen())
	var c := rs.coins
	rs.lose()
	check("지면 산 것 · 돈 그대로, 도전 +1", rs.army[g1] == "h" and rs.coins == c and rs.games == 2)
	var x := RunState.new(1)
	x.coins = 1000
	var total := 0
	for i in 8:
		total += x.price("n_i")
		x.bought += 1
	check("8번 사면 값이 크게 오름", x.price("n_i") >= 6 * 6, str(x.price("n_i")))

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
	var fen := RunState.START
	var b := Board.from_fen(fen)
	b.play("e2e4")
	e.think(b.to_fen())
	for i in 200:
		if not res.is_empty():
			break
		await create_timer(0.05).timeout
	check("엔진 수 = 우리 규칙에서 합법", not res.is_empty() and res[0][0] in b.legal_moves(), str(res))
	e.queue_free()
