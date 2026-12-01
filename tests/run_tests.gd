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
	_store()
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
	# 요정 기물: 빈 판 가운데 (d4) 에서 갈 수 있는 칸 수 (걸음 = data/pieces.cfg 의 betza)
	for pair in [["AMAZON", 35], ["ARCHB", 21], ["CHANCEL", 22], ["NRIDER", 12], ["DHORSE", 17], ["LANCE", 4],
			["SILVER", 5], ["GOLD", 6], ["BERO", 2], ["CAMEL", 8], ["ZEBRA", 8], ["BUFFALO", 24], ["FERS", 4],
			["ELERIDER", 8], ["EBISHOP", 13], ["DROOK", 14], ["POLEROOK", 14], ["EMPRESS", 27 + 8], ["CENTAUR", 16], ["HOPPER", 0]]:
		var b := Board.from_fen("k7/8/8/8/3(%s)4/8/8/7K w - - 0 1" % pair[0])
		var n := b.legal_from(Board.name_to_sq("d4")).size()
		check("요정 행마 %s d4" % pair[0], n == pair[1], str(n))
	check("FEN 괄호 이름 되돌리기", Board.from_fen("k7/8/8/8/3(LANCE)4/8/8/7K w - - 0 1").to_fen().begins_with("k7/8/8/8/3(LANCE)4/"))
	# 대포: 룩처럼 가고 하나 넘어서만 잡음
	var cn := Board.from_fen("k2r4/8/3p4/8/3(PCANNON)4/8/8/7K w - - 0 1")
	var cm := cn.legal_from(Board.name_to_sq("d4"))
	check("대포 = 넘어서 d8 잡음, d6 은 못 잡음", cm.size() == 12 and "d4d8" in cm and not "d4d6" in cm, str(cm))
	var gh := Board.from_fen("k7/8/8/3P4/3(HOPPER)4/8/8/7K w - - 0 1")
	check("메뚜기 = 넘은 바로 뒤", gh.legal_from(Board.name_to_sq("d4")) == ["d4d6"], str(gh.legal_from(Board.name_to_sq("d4"))))
	var rc := Board.from_fen("3k4/8/3p4/8/3(RCANNON)4/8/8/7K b - - 0 1")
	check("룩 대포: 넘어서 킹 체크", rc.in_check())
	var am := Board.from_fen("4k3/8/3(AMAZON)4/8/8/8/8/4K3 b - - 0 1")
	check("아마존 나이트 걸음 체크", am.in_check())
	var wing := Board.from_fen("k7/8/8/8/8/8/3P4/7K w - - 0 1")
	wing.meta[Board.name_to_sq("d2")] = {"walks": ["fmF"]}
	var wm := wing.legal_from(Board.name_to_sq("d2"))
	check("날개 폰 = 앞 대각선도", "d2c3" in wm and "d2e3" in wm and "d2d4" in wm, str(wm))
	var mate := Board.from_fen("4k3/4Q3/4K3/8/8/8/8/8 b - - 0 1")
	check("메이트 알아봄", mate.is_mate())
	check("킹 대 킹 = 무승부", Board.from_fen("4k3/8/8/8/8/8/8/4K3 w - - 0 1").is_dead_draw())
	check("킹+나이트 대 킹 = 무승부", Board.from_fen("4k3/8/8/8/8/8/8/3NK3 b - - 0 1").is_dead_draw())
	check("킹+룩 대 킹 ≠ 무승부", not Board.from_fen("4k3/8/8/8/8/8/8/3RK3 b - - 0 1").is_dead_draw())
	check("킹+폰 대 킹 ≠ 무승부", not Board.from_fen("4k3/8/8/8/8/8/3P4/4K3 b - - 0 1").is_dead_draw())
	check("백 킹만 남음", Board.from_fen("4k3/6pp/8/8/8/8/8/4K3 w - - 0 1").only_king(true))
	var promo := Board.from_fen("7k/P7/8/8/8/8/8/K7 w - - 0 1")
	check("승급 = 퀸", "a7a8q" in promo.legal_moves())

func _white(fen: String, m: String) -> Array:
	var b := Board.from_fen(fen)
	var before := b.copy()
	b._apply(m)
	return [b, Monsters.after_white(before, b, m)]

func _black(fen: String, m: String) -> Array:
	var b := Board.from_fen(fen)
	var before := b.copy()
	b._apply(m)
	return [b, Monsters.after_black(before, b, m)]

func _kills(evs: Array) -> Array:
	return evs.filter(func(e: Dictionary) -> bool: return e["k"] == "kill").map(func(e: Dictionary) -> String: return Board.sq_name(e["sq"]))

