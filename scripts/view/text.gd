class_name T
extends RefCounted
## 화면 글 (0 = 한국어, 1 = 영어). 기계 대사 = 가벼운 이야기 (2026-11-29 사용자 "가벼운 이야기").

static var lang := 0

const S := {
	"title": ["STATIC KING", "STATIC KING"],
	"press": ["화면을 눌러 켜기", "Click to turn on"],
	"warming": ["기계 예열 중...", "Warming up the machine..."],
	"no_engine": ["엔진 없음 (시험 모드: 아무 수나 둠)", "No engine (test mode: random moves)"],
	"no_sab": ["이 브라우저는 엔진을 못 돌려요 (SharedArrayBuffer)", "This browser can't run the engine (SharedArrayBuffer)"],
	"stage": ["단계", "STAGE"],
	"coins": ["돈", "COINS"],
	"moves_left": ["둔 수", "MOVES"],
	"thinking": ["계산 중", "THINKING"],
	"your_move": ["네 차례", "YOUR MOVE"],
	"win": ["이겼다", "YOU WIN"],
	"lose": ["졌다", "YOU LOSE"],
	"mated": ["체크메이트 당함", "Checkmated"],
	"stalemate": ["스테일메이트 = 무승부 = 짐", "Stalemate = draw = loss"],
	"dead_draw": ["메이트할 기물 없음 = 무승부 = 짐", "No mating material = draw = loss"],
	"no_army": ["킹만 남음 = 이길 수 없음", "Only your king left = can't win"],
	"repetition": ["같은 판 3번 = 무승부 = 짐", "Same position 3 times = draw = loss"],
	"out_of_moves": ["수를 다 씀", "Out of moves"],
	"shop": ["상점", "SHOP"],
	"reroll": ["다시 뽑기", "Reroll"],
	"continue": ["계속", "Continue"],
	"buy": ["사기", "Buy"],
	"sold": ["산 것", "Owned"],
	"too_poor": ["돈 모자람", "Not enough"],
	"keep_title": ["무엇을 남길까", "What do you keep?"],
	"keep_hint": ["고른 것만 다음 도전에 남아요", "Only what you pick carries over"],
	"keep_n": ["남길 칸", "Slots"],
	"confirm": ["확정", "Confirm"],
	"nothing": ["남길 것 없음", "Nothing to keep"],
	"pick_title": ["기물 하나 고르기", "Pick a piece"],
	"pick_first": ["킹 혼자다. 첫 기물을 골라라", "Just a king. Pick your first piece"],
	"pick_hint": ["공짜. 내 군대에 더해짐", "Free. Joins your army"],
	"take": ["고르기", "Take"],
	"new_piece": ["+ 기물", "+ Piece"],
	"upgrade": ["업그레이드", "Upgrade"],
	"only_king": ["킹 하나뿐", "Just the king"],
	"army": ["내 군대", "My army"],
	"end_title": ["기계가 꺼졌다", "THE MACHINE IS OFF"],
	"end_hint": ["눌러서 처음부터", "Click to start over"],
	"restart": ["처음부터", "Restart"],
	"lang": ["EN", "한"],
	"plus_capture": ["잡음", "capture"],
	"fork": ["포크!", "FORK!"],
	"check": ["체크", "CHECK"],
	"discover": ["디스커버드!", "DISCOVERED!"],
	"disc_check": ["디스커버드 체크!", "DISC. CHECK!"],
	"survive": ["버팀", "HOLD"],
	"resign": ["기권", "Resign"],
	"resigned": ["기권했다", "You resigned"],
	"game_n": ["도전", "TRY"],
	"start_pos": ["처음 배치 · 16 대 16", "Starting position · 16 vs 16"],
	"upgrades_n": ["업그레이드", "Upgrades"],
	"earned": ["이번 판", "This game"],
	"shop_hint": ["내 기물을 눌러\n키워라", "Click your piece\nto upgrade it"],
	"no_up": ["더 키울 수 없음", "No upgrades"],
	"try_again": ["다시 도전", "Try again"],
	"pays": ["잡기 = 기물 값\n체크 +1 · 포크 +3\n디스커버드 +3\n10수 버팀 +2", "Capture = piece value\nCheck +1 · Fork +3\nDiscovered +3\n10 moves held +2"],
	"pierce": ["관통!", "PIERCE!"],
	"again": ["한 번 더!", "AGAIN!"],
}

const MACHINE := {
	"boot": [["...또 왔구나.", "...You came back."], ["채널을 돌려도 소용없다.", "Changing the channel won't help."]],
	"start": [["계산은 끝났다. 둬 봐라.", "I've done the math. Go on."], ["네 수는 다 보인다.", "I can see every move you have."], ["이번에도 같을 거다.", "It'll end the same way."]],
	"capture": [["...흥미롭군.", "...Interesting."], ["그 정도는 내줄 수 있다.", "I can spare that."], ["잡음 섞인 수로군.", "A noisy move."]],
	"winning": [["예상대로.", "As expected."], ["평가값이 말해 준다.", "The numbers say it all."]],
	"losing": [["...오류. 다시 계산한다.", "...Error. Recalculating."], ["그 기물은 규칙에 없었다.", "That piece wasn't in my rules."]],
	"lose": [["기억해 둬라. 나는 잊지 않는다.", "Remember this. I never forget."], ["다시 처음부터다.", "Back to the start."]],
	"win": [["...불가능한 수다.", "...An impossible move."], ["화면이... 흔들린다.", "The screen... is shaking."]],
	"end": [["신호가... 끊긴...다...", "Signal... lost..."]],
}

const DESC := {
	"a": ["퀸 + 나이트", "Queen + Knight"],
	"h": ["비숍 + 나이트", "Bishop + Knight"],
	"c": ["룩 + 나이트", "Rook + Knight"],
	"i": ["나이트 걸음을 한 줄로", "Knight leaps in a line"],
	"m": ["비숍 + 옆 한 칸", "Bishop + 1 step"],
	"f": ["포크면 하나 잡음", "Fork: snap one"],
	"g": ["뒤 칸도 잡음", "Pierces behind"],
	"w": ["판마다 두 번 1회", "Double move x1"],
	"n": ["L자로 뜀", "Jumps in an L"], "b": ["대각선", "Diagonals"], "r": ["가로 · 세로", "Straight lines"], "q": ["모든 방향", "Any direction"], "p": ["앞으로 한 칸", "One step forward"],
}

static func s(key: String) -> String:
	return S.get(key, [key, key])[lang]

static func desc(letter: String) -> String:
	return DESC.get(letter.to_lower(), ["", ""])[lang]

static func machine(kind: String, rng: RandomNumberGenerator) -> String:
	var lines: Array = MACHINE.get(kind, [["...", "..."]])
	return lines[rng.randi_range(0, lines.size() - 1)][lang]
