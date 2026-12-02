extends SceneTree
## 체스 벽돌깨기 시범판 (넷째판: 내려오는 버티기 + 상납금) 규칙 시험 (tools/test.sh 가 돌림).

var fails := 0

func check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("PASS ", name)
	else:
		fails += 1
		print("FAIL ", name, "  ", detail)

func _init() -> void:
	_determinism()
	_autoplay()
	_turn()
	_foes()
	_money()
	_spread()
	_late()
	_big()
	_fairy()
	print("RESULT ", "OK" if fails == 0 else "%d FAIL" % fails)
	quit(1 if fails > 0 else 0)

func run_auto(seed_v: int, max_level: int) -> BrickGame:
	var g := BrickGame.new(seed_v)
	for i in 2000000:
		g.auto()
		g.events.clear()
		g.step()
		if g.state == "over" or g.level > max_level:
			break
	return g

func run_turn(g: BrickGame) -> void:
	for i in 8000:
		g.step()
		if g.state != "fire":
			return

func empty_game() -> BrickGame:
	return BrickGame.new(1, false)

func _determinism() -> void:
	var a := run_auto(5, 15)
	var b := run_auto(5, 15)
	check("같은 시드 = 같은 결과", a.bank == b.bank and a.level == b.level and a.time == b.time, "%d/%d" % [a.level, b.level])

func _autoplay() -> void:
	var line := ""
	var lv := 0
	var past_tribute := 0
	for s in range(1, 11):
		var g := run_auto(s, 60)
		lv += g.level
		if g.paid > 0:
			past_tribute += 1
		line += "%d판%s(공%d·돈%d) " % [g.level, {"bottom": "↓", "tribute": "₩", "": "…"}[g.why], g.ball_count, g.bank]
	print("  자동 10번 (버틴 판 · ↓바닥 ₩상납 실패): ", line)
	check("자동으로 첫 상납을 내는 경우가 있음", past_tribute > 0, str(past_tribute))
	check("자동 평균 5판 넘게 버팀", lv > 50, str(lv / 10.0))

func _turn() -> void:
	var g := BrickGame.new(3)
	check("처음 = 몇 줄 깔고 시작 (내 기물 · 적 · 줍기)", g.bricks.size() >= 6 and g.pickups.size() == int(g.num("field", "start_rows", 3)))
	# 내 기물은 한 칸 내려오고, 새 줄이 생김 · 첫 공 자리에서 다음 발사
	g = empty_game()
	var m := g.add_brick("P", "me", 0, 3, 99)
	g.fire(70.0)
	var land := -1.0
	for i in 8000:
		g.step()
		for e in g.events:
			if e.t == "land" and land < 0.0:
				land = e.pos.x
		g.events.clear()
		if g.state != "fire":
			break
	check("판 끝: 내 기물 한 칸 내려옴 · 판 +1", m.r == 4 and g.level == 2, "%d %d" % [m.r, g.level])
	var top := 0
	for b in g.bricks:
		top += 1 if b.r == 1 else 0
	check("판 끝: 맨 위에 새 줄", top >= 1 and g.pickups.size() == 1)
	check("다음 판은 첫 공이 떨어진 곳에서", land >= 0.0 and is_equal_approx(g.launch_x, land))
	# 바닥 = 게임오버
	g = empty_game()
	g.add_brick("P", "me", 0, g.rows - 2, 999)
	g.fire(80.0)
	run_turn(g)
	check("내 기물이 맨 아래 줄에 닿으면 게임오버", g.state == "over" and g.why == "bottom")
	# 줍기 = 공 +1
	g = empty_game()
	g.pickups.append({"c": 3, "r": 5})
	g.launch_x = 3.5 * g.cell
	var nb := g.ball_count
	g.fire(90.0)
	run_turn(g)
	check("+공 줍기", g.ball_count == nb + 1)