func _monsters() -> void:
	var r := _white("4k3/8/2r5/5q2/8/8/2(FORKRIDER)5/4K3 w - - 0 1", "c2d4")
	check("갈래 기수 포크 → 퀸 바로 잡음", _kills(r[1]) == ["f5"], str(r[1]))
	r = _white("4k3/8/8/3p4/3n4/8/8/3(SIEGE)K3 w - - 0 1", "d1d4")
	check("공성탑 관통 → 뒤 폰도 잡음", _kills(r[1]) == ["d5"], str(r[1]))
	r = _white("4k3/8/3p4/2ppp3/8/3p4/8/3(MORTAR)K3 w - - 0 1", "d1d5")
	check("박격포 = 넘어서 잡고 옆 폰 터짐", _kills(r[1]).size() == 3 and not "d3" in _kills(r[1]), str(_kills(r[1])))
	r = _white("4k3/8/1pnp4/8/8/8/8/2(FLAIL)1K3 w - - 0 1", "c1c6")
	check("철퇴 = 양옆 폰 부숨", _kills(r[1]).size() == 2 and "b6" in _kills(r[1]) and "d6" in _kills(r[1]), str(_kills(r[1])))
	r = _white("k7/8/3(HERO)4/8/8/8/8/7K w - - 0 1", "d6f8")
	check("영웅 끝 줄 → 아마존", r[0].sq[Board.name_to_sq("f8")] == "AMAZON")
	r = _white("4k3/8/3pq3/8/8/8/8/3(THUNDER)K3 w - - 0 1", "d1d2")
	check("천둥말: 안 잡으면 기절 없음", (r[0] as Board).flags.get("frozen", []).is_empty())
	r = _white("4k3/8/8/3pq3/8/2(THUNDER)5/8/4K3 w - - 0 1", "c3d5")
	check("천둥말: 잡으면 옆 퀸 기절", Board.name_to_sq("e5") in (r[0] as Board).flags.get("frozen", []), str(r[1]))
	var bm := Monsters.black_moves(r[0])
	check("기절한 퀸은 못 움직임", not bm.is_empty() and bm.all(func(x: String) -> bool: return not x.begins_with("e5")))
	r = _white("4k3/8/8/2n1n3/8/3(HOUND)4/8/4K3 w - - 0 1", "d3c5")
	check("사냥개: 잡으면 한 번 더 (잡기만)", r[1].any(func(e: Dictionary) -> bool: return e["k"] == "again" and e["caps"]))
	r = _white("4k3/8/8/8/8/8/8/(TSARINA)3K3 w - - 0 1", "a1a4")
	check("여제 체크 → 킹만", (r[0] as Board).flags.get("king_only", false))
	r = _white("4k3/8/8/8/8/8/1r6/(MIMIC)3K3 w - - 0 1", "a1b2")
	check("흉내쟁이: 잡은 룩 걸음 더함", "R" in (r[0] as Board).meta.get(Board.name_to_sq("b2"), {}).get("walks", []), str(r[0].meta))
	r = _white("3pk3/3p4/8/8/3p4/8/8/3(CHAIN)K3 w - - 0 1", "d1d7")
	check("연쇄포: 넘은 적도 잡음", _kills(r[1]) == ["d4"], str(r[1]))
	# 지키기
	r = _black("3rk3/8/8/8/8/8/3P4/3(KEEPER)K3 b - - 0 1", "d8d2")
	check("수호자: 잡힘을 막고 되돌림", r[0].sq[Board.name_to_sq("d2")] == "P" and r[0].sq[Board.name_to_sq("d8")] == "r", r[0].to_fen())
	r = _black("3rk3/8/8/8/8/8/3P4/2(SHIELD)1K3 b - - 0 1", "d8d2")
	check("방패병: 대신 죽음", r[0].sq[Board.name_to_sq("c1")] == "P" and r[0].sq[Board.name_to_sq("d2")] == "r", r[0].to_fen())
	r = _black("3rk3/8/8/8/3(SPLITTER)4/8/8/7K b - - 0 1", "d8d4")
	check("분열체: 폰 둘 생김", r[1].filter(func(e: Dictionary) -> bool: return e["k"] == "spawn").size() == 2, str(r[1]))
	r = _black("3rk3/8/8/8/3(HYDRA)4/8/8/7K b - - 0 1", "d8d4")
	check("히드라: 나이트 둘", r[1].filter(func(e: Dictionary) -> bool: return e["k"] == "spawn" and e["p"] == "N").size() == 2, str(r[1]))
	# 누르는 능력
	var nb := Board.from_fen("4k3/8/8/2pqp3/3(NUKE)4/8/8/4K3 w - - 0 1")
	var nk := Monsters.press(nb, Board.name_to_sq("d4"))
	check("핵폭탄: 둘레 적 사라짐 + 자기도", _kills(nk).size() == 3 and nb.sq[Board.name_to_sq("d4")] == "", str(nk))
	var bh := Board.from_fen("4k3/8/8/2pqp3/3(BLACKHOLE)4/8/8/4K3 w - - 0 1")
	check("블랙홀: 판마다 1번", Monsters.press(bh, Board.name_to_sq("d4")).size() == 3 and not Monsters.can_press(bh, Board.name_to_sq("d4")))
	var ab := Board.from_fen("4k3/8/8/8/8/8/PPP5/(ARCHANGEL)3K3 w - - 0 1")
	Monsters.on_start(ab)
	var wings := 0
	for i in 64:
		if ab.meta.get(i, {}).get("wing", false):
			wings += 1
	check("대천사: 폰 둘에 날개", wings == 2)
	# 엔진 판: 요정 기물 → 이번 판 글자
	var v := Pieces.build_engine(["lance", "forkrider", "nrider", "amazon"])
	var eb := Board.from_fen("4k3/8/8/8/8/8/3(LANCE)4/2(FORKRIDER)1K(NRIDER)1(AMAZON) w - - 0 1")
	var ef := eb.to_engine_fen()
	check("엔진 판 = 한 글자 · 같은 걸음은 같은 글자", not "(" in ef and ef.split(" ")[0].ends_with("2%s1K%s1%s" % [Pieces.engine_letter("FORKRIDER"), Pieces.engine_letter("NRIDER"), Pieces.engine_letter("AMAZON")]) and Pieces.engine_letter("FORKRIDER") == Pieces.engine_letter("NRIDER"), ef + "\n" + v[1])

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
	check("g1 나이트 갈래 5개", rs.upgrades_for(g1) == ["n_nrider", "n_centaur", "n_camel", "n_zebra", "n_archb"], str(rs.upgrades_for(g1)))
	check("돈 없으면 못 삼", not rs.buy("n_archb", g1))
	rs.coins = 100
	var p1 := rs.price("n_archb")
	check("g1 나이트 → 아크비숍", rs.buy("n_archb", g1) and rs.army[g1] == "archb")
	check("b1 나이트는 그대로", rs.army[Board.name_to_sq("b1")] == "n")
	check("값이 오름 (산 수만큼)", rs.price("n_archb") > p1, "%d → %d" % [p1, rs.price("n_archb")])
	check("폰 → 나이트", rs.buy("p_n", a2) and rs.army[a2] == "n")
	check("다른 기물 업그레이드는 안 됨", not rs.buy("q_amazon", g1))
	var f := Board.from_fen(rs.start_fen())
	check("판 = g1 아크비숍 · a2 나이트", f.sq[g1] == "ARCHB" and f.sq[a2] == "N", rs.start_fen())
	var c := rs.coins
	rs.lose()
	check("지면 산 것 · 돈 그대로, 도전 +1", rs.army[g1] == "archb" and rs.coins == c and rs.games == 2)
	var x := RunState.new(1)
	for i in 8:
		x.bought += 1
	check("8번 사면 값이 크게 오름", x.price("n_nrider") >= 7 * 7, str(x.price("n_nrider")))
	# 모든 업그레이드 · 합체 이름이 기물표에 있음
	var bad: Array[String] = []
	for id in x._tree.get_sections():
		if id == "run":
			continue
		for key in ["from", "to", "core"]:
			var code := str(x._tree.get_value(id, key, "p"))
			if not Pieces.exists(code):
				bad.append(id + ":" + code)
		for m in x.mats(id):
			if not Pieces.exists(m):
				bad.append(id + ":" + m)
	check("트리 이름 = 기물표에 다 있음", bad.is_empty(), str(bad))
	var all_br := x.branches("p")
	check("폰 진화 트리 → 핵폭탄 폰까지", all_br.any(func(pth: Array) -> bool: return pth.back() == "nuke"), str(all_br.size()))
	# 합체: d2 박격포 + c2 · e2 창병 희생 → 핵폭탄 폰 (e2 는 처음부터 킹을 노려서 중심으로 못 씀)
	var fz := RunState.new(2)
	fz.coins = 500
	var e2 := Board.name_to_sq("d2")
	var d2 := Board.name_to_sq("c2")
	var f2 := Board.name_to_sq("e2")
	fz.army[e2] = "mortar"
	fz.army[d2] = "lance"
	fz.army[f2] = "lance"
	check("재료 아닌 칸은 못 고름", not fz.can_pick("fuse_nuke", e2, [], Board.name_to_sq("a2")))
	check("창병은 고를 수 있음", fz.can_pick("fuse_nuke", e2, [], d2))
	check("재료 하나로는 합체 못 함", not fz.can_fuse("fuse_nuke", e2, [d2]))
	check("합체 → 핵폭탄 폰, 재료 사라짐", fz.fuse("fuse_nuke", e2, [d2, f2]) and fz.army[e2] == "nuke" and not fz.army.has(d2) and not fz.army.has(f2))
	var fb := Board.from_fen(fz.start_fen())
	check("합체한 판 = 재료 칸 빔", fb.sq[e2] == "NUKE" and fb.sq[d2] == "" and fb.sq[f2] == "", fz.start_fen())
	# 하드 모드: 2판 질 때마다 기계 기물 하나 강화 (미리 정해 둔 것), 2단계까지
	var hd := RunState.new(4)
	hd.set_hard()
	var plan: Dictionary = hd.enemy_next.duplicate()
	hd.lose()
	check("하드: 1판 지면 아직 그대로 (예고만)", hd.enemy_last.is_empty() and int(hd.enemy_next["in"]) == 1)
	hd.lose()
	var esq: int = plan["sq"]
	check("하드: 2판 지면 예고한 기계 기물 강화", hd.enemy[esq] == hd.item_letter(plan["id"]) and hd.enemy_last.size() == 3, str(hd.enemy_last))
	var hb := Board.from_fen(hd.start_fen())
	check("하드: 판에 강화한 기계 기물", hb.sq[esq] == hd.enemy[esq] and not Board.is_white(hb.sq[esq]), hd.start_fen())
	for k in 30:
		hd.lose()
	var top_tier := 0
	for i in hd.enemy:
		top_tier = maxi(top_tier, Pieces.tier(hd.enemy[i]))
	check("하드: 기계는 2단계 걸음까지만 (능력 괴물 없음)", top_tier <= 2, str(hd.enemy))
	check("하드: 엔진에 기계 기물 걸음도", hd.enemy.values().all(func(c: String) -> bool: return c in hd.engine_codes()))
	check("보통 모드: 기계 그대로", RunState.new(4).start_fen() == RunState.START)
	check("기물까지 가는 길", RunState.new(1).path_to("guard") == ["p", "bero", "guard"], str(RunState.new(1).path_to("guard")))

	# 캐슬링: 룩을 키워도 됨 · 킹을 키운 건 아님
	var cr := RunState.new(5)
	cr.army[7] = "chancel"
	var cb := Board.from_fen(cr.start_fen())
	cb.sq[5] = ""
	cb.sq[6] = ""
	check("룩을 챈슬러로 키워도 캐슬링 권리", cb.castle.contains("K"), cb.castle)
	check("챈슬러와 캐슬링 = 챈슬러가 f1", "e1g1" in cb.legal_moves() and (func() -> bool: var c2 := cb.copy(); c2._apply("e1g1"); return c2.sq[5] == "CHANCEL" and c2.sq[6] == "K").call())
	# 폰 갈래만 잡는 능력 (도리깨 · 난동): 기계 은장 (폰에서 키움) 도 잡음
	var mb := Board.from_fen("4k3/8/8/2(silver)Pp3/8/8/8/4K3 w - - 0 1")
	var kills: Array = []
	Monsters._kill_if(mb, Board.name_to_sq("c5"), kills, "smash", true)
	Monsters._kill_if(mb, Board.name_to_sq("e5"), kills, "smash", true)
	Monsters._kill_if(mb, Board.name_to_sq("d5"), kills, "smash", true)
	check("폰만 잡는 능력 = 기계 폰 · 은장 잡음, 내 폰은 안 잡음", kills.size() == 2 and mb.sq[Board.name_to_sq("d5")] == "P", str(kills))
	# 핀볼 (14차): 결정적 · 돈 · 부서짐 · 구멍 · 장애물
	var pa := Pinball.new(11)
	var pc2 := Pinball.new(11)
	for pp in [pa, pc2]:
		pp.place(Board.name_to_sq("d5"), "n")
		pp.place(Board.name_to_sq("e4"), "b")
		pp.place(Board.name_to_sq("c3"), "r")
		pp.place(Board.name_to_sq("e6"), "p")
	var da := pa.drop(3.9)
	var dc := pc2.drop(3.9)
	check("핀볼: 같은 시드 = 같은 길", da["path"] == dc["path"] and da["coins"] == dc["coins"] and da["end"] == dc["end"])
	# 공 여러 개 (12-01 사용자 "핀볼이 빈 칸에 튕기며 돈 벌릴 때가 있어"): 시간 순서로 다시 그려도 돈 받는 칸엔 늘 기물이 있음
	var empty_hit := 0
	var hits_n := 0
	for sd in 30:
		var pg := Pinball.new(100 + sd)
		for nm in ["d6", "e5", "c5", "f6", "d4", "f4", "b6", "e3"]:
			pg.place(Board.name_to_sq(nm), "p" if sd % 2 == 0 else "n")
		var board0 := pg.pieces.duplicate(true)
		var starts := [{"x": 3.6, "at": 0.0}, {"x": 4.1, "at": 0.35}, {"x": 3.0, "at": 0.9}]
		var rs3 := pg.drop_group(starts)
		var evs: Array = []
		for k in rs3.size():
			for h in rs3[k]["hits"]:
				evs.append([float(h["t"]) + float(starts[k]["at"]), h])
		evs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for e in evs:
			var h: Dictionary = e[1]
			var sq := int(h["sq"])
			if sq < 0:
				continue
			hits_n += 1
			if not board0.has(sq):
				empty_hit += 1
				continue
			board0[sq]["hp"] = int(board0[sq]["hp"]) - 1
			if bool(h["broke"]):
				board0.erase(sq)
	check("핀볼: 공 3개 함께 = 빈 칸에서 돈 없음", empty_hit == 0 and hits_n > 20, "%d / %d" % [empty_hit, hits_n])
	var p1b := Pinball.new(11)
	for nm in ["d5", "e4", "c3", "e6"]:
		p1b.place(Board.name_to_sq(nm), "n")
	var p1c := Pinball.new(11)
	for nm in ["d5", "e4", "c3", "e6"]:
		p1c.place(Board.name_to_sq(nm), "n")
	check("핀볼: 공 하나 묶음 = 예전 drop 과 같음", p1b.drop(3.9)["path"] == p1c.drop_group([{"x": 3.9, "at": 0.0}])[0]["path"])
	var pe := Pinball.new(2)
	var ends_ok := true
	for t in 60:
		var r := pe.drop(0.3 + (t % 30) * 0.25)
		if r["end"] != "drain":
			ends_ok = false
	check("핀볼: 빈 판 공 60개 모두 바닥으로", ends_ok)
	# 공 바로 아래 기물: 부딪히면 돈, 안 깨지고 달아오름 (12-01 사용자 "기물들 부서지는거 빼면")
	var ph := Pinball.new(3)
	ph.place(Board.name_to_sq("d6"), "r")
	var dh := ph.drop(3.5)
	check("핀볼: 룩 아래로 떨어뜨리면 부딪힘 · 돈 3 이상", dh["hits"].size() >= 1 and int(dh["coins"]) >= 3, str(dh["coins"]))
	check("핀볼: 부딪히면 달아오름 (heat)", int(ph.pieces[Board.name_to_sq("d6")]["heat"]) >= 1)
	var pbk := Pinball.new(4)
	pbk.place(Board.name_to_sq("d6"), "p")
	var broke := false
	for t in 12:
		for h in pbk.drop(3.5)["hits"]:
			if bool(h["broke"]):
				broke = true
	check("핀볼: 폰을 12번 쳐도 안 깨짐", not broke and pbk.pieces.has(Board.name_to_sq("d6")))
	Pinball.cfg().set_value("ball", "break", 1.0)
	var pbo := Pinball.new(4)
	pbo.place(Board.name_to_sq("d6"), "p")
	for t in 12:
		pbo.drop(3.5)
	Pinball.cfg().set_value("ball", "break", 0.0)
	check("핀볼: break=1 이면 예전처럼 깨짐", not pbo.pieces.has(Board.name_to_sq("d6")))
	# 기본 못: 빈 판에 깔리고, 기물 둘레에는 없음 · 못에 맞으면 배수만 오름 (돈 0)
	var ppn := Pinball.new(8)
	var np0 := ppn.pins().size()
	ppn.place(Board.name_to_sq("d5"), "n")
	check("기본 못: 빈 판 25개 · 기물 둘레엔 없음", np0 == 25 and ppn.pins().size() < np0, "%d %d" % [np0, ppn.pins().size()])
	var pin_hit := false
	var pin_money := 0
	for t in 10:
		for h in Pinball.new(20 + t).drop(0.6 + t * 0.7)["hits"]:
			if int(h["sq"]) == -4:
				pin_hit = true
				pin_money += int(h["coins"])
	check("기본 못: 공이 맞음 · 돈은 0", pin_hit and pin_money == 0)
	# 연속 배수: 기물이 많은 판에서 배수가 오름 · 과열 뒤엔 돈 없음
	var pcm := Pinball.new(12)
	for nm in ["d6", "e5", "c5", "f6", "d4", "f4", "b6", "c7", "e7", "g5", "b4", "e3"]:
		pcm.place(Board.name_to_sq(nm), "n")
	var best := 1.0
	var paid_after := 0
	for t in 6:
		var rr := pcm.drop(1.5 + t)
		best = maxf(best, float(rr["best_mult"]))
		var nh := 0
		for h in rr["hits"]:
			if int(h["sq"]) >= 0 or int(h["sq"]) == -4:
				nh += 1
				if nh > int(Pinball.num("ball", "hits_max", 20)) + 2:
					paid_after += int(h["coins"])
	check("연속 배수가 오름 (×1.5 넘음) · 과열 뒤 돈 0", best > 1.5 and paid_after == 0, "%s %d" % [best, paid_after])
	# 장애물: 막기만 (돈 0 · 안 깨짐)
	var po := Pinball.new(5)
	po.place_obstacle(Board.name_to_sq("d6"), "q")
	var od := po.drop(3.5)
	check("장애물: 부딪혀도 돈 0 · 안 깨짐", od["hits"].is_empty() and int(od["coins"]) == 0 and po.pieces.has(Board.name_to_sq("d6")))
	check("장애물 칸에는 못 놓음", not po.place(Board.name_to_sq("d6"), "p"))
	# 구멍: 공 바로 아래면 빠짐
	var pho := Pinball.new(6)
	pho.holes.append(Board.name_to_sq("d7"))
	var hd1 := pho.drop(3.5)
	check("구멍: 처음엔 위로 뱉음 (공은 삶)", hd1["end"] != "hole" and hd1["hits"].any(func(h: Dictionary) -> bool: return int(h["sq"]) == -3), str(hd1["end"]))
	Pinball.cfg().set_value("ball", "hole_spit", 0.0)
	var hd2 := pho.drop(3.5)
	Pinball.cfg().set_value("ball", "hole_spit", 1.0)
	check("구멍: 뱉기를 다 쓰면 빠짐", hd2["end"] == "hole", str(hd2["end"]))
	check("구멍 칸에는 못 놓음", not pho.place(Board.name_to_sq("d7"), "p"))
	var pdig := Pinball.new(7)
	pdig.dig_holes(4)
	check("구멍 4개 · 1 줄에는 안 팜", pdig.holes.size() == 4 and pdig.holes.all(func(i: int) -> bool: return i >= 8))
	# 777 슬롯
	var sl := RunState.new(3)
	var syms := Slot.symbols(sl)
	check("릴 = 내 군대 16개 + 기계 퀸", syms.size() == 17 and syms.any(func(x: Dictionary) -> bool: return x["code"] == "k"), str(syms.size()))
	var nn := {"id": "1", "code": "n", "look": "n"}
	var cen := {"id": "6", "code": "centaur", "look": Pieces.look("centaur")}
	var pw := {"id": "8", "code": "p", "look": "p"}
	var qq := {"id": "Q", "code": "q", "look": "Q"}
	var st := {"id": "S", "code": "", "look": "S"}
	var j3 := Slot.judge([nn, nn, cen])
	check("나이트 · 나이트 · 켄타우로스 = 나이트 셋 · 가장 높은 기물", j3["triple"] == "n" and j3["best"] == "centaur", str(j3))
	var j2 := Slot.judge([nn, pw, nn])
	check("두 개 맞춤 = 그 두 릴이 황금", j2["triple"] == "" and j2["gold"] == [0, 2])
	check("★ 은 아무 갈래", Slot.judge([nn, st, nn])["triple"] == "n")
	check("♛ 하나라도 = 꽝", Slot.judge([nn, nn, qq])["queens"] == 1 and Slot.judge([nn, nn, qq])["triple"] == "")
	check("킹 셋 = 잭팟", Slot.judge([{"id": "4", "code": "k", "look": "k"}, st, st])["jackpot"])
	# 오늘 밤 대국 보너스 (12-01 사용자 결정): 777 셋 → 그날 밤 한 판만
	var tr := RunState.new(3)
	var tb1 := Tonight.grant(tr, {"triple": "n", "best": "centaur", "jackpot": false})
	check("나이트 셋 → e2 폰이 오늘 밤 켄타우로스", tb1["kind"] == "piece" and int(tb1["sq"]) == Board.name_to_sq("e2") and tb1["code"] == "centaur", str(tb1))
	var tb2 := Tonight.grant(tr, {"triple": "p", "best": "p", "jackpot": false})
	check("폰 셋 → e3 에 폰 하나 더", tb2["kind"] == "extra" and int(tb2["sq"]) == Board.name_to_sq("e3"))
	var tb3 := Tonight.grant(tr, {"triple": "k", "best": "k", "jackpot": true})
	check("잭팟 → 잡음 카드 +1", tb3["kind"] == "jam" and int(tr.cards.get("jam", 0)) == 1)
	var tl0 := Tonight.take(tr)
	tr.tonight_now = tl0
	var tfen := Board.from_fen(tr.start_fen({"tonight": tl0}))
	check("오늘 밤 판: e2 = 켄타우로스 · e3 = 폰 · 군대는 그대로", tfen.sq[Board.name_to_sq("e2")] == "CENTAUR" and tfen.sq[Board.name_to_sq("e3")] == "P" and tr.army[Board.name_to_sq("e2")] == "p" and not tr.stacks.has("tonight"), "%s %s" % [tfen.sq[Board.name_to_sq("e2")], tfen.sq[Board.name_to_sq("e3")]])
	var thd := RunState.new(3)
	thd.hard = true
	check("하드 모드: 폰 셋이어도 폰을 더하지 않음", Tonight.grant(thd, {"triple": "p", "best": "p"})["kind"] == "" and not thd.stacks.has("tonight"))
	check("오늘 밤 기물도 엔진 걸음에 들어감", "centaur" in tr.engine_codes())
	tr.tonight_now = []
	check("다음 판은 원래대로", Board.from_fen(tr.start_fen()).sq[Board.name_to_sq("e2")] == "P")
	check("레버 값 = cfg 대로 오름", Slot.lever_price(0) == 5 and Slot.lever_price(1) == 12 and Slot.lever_price(2) == 30)
	var lr := RandomNumberGenerator.new()
	lr.seed = 1
	var lr2 := RandomNumberGenerator.new()
	lr2.seed = 1
	check("슬롯: 같은 시드 = 같은 릴", str(Slot.pull(syms, lr)) == str(Slot.pull(syms, lr2)))
	var odds := {}
	for k in syms:
		if k["id"] != "Q" and k["look"] != "p":
			odds[k["id"]] = 0.0
	check("확률 조작: 뺀 기물은 릴에 없음", Slot.symbols(sl, odds).size() == 9, str(Slot.symbols(sl, odds).size()))
	var later := RunState.new(3)
	later.games = 9
	check("기계 퀸은 판이 갈수록 커짐", Slot.queen_w(later) > Slot.queen_w(sl))
	# 확률 단말기
	var oq := RunState.new(3)
	oq.coins = 100
	check("단말기: 폰 빼기 (무게 0) → 릴에서 빠짐", Odds.tune(oq, "8", -1) and Odds.symbols(oq).size() == 16 and oq.coins == 97)
	check("단말기: 두 번째 값 5", Odds.tune_price(oq) == 5)
	var q0 := Slot.chance(Odds.symbols(oq), Slot.QUEEN)
	check("단말기: 기계 퀸 줄이기 → 꽝 확률 줆", Odds.cut_queen(oq) and Slot.chance(Odds.symbols(oq), Slot.QUEEN) < q0)
	check("단말기: 폰 종족 1단계", Odds.up_tribe(oq, "p") and Odds.tribe_lv(oq, "p") == 1)
	var pt := Pinball.new(1)
	pt.tribe = Odds.tribe(oq)
	check("종족 강화가 핀볼에: 폰 돈 2", pt.base_money({"obst": false, "look": "p", "tier": 0}) == 2)
	# 부적 (14차): 핀볼에 들어감
	var cr2 := RunState.new(3)
	cr2.charms.assign(["frame", "tough"])
	check("금 테: 바로 아래 강철 받침 ×2 = 튕김 +2단계", Charms.total(cr2, "tough") == 2)
	var pm := Pinball.new(1)
	pm.mods = {"tough": 2, "pawn": 1}
	check("부적 mods: 폰 돈 2", pm.base_money({"obst": false, "look": "p", "tier": 0}) == 2)
	var psv := Pinball.new(9)
	psv.mods = {"safety": 1}
	var dsv := psv.drop(4.0)
	check("받침: 바닥에서 한 번 튕겨 올림", dsv["hits"].any(func(h: Dictionary) -> bool: return int(h["sq"]) == -2), str(dsv["end"]))
	for id in Charms.all():
		if Charms.name_of(id, 0) == id or Charms.group(id) == "":
			check("부적 자료: " + id, false)
	# 상납금 (5일마다)
	check("상납: 5 · 10일째 밤", Tribute.due(5) and Tribute.due(10) and not Tribute.due(4))
	check("상납: 1주 40 · 2주 98 · 3주 137", Tribute.amount(1) == 40 and Tribute.amount(2) == 98 and Tribute.amount(3) == 137, "%d %d" % [Tribute.amount(2), Tribute.amount(3)])
	check("상납: 6일째 = 2주 1일 · 4일 남음", Tribute.week_of(6) == 2 and Tribute.day_in_week(6) == 1 and Tribute.days_left(6) == 4)
	check("모자람 경고: 이틀 전부터", Tribute.short(3, 10) == 30 and Tribute.short(2, 10) == 0 and Tribute.short(5, 50) == 0)
	# 상점에 부적: 첫 상점엔 없고 두 번째부터 3개, 사면 값 오름 · 칸 3개 · 팔기
	var sr := RunState.new(9)
	sr.lose()
	check("첫 상점부터 부적 3개 (13차)", sr.offers.size() == 3)
	sr.lose()
	check("상점마다 부적 3개 (하드 전용 빼고)", sr.offers.size() == 3 and not "remote" in sr.offers, str(sr.offers))
	sr.coins = 500
	var b0 := sr.bought
	var first: String = sr.offers[0]
	check("부적 사기", sr.buy_charm(first) and sr.charms == [first] and sr.bought == b0 + 1)
	sr.charms.assign(["combo_up", "piggy", "tough", "star"])
	sr.offers.assign(["plug"])
	check("칸이 꽉 차면 못 삼", not sr.can_buy_charm("plug"))
	var c1 := sr.coins
	var half := int(Charms.val("combo_up", "price", 5)) / 2
	check("팔기 = 처음 값 절반", sr.sell_charm(0) == half and sr.coins == c1 + half and sr.charms.size() == 3)
	# 되돌리기 · 이어 가기 (스냅숏)
	var ur := RunState.new(4)
	ur.coins = 30
	var snap := ur.snapshot()
	ur.buy("p_lance", 8)
	ur.restore(snap)
	check("되돌리기: 산 것 · 돈 · 값이 돌아옴", ur.coins == 30 and ur.army[8] == "p" and ur.bought == 0)
	var hq := RunState.new(5)
	hq.army[8] = "lance"
	hq.coins = 77
	hq.charms.assign(["bounty"])
	var carry := hq.snapshot()
	var h2 := RunState.new(6)
	h2.restore(carry)
	h2.set_hard(2)
	var changed := 0
	var base_e := RunState.new(1).enemy
	for k in h2.enemy:
		if h2.enemy[k] != base_e[k]:
			changed += 1
	check("하드로 이어 가기: 군대 · 돈 · 부적 그대로", h2.army[8] == "lance" and h2.coins == 77 and h2.charms == ["bounty"])
	check("하드로 이어 가기: 기계가 미리 강화 2개", changed == 2, str(h2.enemy))

	# 처음부터 킹을 노리는 자리 막기 (e2 대포 → 첫 수 메이트, 11-30 시뮬레이션에서 찾음)
	var ck := RunState.new(1)
	ck.coins = 500
	ck.army[Board.name_to_sq("e2")] = "lance"
	ck.army[Board.name_to_sq("d2")] = "lance"
	check("e2 창병 → 대포 폰은 못 삼 (e8 킹을 노림)", not ck.can_buy("lance_pcannon", Board.name_to_sq("e2")))
	check("d2 창병 → 대포 폰은 됨", ck.can_buy("lance_pcannon", Board.name_to_sq("d2")))
	var hk := RunState.new(7)
	hk.set_hard()
	var bad_e := 0
	for t in 40:
		hk.lose()
		var hkb := Board.from_fen(hk.start_fen())
		if hkb.attacked(hkb.king_sq(true), false):
			bad_e += 1
	check("하드: 기계 강화가 처음부터 내 킹을 노리지 않음 (40판)", bad_e == 0, str(hk.enemy))
	var rr := RunState.new(9)
	rr.games = 3
	rr.coins = 10
	rr.roll_offers()
	var o1 := rr.offers.duplicate()
	check("다시 뽑기: 2원 → 다음은 3원", rr.reroll() and rr.coins == 8 and rr.reroll_price() == 3 and rr.offers.size() == 3, str(o1) + str(rr.offers))
	rr.coins = 100
	check("칸 늘리기 4 → 5", rr.buy_slot() and rr.slots == 5)
	var hr := RunState.new(3)
	hr.army[d2] = "hero"
	check("영웅이 있으면 엔진에 아마존도", "amazon" in hr.engine_codes())

