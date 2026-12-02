extends SceneTree
## 벽돌깨기 속도 재기: godot --headless --path . -s res://tests/brick_bench.gd
## 최종장 설정으로 봇이 10판씩 둠 → 공이 날아다니는 한 걸음 (1/120초) 에 드는 평균 시간.
## 화면은 1초에 120걸음 (빨리 = 360걸음) 을 돌려야 하므로, 걸음당 0.05ms 면 빨리 모드에서 한 화면에 약 0.3ms.
func _init() -> void:
	var steps := 0
	var us := 0
	var worst := 0
	for s in range(1, 6):
		var g := BrickGame.new(s, true, true)
		var stop := g.level + 10
		for i in 3000000:
			g.auto()
			g.events.clear()
			var t0 := Time.get_ticks_usec()
			g.step()
			var d := Time.get_ticks_usec() - t0
			if g.state == "fire":
				steps += 1
				us += d
				worst = maxi(worst, d)
			if g.state == "over" or g.level >= stop:
				break
	print("BENCH 걸음 %d · 평균 %.3fms · 가장 느린 걸음 %.2fms" % [steps, us / 1000.0 / maxi(1, steps), worst / 1000.0])
	quit()