func _foes() -> void:
	var g := empty_game()
	var r := g.add_brick("R", "foe", 3, 1, 9)
	check("적 룩 = 최대 4칸 아래로", BrickReact.plan(g, r) == Vector2i(3, 5))
	BrickReact.advance(g)
	check("판 끝에 미리 본 칸으로 감", r.r == 5)
	g = empty_game()
	var r2 := g.add_brick("R", "foe", 3, 1, 9)
	var prey := g.add_brick("N", "me", 3, 3, 9)
	check("가는 길의 내 기물을 잡아먹음", BrickReact.plan(g, r2) == Vector2i(3, 3))
	BrickReact.advance(g)
	check("잡아먹힌 내 기물 = 사라짐 · 돈 없음", not g.bricks.has(prey) and r2.r == 3 and g.bank == 0)
	g = empty_game()
	var n := g.add_brick("N", "foe", 3, 1, 9)
	var to := BrickReact.plan(g, n)
	check("적 나이트 = L 자로 두 줄 아래", to.y == 3 and absi(to.x - 3) == 1, str(to))
	g = empty_game()
	var bq := g.add_brick("B", "foe", 0, 1, 9)
	check("적 비숍 = 대각선 아래 (최대 4칸)", BrickReact.plan(g, bq) == Vector2i(4, 5))
	g = empty_game()
	var p := g.add_brick("P", "foe", 3, 2, 9)
	g.add_brick("P", "foe", 3, 3, 9)
	var me := g.add_brick("P", "me", 4, 3, 9)
	check("적 폰 = 막히면 대각선으로 잡기", BrickReact.plan(g, p) == Vector2i(4, 3))
	g = empty_game()
	var stuck := g.add_brick("R", "foe", 3, 1, 9)
	g.add_brick("P", "foe", 3, 2, 9)
	check("적끼리 막히면 그대로", BrickReact.plan(g, stuck) == BrickReact.NONE)
	g = empty_game()
	g.add_brick("Q", "foe", 3, 6, 9)
	BrickReact.advance(g)
	check("적이 바닥에 닿으면 게임오버", g.state == "over" and g.why == "bottom")

func _money() -> void:
	var g := empty_game()
	var r := g.add_brick("R", "me", 3, 5, 1)
	BrickReact.damage(g, r, 1, Vector2.ZERO)
	check("내 룩 = 5원", g.bank == 5, str(g.bank))
	g = empty_game()
	var f := g.add_brick("Q", "foe", 3, 5, 1)
	BrickReact.damage(g, f, 1, Vector2.ZERO)
	check("적 퀸도 부수면 9원", g.bank == 9, str(g.bank))
	g = empty_game()
	var r2 := g.add_brick("R", "me", 3, 5, 1)
	var p1 := g.add_brick("P", "me", 0, 5, 3)
	var p2 := g.add_brick("P", "me", 3, 2, 3)
	var far := g.add_brick("P", "me", 0, 2, 3)
	BrickReact.damage(g, r2, 1, Vector2.ZERO)
	check("룩 연쇄 · 콤보 배수", not g.bricks.has(p1) and not g.bricks.has(p2) and g.bricks.has(far) and g.bank == 5 + 2 + 2, str(g.bank))
	# 상납: every 판마다, 모자라면 끝
	g = empty_game()
	g.add_brick("P", "me", 0, 2, 999)
	g.level = int(g.num("tribute", "every", 5))
	g.bank = g.tribute + 7
	var t0 := g.tribute
	g.fire(80.0)
	run_turn(g)
	check("상납 판: 모은 돈에서 냄 · 다음 상납금 커짐", g.bank == 7 and g.tribute > t0 and g.state == "aim", "%d" % g.bank)
	g = empty_game()
	g.add_brick("P", "me", 0, 2, 999)
	g.level = int(g.num("tribute", "every", 5))
	g.bank = 3
	g.fire(80.0)
	run_turn(g)
	check("상납금 모자라면 끝", g.state == "over" and g.why == "tribute")

func _spread() -> void:
	var g := empty_game()
	g.add_brick("P", "me", 0, 3, 999)
	g.fire(90.0)
	var xs := {}
	for i in 200:
		g.step()
	for b in g.balls:
		xs[snappedf(rad_to_deg(atan2(-b.vel.y, b.vel.x)), 0.1)] = true
	check("탄 퍼짐: 같은 조준에도 흩어짐", xs.size() > 3, str(xs.size()))

func _late() -> void:
	var g := BrickGame.new(1, true, true)
	check("최종장 설정 = [late] 가 덮어씀 (30판 · 공 70)", g.level == int(g.cfg.get_value("late", "start_level", 30)) and g.ball_count == 70 and g.spread < 2.0)
	check("최종장 첫 상납은 시작부터 5판 뒤", g.tribute_in() == int(g.num("tribute", "every", 5)) - 1, str(g.tribute_in()))

