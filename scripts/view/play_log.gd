class_name PlayLog
extends RefCounted
## 플레이 기록 (12-01 사용자 "내가 플레이 한 기록같은거 너가 볼 수 있게 해봐. 밸런스 조절에 사용하게").
## 한 줄 = 한 사건 (JSON). 고도 편집기에서 돌리면 프로젝트 폴더 logs/ 에 → git 으로 Claude 가 읽음.
## 내보낸 게임 (exe) 이면 user:// (윈도우 = %APPDATA%\Godot\app_userdata\Static King\logs).
## 시험 · 화면 찍기 (menu.autosave = false · -s 스크립트) 는 남기지 않음.

static func path() -> String:
	var dir := "res://logs" if OS.has_feature("editor") else "user://logs"
	return "%s/play_%s.jsonl" % [dir, Time.get_date_string_from_system()]

static func add(g: Game, kind: String, d: Dictionary = {}) -> void:
	if g == null or g.menu == null or not g.menu.autosave or _scripted():
		return
	var rs := g.run
	var row := {"t": Time.get_time_string_from_system(), "ev": kind, "day": rs.games, "coins": rs.coins, "hard": rs.hard}
	row.merge(d)
	var p := path()
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.READ_WRITE if FileAccess.file_exists(p) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(JSON.stringify(row))
	f.close()

## 시험 (고도 -s 스크립트) 으로 돌 때는 남기지 않음
static func _scripted() -> bool:
	var a := OS.get_cmdline_args()
	return "-s" in a or "--script" in a

## 군대 한 줄 요약 (칸 이름: 기물)
static func army(rs: RunState) -> Dictionary:
	return army_of(rs.army)

## 판 끝: 결과 · 버틴 수 · 번 돈 · 평가 흐름 (가장 좋았던 때 = 얼마나 가까웠나)
static func game_end(g: Game, win: bool, reason: String) -> void:
	var best := -99999.0
	var worst := 99999.0
	for e in g.eval_hist:
		best = maxf(best, float(e))
		worst = minf(worst, float(e))
	add(g, "game_end", {
		"win": win, "reason": reason, "moves": g.moves_used, "earned": g.earned,
		"cheat_spent": g.money.spent, "lost": g.lost_codes.duplicate(),
		"eval_best": best if not g.eval_hist.is_empty() else null,
		"eval_worst": worst if not g.eval_hist.is_empty() else null,
		"tonight": g.run.tonight_now.duplicate(), "line": " ".join(g.line), "evals": g.eval_hist.map(func(x: Variant) -> int: return int(x)),
		"army": army(g.run), "enemy": army_of(g.run.enemy), "charms": g.run.charms.duplicate(),
	})

static func army_of(d: Dictionary) -> Dictionary:
	var out := {}
	for i in d:
		out[Board.sq_name(int(i))] = d[i]
	return out
