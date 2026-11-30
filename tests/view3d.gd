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
	# 레버
	var knob := cam.unproject_position(m.to_global(Vector3(0.51, 0.96, 0.12)))
	_mouse(knob, true)
	_mouse(knob, false)
	check("레버 누르기 = 당김", g.gamble.pulls == 1, str(g.gamble.pulls))
	g.gamble.reel_t = 9.0
	g.gamble.tray.clear()
	g.gamble.tray.append({"code": "n", "gold": false})
	g.gamble.tray.append({"code": "b", "gold": true})
	await process_frame
	# 끌어 놓기: 손 0 → d5
	var d5 := Board.name_to_sq("d5")
	var a := cam.unproject_position(m.board_root.to_global(m._tray_pos(0) + Vector3(0, 0, 0.03)))
	var z := cam.unproject_position(m.board_root.to_global(Machine3D._to_local(Pinball.center(d5))))
	_move(a)
	_mouse(a, true)
	_move(a.lerp(z, 0.5))
	await process_frame
	_move(z)
	await process_frame
	_mouse(z, false)
	check("손 기물 끌어 놓기 → d5", g.gamble.pb.pieces.has(d5) and g.gamble.pb.pieces[d5]["code"] == "n" and g.gamble.tray.size() == 1, str(g.gamble.pb.pieces.keys()))
	# 두 번 누르기: 손 0 → f6
	var f6 := Board.name_to_sq("f6")
	await process_frame
	var a2 := cam.unproject_position(m.board_root.to_global(m._tray_pos(0) + Vector3(0, 0, 0.03)))
	_mouse(a2, true)
	_mouse(a2, false)
	check("손 기물 누르면 고름", g.gamble.sel_tray == 0, str(g.gamble.sel_tray))
	var z2 := cam.unproject_position(m.board_root.to_global(Machine3D._to_local(Pinball.center(f6))))
	_move(z2)
	_mouse(z2, true)
	_mouse(z2, false)
	check("칸 누르기 = 놓기 (황금 비숍 → f6)", g.gamble.pb.pieces.has(f6) and bool(g.gamble.pb.pieces[f6]["gold"]) and g.gamble.tray.is_empty())
	# 판 위 기물 끌어 옮기기: d5 → c4
	var c4 := Board.name_to_sq("c4")
	_move(z)
	_mouse(z, true)
	var z3 := cam.unproject_position(m.board_root.to_global(Machine3D._to_local(Pinball.center(c4))))
	_move(z.lerp(z3, 0.5))
	_move(z3)
	_mouse(z3, false)
	check("판 위 기물 끌어 옮기기 d5 → c4", g.gamble.pb.pieces.has(c4) and not g.gamble.pb.pieces.has(d5))
	# 발사 줄
	var rail := cam.unproject_position(m.board_root.to_global(Machine3D._to_local(Vector2(2.5, -0.5))))
	_move(rail)
	_mouse(rail, true)
	_mouse(rail, false)
	check("발사 줄 누르기 = 공", g.gamble.spinning() and absf(float(g.gamble.ball["x"]) - 2.5) < 0.3, str(g.gamble.ball.get("x", -1)))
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
