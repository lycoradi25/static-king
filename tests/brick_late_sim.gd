extends SceneTree
## 최종장 설정 재기 (봇): godot --headless --path . -s res://tests/brick_late_sim.gd
func _init() -> void:
	var line := ""
	for s in range(1, 9):
		var g := BrickGame.new(s, true, true)
		var t0 := Time.get_ticks_msec()
		var turns := 0
		var earn := 0
		for i in 3000000:
			var before := g.level
			g.auto()
			g.events.clear()
			g.step()
			if g.level > before:
				turns += 1
			if g.state == "over" or g.level > 60:
				for e in g.events:
					if e.t == "reach":
						line += "[" + str(e.side) + "]"
				break
		line += "%d판%s(돈%d·낸%d·콤보%d·%.1fs) " % [g.level, g.why, g.bank, g.paid, g.best_combo, (Time.get_ticks_msec() - t0) / 1000.0]
	print(line)
	quit()
