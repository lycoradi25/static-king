extends SceneTree
## 돈 재기: 백 = 짧게 생각하는 엔진 (사람 대신) 또는 욕심쟁이 봇, 흑 = 엔진. 돈이 어디서 나오는지 종류별로 셈.
## 사용: godot --headless --path . -s res://tests/econ.gd -- --white=greedy|fish --games=6 --army=...

func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var g := Game.new()
	root.add_child(g)
	g.logging = true
	var w := FishEngine.new()
	root.add_child(w)
	w.start()
	for i in 200:
		await create_timer(0.05).timeout
		if g.engine.available() and w.available():
			break
	g.tut.step = ""
	g.menu.autosave = false
	g.engine.think_ms = int(args.get("black_ms", 200))
	w.think_ms = int(args.get("white_ms", 20))
	var mode: String = args.get("white", "fish")
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var by := {}
	var tot := {"games": 0, "plies": 0, "coins": 0}
	var lens: Array = []
	g.fx.connect(func(k: String, d: Dictionary) -> void:
		if k == "pop":
			var t := str(d.get("text", ""))
			var bits := t.rsplit("+", true, 1)
			if bits.size() == 2 and bits[1].is_valid_int():
				var lab := bits[0].strip_edges()
				if lab == "":
					lab = "capture"
				by[lab] = int(by.get(lab, 0)) + int(bits[1]))
	for gi in int(args.get("games", 6)):
		g.run = RunState.new(r.randi())
		if args.has("army"):
			for pair in str(args["army"]).split(","):
				var b2 := pair.split(":")
				g.run.army[Board.name_to_sq(b2[0])] = b2[1]
		g.ev_log.append({"k": "start", "army": str(args.get("army", "")), "white": mode})
		g.start_stage()
		var v := Pieces.build_engine(g.run.engine_codes())
		w.set_variant(v[0], v[1])
		g.go_state(Game.St.PLAY)
		g.powers.show(Monsters.on_start(g.board))
		var c0 := g.run.coins
		var plies := 0
		for step in 2000:
			if g.state == Game.St.RESULT:
				break
			if g.state == Game.St.THINK:
				await create_timer(0.02).timeout
				continue
			if g.state != Game.St.PLAY:
				await create_timer(0.02).timeout
				continue
			var m := ""
			var legal: Array[String] = []
			for i in 64:
				if g.board.sq[i] != "" and Board.is_white(g.board.sq[i]):
					legal.append_array(g.powers.my_moves(i))
			if legal.is_empty():
				if not g.bonus.is_empty():
					g.press("skip")
					continue
				break
			if mode == "greedy":
				m = _greedy(g.board, legal, r)
			else:
				var got: Array = []
				var cb := func(u: String, _c: int, _mt: int) -> void: got.append(u)
				w.best_move.connect(cb)
				w.think(g.board.to_engine_fen())
				for t in 400:
					await create_timer(0.01).timeout
					if not got.is_empty():
						break
				w.best_move.disconnect(cb)
				m = got[0] if not got.is_empty() and got[0] in legal else legal[r.randi_range(0, legal.size() - 1)]
			plies += 1
			g.click_square(Board.name_to_sq(m.substr(0, 2)))
			g.click_square(Board.name_to_sq(m.substr(2, 2)))
		tot["games"] += 1
		tot["plies"] += plies
		tot["coins"] += g.run.coins - c0
		lens.append("%d%s" % [plies, "W" if g.result_win else ""])
		print("GAME %d moves=%d earned=%d %s" % [gi, plies, g.run.coins - c0, g.result_reason])
	print("ECON ", tot, " by=", by, " lens=", lens)
	if args.has("log"):
		var f := FileAccess.open(str(args["log"]), FileAccess.WRITE)
		f.store_string(JSON.stringify(g.ev_log))
		f.close()
	quit(0)

## 사람 비슷한 욕심쟁이: 잡을 수 있으면 비싼 것, 아니면 체크 30%, 아니면 아무 수
static func _greedy(b: Board, legal: Array[String], r: RandomNumberGenerator) -> String:
	var best := ""
	var bv := 0
	for m in legal:
		var c := b.captured_by(m)
		if c != "" and Pieces.value(c) > bv:
			bv = Pieces.value(c)
			best = m
	if best != "":
		return best
	if r.randf() < 0.3:
		for m in legal:
			var t := b.copy()
			t._apply(m)
			if t.in_check():
				return m
	return legal[r.randi_range(0, legal.size() - 1)]