func _big() -> void:
	var g := empty_game()
	var big := g.add_brick("R", "foe", 3, 1, 9, 2)
	check("2×2 = 네 칸을 다 차지", g.brick_at(3, 1) == big and g.brick_at(4, 2) == big and g.brick_at(5, 1).is_empty())
	var a := g.add_brick("P", "me", 3, 3, 9)
	var b := g.add_brick("N", "me", 4, 3, 9)
	check("적 2×2 = 한 칸씩 아래로", BrickReact.plan(g, big) == Vector2i(3, 2))
	BrickReact.advance(g)
	check("적 2×2 = 밑의 내 기물 두 칸을 한꺼번에 잡아먹음", not g.bricks.has(a) and not g.bricks.has(b) and big.r == 2 and g.bank == 0)
	g = empty_game()
	var wall := g.add_brick("P", "foe", 4, 3, 9)
	var big2 := g.add_brick("Q", "foe", 3, 1, 9, 2)
	check("적 2×2 = 밑에 적이 있으면 그대로", BrickReact.plan(g, big2) == BrickReact.NONE and wall.r == 3)
	g = empty_game()
	var mb := g.add_brick("B", "me", 2, 2, 9, 2)
	BrickReact.advance(g)
	check("내 2×2 = 한 칸 내려옴", mb.r == 3)
	g = empty_game()
	g.add_brick("R", "foe", 3, g.rows - 3, 9, 2)
	BrickReact.advance(g)
	check("2×2 가 맨 아래 줄에 닿으면 게임오버", g.state == "over" and g.why == "bottom")
	g = empty_game()
	var gr := g.add_brick("R", "me", 3, 5, 1, 2)
	BrickReact.damage(g, gr, 1, Vector2.ZERO)
	check("2×2 룩 = 값 × 4 (20원)", g.bank == 5 * int(g.num("big", "value_mult", 4)), str(g.bank))
	# 공이 2×2 에 맞음
	g = empty_game()
	var tgt := g.add_brick("R", "me", 2, 3, 999, 2)
	g.launch_x = 3.0 * g.cell
	g.fire(90.0)
	run_turn(g)
	check("공이 2×2 에 맞음", tgt.hp < 999, str(tgt.hp))

func _fairy() -> void:
	var g := empty_game()
	var z := g.add_brick("Z", "foe", 3, 1, 9)
	check("적 아마존 (퀸+나이트) = 4칸 아래", BrickReact.plan(g, z) == Vector2i(3, 5))
	g = empty_game()
	var ar := g.add_brick("A", "foe", 3, 1, 9)
	check("적 아치비숍 (비숍+나이트) = 대각선 4칸까지", BrickReact.plan(g, ar).y == 4, str(BrickReact.plan(g, ar)))
	g = empty_game()
	var c := g.add_brick("C", "foe", 3, 1, 9)
	g.add_brick("P", "foe", 3, 2, 9)
	check("적 챈슬러 (룩+나이트) = 막히면 나이트로 뛰어넘음", BrickReact.plan(g, c).y == 3, str(BrickReact.plan(g, c)))
	g = empty_game()
	var mc := g.add_brick("C", "me", 3, 5, 1)
	var hit1 := g.add_brick("P", "me", 0, 5, 9)
	var hit2 := g.add_brick("P", "me", 4, 7, 9)
	BrickReact.damage(g, mc, 1, Vector2.ZERO)
	check("내 챈슬러가 깨지면 가로세로 + L 칸에 피해", hit1.hp < 9 and hit2.hp < 9)
	# 최종장에서 거대 · 변형 기물이 실제로 나옴
	var bigs := 0
	var fairies := 0
	for s in range(1, 21):
		var lg := BrickGame.new(s, true, true)
		for i in 6:
			BrickReact.advance(lg)
		for b in lg.bricks:
			bigs += 1 if b.w > 1 else 0
			fairies += 1 if b.kind in ["A", "C", "Z"] else 0
	print("  최종장 20번 × 6줄: 거대 %d · 변형 %d" % [bigs, fairies])
	check("최종장에 거대 · 변형 기물이 가끔 나옴", bigs > 0 and fairies > 0)
