extends SceneTree
## 오래 두기 시험: 괴물 · 큰 괴물을 다 넣은 군대로 아무 수나 많이 둬서 스크립트 오류가 없는지 본다 (엔진 없이).
## 사용: godot --headless --path . -s res://tests/soak.gd

func _init() -> void:
	var g := Game.new()
	root.add_child(g)
	await process_frame
	g.menu.autosave = false
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var armies := [
		{"a2": "mortar", "b2": "shield", "c2": "splitter", "d2": "hero", "e2": "nuke", "b1": "thunder", "g1": "hound", "c1": "seer", "f1": "mimic", "a1": "keeper", "h1": "chain", "d1": "tsarina"},
		{"a2": "lance", "b2": "silver", "c2": "bero", "d2": "fers", "b1": "forkrider", "g1": "hydra", "c1": "weaver", "f1": "archangel", "a1": "siege", "h1": "flail", "d1": "blackq"},
		{"b1": "infk", "g1": "wildeb", "c1": "copyking", "f1": "hawk", "a1": "storm", "h1": "clock", "d1": "timeq", "e2": "nuke"},
		{"d1": "blackhole", "a1": "rampage", "h1": "polerook", "c1": "ebishop", "f1": "dhorse", "b1": "buffalo", "g1": "centaur"},
	]
	var games := 0
	var plies := 0
	var results := {}
	var pops := {}
	g.fx.connect(func(k: String, d: Dictionary) -> void:
		if k == "pop":
			var t := str(d.get("text", "")).split(" ")[0]
			pops[t] = int(pops.get(t, 0)) + 1)
	for a in armies:
		for rep in 8:
			g.run = RunState.new(r.randi())
			for k in a:
				g.run.army[Board.name_to_sq(k)] = a[k]
			# 부적도 아무거나 5개 (부적 코드가 판 중에 오류 없이 도는지)
			var pool := Array(Charms.all())
			g.run.slots = 5
			for c in 5:
				g.run.charms.append(pool.pop_at(r.randi_range(0, pool.size() - 1)))
			g.start_stage()
			g.go_state(Game.St.PLAY)
			g.powers.show(Monsters.on_start(g.board))
			for step in 300:
				if g.state == Game.St.RESULT:
					break
				if g.state == Game.St.THINK:
					g._random_move()
					plies += 1
					continue
				if g.state != Game.St.PLAY:
					break
				var mine: Array[int] = []
				for i in 64:
					if g.board.sq[i] != "" and Board.is_white(g.board.sq[i]):
						mine.append(i)
				var moved := false
				mine.shuffle()
				for i in mine:
					if Monsters.can_press(g.board, i) and g.bonus.is_empty() and r.randf() < 0.05:
						g.click_square(i)
						g.press("power")
						moved = true
						break
					g.click_square(i)
					if not g.targets.is_empty():
						var m: String = g.targets[r.randi_range(0, g.targets.size() - 1)]
						# 잡는 수를 더 자주
						for t in g.targets:
							if g.board.captured_by(t) != "" and r.randf() < 0.6:
								m = t
						g.click_square(Board.name_to_sq(m.substr(2, 2)))
						moved = true
						plies += 1
						break
				if not moved:
					if not g.bonus.is_empty():
						g.press("skip")
					else:
						break
			games += 1
			results[g.result_reason] = int(results.get(g.result_reason, 0)) + 1
	print("SOAK games=%d plies=%d coins=%d %s" % [games, plies, g.run.coins, str(results)])
	print("POPS ", pops)
	quit(0)
