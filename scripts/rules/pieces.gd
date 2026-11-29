class_name Pieces
extends RefCounted
## 기물 행마표. 글자 하나 = 기물 하나 (대문자 = 백 = 우리, 소문자 = 흑 = 기계).
## 걸음 = [dx, dy, 미끄러짐]. 미끄러짐 = 막힐 때까지 그 방향으로 계속 (룩 · 비숍 · 나이트라이더).
## 요정 기물 글자는 엔진 변형 설정 (variant_ini) 과 꼭 같아야 한다.

const ORTH: Array = [[1, 0], [-1, 0], [0, 1], [0, -1]]
const DIAG: Array = [[1, 1], [1, -1], [-1, 1], [-1, -1]]
const KNIGHT: Array = [[1, 2], [2, 1], [-1, 2], [-2, 1], [1, -2], [2, -1], [-1, -2], [-2, -1]]

## 글자 → 걸음 묶음 ([방향들, 미끄러짐])
static func parts(letter: String) -> Array:
	match letter.to_lower():
		"n": return [[KNIGHT, false]]
		"b": return [[DIAG, true]]
		"r": return [[ORTH, true]]
		"q": return [[ORTH, true], [DIAG, true]]
		"k": return [[ORTH, false], [DIAG, false]]
		"a": return [[ORTH, true], [DIAG, true], [KNIGHT, false]]   # 아마존 = 퀸 + 나이트
		"h": return [[DIAG, true], [KNIGHT, false]]                 # 아크비숍 = 비숍 + 나이트
		"c": return [[ORTH, true], [KNIGHT, false]]                 # 챈슬러 = 룩 + 나이트
		"i": return [[KNIGHT, true]]                                # 나이트라이더 = 나이트 걸음을 줄지어
		"m": return [[DIAG, true], [ORTH, false]]                   # 드래곤 비숍 = 비숍 + 앞뒤옆 한 칸
	return []

## 잡았을 때 받는 돈
static func value(letter: String) -> int:
	match letter.to_lower():
		"p": return 1
		"n", "b": return 3
		"r": return 5
		"q": return 9
		"i", "m": return 5
		"h": return 7
		"c": return 8
		"a": return 12
	return 0

## 화면 글자 (체스 기호) — 요정 기물은 바탕 기호 + 작은 표시
static func glyph(letter: String) -> String:
	match letter.to_lower():
		"k": return "♚"
		"q", "a": return "♛"
		"r", "c": return "♜"
		"b", "h", "m": return "♝"
		"n", "i": return "♞"
		"p": return "♟"
	return "?"

## 요정 기물에 붙는 작은 표시 기호 ("" = 없음)
static func badge(letter: String) -> String:
	match letter.to_lower():
		"a", "h", "c": return "♞"
		"i": return "∞"
		"m": return "✚"
	return ""

const NAMES := {
	"p": ["폰", "Pawn"], "n": ["나이트", "Knight"], "b": ["비숍", "Bishop"], "r": ["룩", "Rook"],
	"q": ["퀸", "Queen"], "k": ["킹", "King"], "a": ["아마존", "Amazon"], "h": ["아크비숍", "Archbishop"],
	"c": ["챈슬러", "Chancellor"], "i": ["나이트라이더", "Nightrider"], "m": ["드래곤 비숍", "Dragon Bishop"],
}

static func name_of(letter: String, lang: int) -> String:
	var n: Array = NAMES.get(letter.to_lower(), ["?", "?"])
	return n[lang]

## Fairy-Stockfish 변형 설정. 보통 체스 + 요정 기물 5종 (글자는 위와 같음)
static func variant_ini() -> String:
	return "[staticking:chess]\namazon = a\narchbishop = h\nchancellor = c\ncustomPiece1 = i:NN\ncustomPiece2 = m:BW\npromotionPieceTypes = qrbn\n"
