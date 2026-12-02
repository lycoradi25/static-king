extends SceneTree
## 체스 벽돌깨기 시범판 규칙 시험 (tools/test.sh 가 돌림).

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
	_balls()
	_bricks()
	print("RESULT ", "OK" if fails == 0 else "%d FAIL" % fails)
	quit(1 if fails > 0 else 0)

func run_auto(seed_v: int, secs: float) -> BrickGame:
	var g := BrickGame.new(seed_v)
	var n := int(secs / BrickGame.STEP)
	for i in n:
		g.step()
		g.auto()
		g.events.clear()
		if g.state == "win" or g.state == "mate":
			break
	return g

func has_event(g: BrickGame, t: String) -> bool:
	for e in g.events:
		if e.t == t:
			return true
	return false

func run_until(g: BrickGame, t: String, secs: float = 4.0) -> bool:
	for i in int(secs / BrickGame.STEP):
		g.step()
		if has_event(g, t):
			return true
	return false

func empty_game(kind: String) -> BrickGame:
	var g := BrickGame.new(1, [kind])
	g.bricks.clear()
	return g

func _determinism() -> void:
	var a := run_auto(5, 40.0)
	var b := run_auto(5, 40.0)
	check("같은 시드 = 같은 결과", a.broken == b.broken and a.checks == b.checks and a.time == b.time and a.state == b.state,
		"%d/%d %d/%d" % [a.broken, b.broken, a.checks, b.checks])

func _autoplay() -> void:
	var wins := 0
	var total := 0
	var line := ""
	for s in range(1, 11):
		var g := run_auto(s, 300.0)
		total += g.broken
		if g.state == "win":
			wins += 1
		line += "%s(%d·%.0fs) " % [g.state, g.broken, g.time]
	print("  자동 10판: ", line)
	check("자동 조종으로 벽돌이 깨짐", total > 50, str(total))
	check("자동 조종으로 킹을 잡는 판이 있음 (깰 길 확인)", wins > 0, str(wins))

func _balls() -> void:
	# 폰 공: 맨 위에 닿으면 퀸으로 승급
	var g := empty_game("P")
	g.launch(0.0)
	check("폰 공 승급", run_until(g, "promote") and g.ball.kind == "Q")
	# 룩 공: 똑바로 위로 → 폰 3개를 뚫고 계속 위로
	g = empty_game("R")
	for r in [6, 8, 10]:
		g.add_brick("P", 3, r, 1, 1, 1)
	g.target_x = 3.5 * g.cw
	g.step()
	g.launch(0.0)
	for i in 400:
		g.step()
		if g.ball.pos.y < g.top + 6 * g.ch - 10.0:
			break
	check("룩 공 관통 (세로)", g.broken == 3 and g.ball.vel.y < 0.0, "%d %s" % [g.broken, g.ball.vel])
	# 룩 공 비스듬히 → 튕김
	g = empty_game("R")
	g.add_brick("R", 3, 10, 1, 1, 3)
	g.target_x = 52.0
	g.step()
	g.launch(30.0)
	check("룩 공 비스듬히는 튕김", run_until(g, "hit") and g.ball.vel.y > 0.0)
	# 비숍 공: 늘 45도
	g = empty_game("B")
	g.launch(-10.0)
	g.step()
	check("비숍 공 45도", is_equal_approx(absf(g.ball.vel.x), absf(g.ball.vel.y)), str(g.ball.vel))
	# 나이트 공: 벽돌을 맞히면 L 자로 건너뜀
	g = empty_game("N")
	g.add_brick("R", 3, 12, 1, 1, 3)
	g.target_x = 3.5 * g.cw
	g.step()
	g.launch(0.0)
	var jumped := run_until(g, "jump")
	check("나이트 공 L 점프", jumped and g.ball.vel.y < 0.0 and g.ball.pos.y < g.top + 12 * g.ch)

func _bricks() -> void:
	# 나이트 벽돌: 맞고 살아남으면 L 자 칸으로 도망
	var g := empty_game("P")
	var n := g.add_brick("N", 3, 6, 1, 1, 2)
	g.target_x = 3.5 * g.cw
	g.step()
	g.launch(0.0)
	check("나이트 벽돌 도망", run_until(g, "dodge") and not (n.c == 3 and n.r == 6), "%d,%d" % [n.c, n.r])
	# 킹: 맞으면 옆으로
	g = empty_game("P")
	var k := g.add_brick("K", 3, 6, 2, 2, 6)
	g.target_x = 3.8 * g.cw
	g.step()
	g.launch(0.0)
	check("킹 옆으로 피함", run_until(g, "dodge") and k.c != 3, str(k.c))
	# 룩 벽돌: 깨지면 가로 · 세로 금
	g = empty_game("P")
	var rook := g.add_brick("R", 3, 6, 1, 1, 1)
	var same_row := g.add_brick("P", 0, 6, 1, 1, 2)
	var same_col := g.add_brick("P", 3, 2, 1, 1, 2)
	var other := g.add_brick("P", 0, 2, 1, 1, 2)
	BrickReact.damage(g, rook, 1, Vector2.ZERO)
	check("룩 금 (가로 · 세로만)", same_row.hp == 1 and same_col.hp == 1 and other.hp == 2)
	# 비숍 벽돌: 깨지면 대각선 연쇄
	g = empty_game("P")
	var bish := g.add_brick("B", 3, 6, 1, 1, 1)
	var d1 := g.add_brick("P", 5, 4, 1, 1, 1)
	var nd := g.add_brick("P", 4, 6, 1, 1, 1)
	BrickReact.damage(g, bish, 1, Vector2.ZERO)
	check("비숍 대각선 연쇄", not g.bricks.has(d1) and g.bricks.has(nd))
	# 폰 벽돌: 깨지면 대각선 아래 파편 2개
	g = empty_game("P")
	var pawn := g.add_brick("P", 3, 6, 1, 1, 1)
	BrickReact.damage(g, pawn, 1, Vector2.ZERO)
	check("폰 파편 2개 (아래로)", g.shards.size() == 2 and g.shards[0].vel.y > 0.0 and not g.shards[0].hostile)
	# 퀸 벽돌: 맞을 때마다 8방향 · 패들에 맞으면 작아짐
	g = empty_game("P")
	var q := g.add_brick("Q", 3, 17, 1, 1, 3)
	g.target_x = 3.5 * g.cw
	g.step()
	BrickReact.damage(g, q, 1, Vector2.ZERO)
	check("퀸 8방향 파편", g.shards.size() == 8 and g.shards[0].hostile)
	check("퀸 파편에 패들이 작아짐", run_until(g, "stung", 2.0) and g.paddle_w() < g.paddle_w0)
	# 킹을 깨면 이김
	g = empty_game("P")
	var kk := g.add_brick("K", 3, 2, 2, 2, 1)
	BrickReact.damage(g, kk, 1, Vector2.ZERO)
	check("킹 잡으면 이김", g.state == "win")
	# 공을 다 잃으면 메이트
	g = BrickGame.new(1, ["P"])
	g.launch(0.0)
	g.ball.pos = Vector2(20.0, 500.0)
	g.ball.vel = Vector2(0.0, 500.0)
	run_until(g, "mate", 5.0)
	check("공을 다 잃으면 메이트", g.state == "mate" and g.checks == 1)
