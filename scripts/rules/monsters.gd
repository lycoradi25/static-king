class_name Monsters
extends RefCounted
## 괴물 기물 능력 (엔진은 걸음만 알고 이 능력은 모름 → 수를 둔 뒤 우리가 판을 고침).
## 💡 Claude 안 (2026-11-29, docs/단계_테크트리.md 4장). 은호 님 "포크를 하면 상대기물에게 즉시 데미지" → 갈래 기수.
##   갈래 기수 (F): 둔 뒤 적 기물 2개 이상을 노리면 (킹 포함) 킹이 아닌 가장 비싼 하나를 바로 잡음
##   공성탑 (G): 잡을 때 같은 방향 바로 뒤 칸의 적 기물 (킹 빼고) 도 같이 잡음
##   검은 여왕 (W): 단계마다 한 번, 둔 뒤 한 번 더 둠 (상대가 체크가 아닐 때) — 흐름 (game.gd) 이 처리

## 수 m 을 둔 뒤 (board 는 이미 둔 판) 능력으로 더 잡은 것들: [[칸, 글자], ...]. 판에서 지움.
static func after_move(board: Board, m: String, was_capture: bool) -> Array:
	var out: Array = []
	var from := Board.name_to_sq(m.substr(0, 2))
	var to := Board.name_to_sq(m.substr(2, 2))
	var p := board.sq[to]
	if p == "":
		return out
	var white := Board.is_white(p)
	match p.to_lower():
		"f":
			var hit: Array[int] = []
			for t in board._reach(to, p):
				var q := board.sq[t]
				if q != "" and Board.is_white(q) != white:
					hit.append(t)
			if hit.size() >= 2:
				var best := -1
				for t in hit:
					if board.sq[t].to_lower() != "k" and (best < 0 or Pieces.value(board.sq[t]) > Pieces.value(board.sq[best])):
						best = t
				if best >= 0:
					out.append([best, board.sq[best]])
					board.sq[best] = ""
		"g":
			if was_capture:
				var df := to % 8 - from % 8
				var dr := to / 8 - from / 8
				# 곧은 줄 · 대각선 = 한 칸 더, 나이트 걸음 = 같은 걸음 한 번 더
				var step := Vector2i(df, dr)
				if df == 0 or dr == 0 or abs(df) == abs(dr):
					step = Vector2i(signi(df), signi(dr))
				var nf := to % 8 + step.x
				var nr := to / 8 + step.y
				if nf >= 0 and nf < 8 and nr >= 0 and nr < 8:
					var b := nf + nr * 8
					var q := board.sq[b]
					if q != "" and Board.is_white(q) != white and q.to_lower() != "k":
						out.append([b, q])
						board.sq[b] = ""
	board._fix_castle()
	return out