## 사기 · 가게 · 새 부적 (11-30)
func _store() -> void:
	var rs := RunState.new(4)
	rs.coins = 100
	check("부적 칸 4 에서 시작", rs.slots == 4)
	check("용병: d3 에 폰", Store.buy(rs, "merc") and rs.army.get(Board.name_to_sq("d3"), "") == "p" and rs.mercs == 1)
	check("용병 둘째는 더 비쌈 · e3", Store.item_price(rs, "merc") > 10 and Store.buy(rs, "merc") and rs.army.has(Board.name_to_sq("e3")))
	check("용병 셋째는 못 삼", Store.why_not(rs, "merc") == "full")
	var f := Board.from_fen(rs.start_fen())
	check("용병이 판에", f.sq[Board.name_to_sq("d3")] == "P")
	check("주식 값: 기계가 앞서면 비쌈", Store.stock_price(-900.0) > Store.stock_price(0.0) and Store.stock_price(600.0) <= Store.stock_price(0.0))
	rs.coins = 0
	check("빚: +30 · 갚을 36", Store.buy(rs, "loan") and rs.coins == 30 and rs.debt == 36)
	var st := Store.on_start(rs)
	check("판 시작에 빚 12 갚음", int(st["paid"]) == 12 and rs.debt == 24 and rs.coins == 18)
	rs.coins = 0
	var st2 := Store.on_start(rs)
	check("못 갚으면 20% 늘어남", st2["missed"] and rs.debt == 29)
	rs.coins = 50
	check("가게 효과는 다음 판 한 번", Store.buy(rs, "brown") and Store.why_not(rs, "brown") == "have")
	var st3 := Store.on_start(rs)
	check("판 시작에 꺼내고 비움", (st3["mods"] as Dictionary).has("brown") and rs.mods.is_empty())
	var pr := RunState.new(4)
	var pf := Board.from_fen(pr.start_fen({"pull": 1}))
	check("퓨즈 빼기: 기계 퀸이 빠짐", pf.sq[Board.name_to_sq("d8")] == "")
	var hd := RunState.new(5)
	hd.set_hard(2)
	var up := Store._best_upgrade(hd)
	var hf := Board.from_fen(hd.start_fen({"bribe_up": 1}))
	check("뇌물: 강화 기물이 처음 기물로", up >= 0 and Pieces.tier(hf.sq[up]) == 0, str(up))
	# 사기 값
	var cr := RunState.new(1)
	check("사기 값: 무르기 3 → 6 → 12", Store.cheat_price(cr, "undo", 0) == 3 and Store.cheat_price(cr, "undo", 2) == 12)
	check("묻기는 싸게: 1 → 2 → 3", Store.cheat_price(cr, "ask", 0) == 1 and Store.cheat_price(cr, "ask", 2) == 3)
	cr.coins = 100
	var cards_ok := Store.buy(cr, "jam") and Store.buy(cr, "jam") and Store.buy(cr, "jam") and Store.why_not(cr, "jam") == "full"
	check("카드: 잡음 3장까지", cards_ok and int(cr.cards["jam"]) == 3 and cr.coins == 100 - 18, "%s %d" % [cr.cards, cr.coins])
	cr.hard = true
	check("하드 ×1.5", Store.cheat_price(cr, "undo", 0) > Store.cheat_price(RunState.new(1), "undo", 0))
	# 주간 미션 (14차)
	var wr := RandomNumberGenerator.new()
	wr.seed = 3
	var wl := Weekly.roll(wr)
	var ids_ok := wl.size() == 5 and bool(wl[0]["red"]) and not bool(wl[1]["red"])
	var seen_ids := {}
	for m in wl:
		seen_ids[m["id"]] = true
		if Weekly.text(m, 0) == "?" or Weekly.text(m, 0) == "":
			ids_ok = false
	check("주간 미션: 5장 · 서로 다름 · 첫 장 빨강", ids_ok and seen_ids.size() == 5)
	var mb := Weekly.make("cap_b")
	check("상대 비숍 잡기: 나이트는 안 셈 · 비숍이면 성공", not Weekly.count(mb, "cap", "n") and Weekly.count(mb, "cap", "b") and bool(mb["ok"]))
	var mf2 := Weekly.make("fork2")
	Weekly.count(mf2, "tac", "fork")
	Weekly.count(mf2, "tac", "fork")
	check("포크 3번: 세 번째에 성공", not bool(mf2["ok"]) and Weekly.count(mf2, "tac", "fork"))
	var ms := Weekly.make("survive30")
	check("35수 버티기: 34 는 아님 · 35 면 성공", not Weekly.count(ms, "survive", 34) and Weekly.count(ms, "survive", 35))
	check("빨간 필수 못 하면 상납금 ×1.25", Weekly.tax(wl) == 1.25 and Weekly.tax([Weekly.make("cap_b")]) == 1.0)
	var wl2 := wl.duplicate(true)
	Weekly.reroll(wl2, 0, wr)
	check("바꾸기: 다른 미션 · 빨강 그대로", wl2[0]["id"] != wl[0]["id"] and bool(wl2[0]["red"]))
	check("바꾸기 값 3 → 6 → 12", Weekly.reroll_price(0) == 3 and Weekly.reroll_price(2) == 12)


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
	var res := []
	e.best_move.connect(func(m: String, cp: int, mt: int) -> void: res.append([m, cp, mt]))
	# 판마다 걸음 설정: 아마존을 알아보나 (백 아마존 a1 → 메이트)
	var v := Pieces.build_engine(["amazon"])
	e.set_variant(v[0], v[1])
	e.think(Board.from_fen("4k3/6pp/8/8/8/8/8/(AMAZON)3K3 w - - 0 1").to_engine_fen())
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
	# 요정 기물 걸음이 엔진과 같나: 엔진이 둔 백 수가 우리 규칙에서도 합법 (여러 판)
	var codes := ["lance", "pcannon", "silver", "gold", "bero", "fers", "elerider", "nrider", "centaur", "camel", "wildeb", "zebra", "buffalo", "archb",
		"dhorse", "hopper", "hawk", "ebishop", "chancel", "dking", "drook", "polerook", "rcannon", "amazon", "empress", "cqueen"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bad: Array[String] = []
	var plies := 0
	for round_i in 6:
		var rs := RunState.new(1)
		for k in 4:
			var keys := rs.army.keys()
			rs.army[keys[rng.randi_range(0, keys.size() - 1)]] = codes[rng.randi_range(0, codes.size() - 1)]
		var vv := Pieces.build_engine(rs.engine_codes())
		e.set_variant(vv[0], vv[1])
		var bb := Board.from_fen(rs.start_fen())
		for ply in 8:
			res.clear()
			e.think(bb.to_engine_fen())
			for i in 200:
				if not res.is_empty():
					break
				await create_timer(0.05).timeout
			var mv: String = res[0][0] if not res.is_empty() else ""
			if mv == "" or mv == "(none)":
				if not bb.legal_moves().is_empty():
					bad.append("엔진은 수 없음, 우리는 있음: " + bb.to_fen())
				break
			if not mv in bb.legal_moves():
				bad.append("%s %s" % [bb.to_fen(), mv])
				break
			bb._apply(mv)
			plies += 1
	check("엔진 걸음 = 우리 걸음 (요정 기물 판 6개, %d 수)" % plies, bad.is_empty() and plies >= 24, str(bad))
	# 수 세기 (perft 2) 를 엔진과 맞춰 봄: 요정 기물마다 한 판
	var lines: Array[String] = []
	e.line.connect(func(l: String) -> void: lines.append(l))
	var pbad: Array[String] = []
	for code in codes:
		var pb := Board.from_fen("r3k2r/pp1n1ppp/2p1bn2/3pp3/3PP3/2(%s)1B3/PPP2PPP/R3K2R w KQkq - 0 1" % code.to_upper())
		var pv := Pieces.build_engine([code])
		e.set_variant(pv[0], pv[1])
		lines.clear()
		e.send_raw("position fen " + pb.to_engine_fen())
		e.send_raw("go perft 2")
		var got := -1
		for i in 200:
			for l in lines:
				if l.begins_with("Nodes searched"):
					got = int(l.split(":")[1])
			if got >= 0:
				break
			await create_timer(0.03).timeout
		var ours := pb.perft(2)
		if got != ours:
			pbad.append("%s 엔진 %d 우리 %d" % [code, got, ours])
	check("수 세기 2수 = 엔진과 같음 (요정 기물 %d종)" % codes.size(), pbad.is_empty(), str(pbad))
	# 하드 모드: 기계 쪽 요정 기물 (흑은 앞뒤가 뒤집힘)
	pbad.clear()
	for code in codes:
		var pb := Board.from_fen("r3k2r/ppp2ppp/2n1(%s)3/3pp3/3PP3/2N1B3/PPP2PPP/R3K2R b KQkq - 0 1" % code)
		var pv := Pieces.build_engine([code])
		e.set_variant(pv[0], pv[1])
		lines.clear()
		e.send_raw("position fen " + pb.to_engine_fen())
		e.send_raw("go perft 2")
		var got := -1
		for i in 200:
			for l in lines:
				if l.begins_with("Nodes searched"):
					got = int(l.split(":")[1])
			if got >= 0:
				break
			await create_timer(0.03).timeout
		var ours := pb.perft(2)
		if got != ours:
			pbad.append("%s 엔진 %d 우리 %d" % [code, got, ours])
	check("수 세기 2수 = 엔진과 같음 (기계 쪽 요정 기물)", pbad.is_empty(), str(pbad))
	# 룩 갈래 기물로 캐슬링 (12-01 사용자 "가끔 캐슬링이 안될 때가 있어"): 엔진도 같은 수
	pbad.clear()
	for code in ["chancel", "drook", "polerook", "rcannon", "keeper"]:
		var pb := Board.from_fen("r3k2r/pp1n1ppp/2p1bn2/3pp3/3PP3/2N1B3/PPP2PPP/(%s)3K2(%s) w KQkq - 0 1" % [code.to_upper(), code.to_upper()])
		var pv := Pieces.build_engine([code])
		e.set_variant(pv[0], pv[1])
		lines.clear()
		e.send_raw("position fen " + pb.to_engine_fen())
		e.send_raw("go perft 2")
		var got := -1
		for i in 200:
			for l in lines:
				if l.begins_with("Nodes searched"):
					got = int(l.split(":")[1])
			if got >= 0:
				break
			await create_timer(0.03).timeout
		var ours := pb.perft(2)
		if got != ours or not "e1g1" in pb.legal_moves():
			pbad.append("%s 엔진 %d 우리 %d" % [code, got, ours])
	check("룩 갈래 캐슬링 = 엔진과 같음", pbad.is_empty(), str(pbad))
	# 고른 수만 (searchmoves): 기절 · 킹만
	res.clear()
	var sb := Board.from_fen(RunState.START)
	sb._apply("e2e4")
	e.set_variant(v[0] + "x", v[1].replace(v[0], v[0] + "x"))
	e.think(sb.to_engine_fen(), ["a7a6", "h7h6"])
	for i in 200:
		if not res.is_empty():
			break
		await create_timer(0.05).timeout
	check("엔진이 고른 수 안에서만 둠", not res.is_empty() and res[0][0] in ["a7a6", "h7h6"], str(res))
	e.queue_free()
