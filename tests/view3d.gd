extends SceneTree
## 3D 방 마우스 시험 (엔진 없이, 화면 필요 → xvfb): 레버 누르기 · 손 기물 끌어 놓기 · 두 번 누르기 · 발사 줄 · TV 시선 좌표 · WASD
## 사용: xvfb-run -a godot --path . -s res://tests/view3d.gd

var fails := 0
var vp: Viewport

func check(n: String, ok: bool, d: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("" if ok else "  " + d))
	if not ok:
		fails += 1

func _mouse(p: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = p
	e.global_position = p
	vp.push_input(e)

func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	vp.push_input(e)

func _key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	vp.push_input(e)

func _init() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	vp = root
	for i in 5:
		await process_frame
	var g: Game = main.game
	var room: Room3D = main.room
	g.gamble.begin()
	room.view = "machine"
	room._blend = 1.0
	await process_frame
	await process_frame
	var cam := room.cam
	var m := room.machine
	check("아침 = 기계 시선", room.view == "machine")
	# 레버 (처음 = 릴 가까이)
	await process_frame
	room._blend = 1.0
	await process_frame
	check("받은 것 넣기 전 = 받이 · 티켓 구멍이 보이는 시선", m.focus == "load", m.focus)
	var knob := cam.unproject_position(m.to_global(Vector3(0.51, 0.96, 0.26)))
	# 받은 티켓 · 쇠공 넣기 (12-01 사용자 "티켓과 공을 받아서 그걸 넣어서 돌린단 느낌")
	check("아침 처음 = 티켓 · 쇠공을 아직 안 넣음", g.gamble.loading() and not g.gamble.can_pull())
	var slot := cam.unproject_position(m.to_global(Goods3D.SLOT))
	_mouse(slot, true)
	_mouse(slot, false)
	check("기계 누르기 = 티켓 하나 넣음", g.gamble.free_left == 1 and g.gamble.loading(), str(g.gamble.free_left))
	_mouse(knob, true)
	_mouse(knob, false)
	check("넣는 중 레버 = 다 넣음 (당기지는 않음)", not g.gamble.loading() and g.gamble.pulls == 0 and g.gamble.balls_left == 3)
	for k in 3:
		await process_frame
		room._blend = 1.0
	await process_frame
	check("다 넣으면 = 릴 가까이", m.focus == "reel", m.focus)
	knob = cam.unproject_position(m.to_global(Vector3(0.51, 0.96, 0.26)))
	_mouse(knob, true)
	_mouse(knob, false)
	check("레버 누르기 = 당김", g.gamble.pulls == 1, str(g.gamble.pulls))
	g.gamble.reel_t = 9.0
	g.gamble.free_left = 0
	g.gamble.tray.clear()
	g.gamble.tray.append({"code": "n", "gold": false})
	g.gamble.tray.append({"code": "b", "gold": true})
	await process_frame
	room._blend = 1.0
	await process_frame
	check("공짜 레버를 다 쓰면 = 핀볼 화면으로", m.focus == "board", m.focus)
	room._blend = 1.0
	await process_frame
	# 가장 왼쪽 기물이 들려 있음 → 원하는 칸 누르기 (12-01 사용자 "원하는 자리 클릭 만으로 배치")
	var d6 := Board.name_to_sq("d6")
	var e5 := Board.name_to_sq("b5")
	check("처음부터 왼쪽 기물이 들림", g.gamble.cur_tray() == 0)
	var zd := m.view_of_board(cam, Pinball.center(d6))
	_move(zd)
	_mouse(zd, true)
	_mouse(zd, false)
	check("d6 누르기 = 나이트가 d6 에", g.gamble.pb.pieces.has(d6) and g.gamble.pb.pieces[d6]["code"] == "n" and g.gamble.tray.size() == 1, str(g.gamble.pb.pieces.keys()))
	check("다음 왼쪽 기물이 저절로 들림", g.gamble.cur_tray() == 0)
	var ze := m.view_of_board(cam, Pinball.center(e5))
	_move(ze)
	_mouse(ze, true)
	_mouse(ze, false)
	check("b5 누르기 = 황금 비숍이 b5 에", g.gamble.pb.pieces.has(e5) and bool(g.gamble.pb.pieces[e5]["gold"]) and g.gamble.tray.is_empty())
	# 판 위 기물 끌어 옮기기: d6 → c4
	var c4 := Board.name_to_sq("c4")
	var z := m.view_of_board(cam, Pinball.center(d6))
	var z3 := m.view_of_board(cam, Pinball.center(c4))
	_move(z)
	_mouse(z, true)
	_move(z.lerp(z3, 0.5))
	_move(z3)
	_mouse(z3, false)
	check("판 위 기물 끌어 옮기기 d6 → c4", g.gamble.pb.pieces.has(c4) and not g.gamble.pb.pieces.has(d6))
	# 발사 줄
	var rail := m.view_of_board(cam, Vector2(2.5, -0.5))
	_move(rail)
	_mouse(rail, true)
	_mouse(rail, false)
	check("발사 줄 누르기 = 공", g.gamble.spinning() and absf(float(g.gamble.ball["x"]) - 2.5) < 0.3, str(g.gamble.ball.get("x", -1)))
	var nb0: int = g.gamble.balls.size()
	g.gamble.key_next()
	check("공이 떨어지는 중 스페이스 = 공 하나 더 (빨리감기 아님)", g.gamble.balls.size() == nb0 + 1, str(g.gamble.balls.size()))
	# TV 시선: 화면 가운데 = TV 속 (320, 240)
	room.view = "tv"
	room._blend = 1.0
	await process_frame
	await process_frame
	var mid := room.cam.unproject_position(Room3D.TV_POS)
	var c := room.screen_to_content(mid)
	check("TV 시선: 가운데 = 속 화면 가운데", c.distance_to(Vector2(320, 240)) < 4.0, str(c))
	_key(KEY_W)
	check("W = 시선 풀림 (앞)", room.view == "front")
	_key(KEY_A)
	check("A = 뒤 벽", room.view == "back")
	# 확률 단말기: 다가가서 + 누르기 = 무게 2 · 돈 3
	g.run.coins = 50
	room.view = "term"
	room._blend = 1.0
	await process_frame
	await process_frame
	room.back.term.queue_redraw()
	await process_frame
	var plus: Rect2 = Rect2()
	for b in room.back.term._buttons:
		if str(b[1]) == "odds:4:1":
			plus = b[0]
	var tg := room.back.term_glass
	var lp := Vector3((plus.get_center().x / TermScreen.W - 0.5) * BackWall3D.TERM_SIZE.x, (0.5 - plus.get_center().y / TermScreen.H) * BackWall3D.TERM_SIZE.y, 0)
	var sp := room.cam.unproject_position(tg.global_transform * lp)
	_mouse(sp, true)
	_mouse(sp, false)
	check("단말기: 킹 + 누르기 = 무게 2 · 돈 -3", Odds.weight(g.run, "4") == 2.0 and g.run.coins == 47, "%s %d" % [Odds.weight(g.run, "4"), g.run.coins])
	# 게시판 쪽지 누르기 = 바꾸기
	room.view = "board"
	room._blend = 1.0
	await process_frame
	await process_frame
	var before := str(g.mission.list()[2]["id"])
	var note: MeshInstance3D = room.back._notes[2][0]
	var np := room.cam.unproject_position(note.global_position)
	_mouse(np, true)
	_mouse(np, false)
	check("게시판: 쪽지 누르기 = 미션 바꾸기", str(g.mission.list()[2]["id"]) != before and g.run.coins == 44, "%s %d" % [g.mission.list()[2]["id"], g.run.coins])
	# 자판기: 캡슐 누르기 = 부적 사기
	g.run.coins = 100
	g.run.charms.clear()
	g.run.offers.assign(["tough", "piggy", "plug"])
	room.view = "vend"
	room._blend = 1.0
	await process_frame
	await process_frame
	var cap: MeshInstance3D = room.back._caps[1][0]
	var cp := room.cam.unproject_position(cap.global_position)
	_mouse(cp, true)
	_mouse(cp, false)
	check("자판기: 캡슐 누르기 = 돼지 저금통 삼", g.run.charms == ["piggy"], str(g.run.charms))
	print("RESULT " + ("OK" if fails == 0 else "FAIL %d" % fails))
	quit(1 if fails > 0 else 0)
