class_name Tactics
extends RefCounted
## 내 (백) 수 하나가 만든 전술을 찾아 돈으로 바꿈 (11-29 사용자 "상대 기물 잡거나 포크라던가 디스커버드 어택 등 전술을 사용하면 돈이 생기고").
## - 체크: 상대 킹을 노림
## - 포크: 움직인 기물 하나가 킹이나 3점 이상 기물 둘 이상을 같이 노림
## - 디스커버드: 내 수로 길이 열려 다른 내 기물이 새로 노림 (킹이면 디스커버드 체크)
## seen = 이번 판에 이미 준 전술 (같은 대상으로 되풀이해서 벌지 못하게)

## 돈 주는 값은 run_state 의 cfg 로 받음: {"check": 1, "fork": 3, "discover": 3, "discover_check": 5}
## 돌려주는 것: [[종류, 돈, 칸], ...]
static func after_move(before: Board, after: Board, m: String, pay: Dictionary, seen: Dictionary) -> Array:
	var out: Array = []
	var to := Board.name_to_sq(m.substr(2, 2))
	var from := Board.name_to_sq(m.substr(0, 2))
	var bk := after.king_sq(false)
	var disc_check := false
	var disc_new: Array[int] = []
	# 디스커버드: 움직이지 않은 내 기물이 새로 노리는 것
	for j in 64:
		var p := after.sq[j]
		if j == to or p == "" or not Board.is_white(p) or p == "K":
			continue
		if before.sq[j] != p:
			continue
		var old := targets(before, j)
		for t in targets(after, j):
			if not t in old:
				if t == bk:
					disc_check = true
				elif not t in disc_new:
					disc_new.append(t)
	if disc_check:
		out.append(["disc_check", int(pay.get("discover_check", 5)), bk])
	elif after.in_check():
		out.append(["check", int(pay.get("check", 1)), bk])
	if not disc_new.is_empty():
		disc_new.sort()
		var key := "d:%d:%s" % [from, str(disc_new)]
		if not seen.has(key):
			seen[key] = true
			out.append(["discover", int(pay.get("discover", 3)), disc_new[0]])
	# 포크
	var ft := targets(after, to)
	if ft.size() >= 2:
		ft.sort()
		var fkey := "f:%s" % str(ft)
		if not seen.has(fkey):
			seen[fkey] = true
			out.append(["fork", int(pay.get("fork", 3)), to])
	return out

## j 칸 백 기물이 노리는 흑 기물 칸 (킹 또는 3점 이상)
static func targets(b: Board, j: int) -> Array[int]:
	var out: Array[int] = []
	var p := b.sq[j]
	var squares: Array[int] = []
	if p == "P":
		var f := j % 8
		var r := j / 8
		if r < 7:
			for df in [-1, 1]:
				var nf: int = f + df
				if nf >= 0 and nf < 8:
					squares.append(nf + (r + 1) * 8)
	else:
		squares = b._reach(j, p)
	for t in squares:
		var q := b.sq[t]
		if q != "" and not Board.is_white(q) and (q == "k" or Pieces.value(q) >= 3):
			out.append(t)
	return out
