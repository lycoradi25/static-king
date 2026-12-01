class_name Pieces
extends RefCounted
## 기물표 = data/pieces.cfg. 칸에 놓이는 이름 (code) = 소문자 (흑) / 대문자 (백). 처음 기물은 한 글자 (p n b r q k).
## 걸음은 Betza 글 하나 → 우리 규칙 (betza.gd) 과 엔진 (variant_ini) 이 같은 글을 씀.
## 엔진 글자: 판마다 내 군대에 있는 걸음만 골라 빈 글자에 붙임 (엔진 글자 수 한계 때문).

const DATA := "res://data/pieces.cfg"
const FREE := "acdefghijlmostuvwxyz"   # 엔진에 붙일 글자 (p n b r q k 빼고)

static var _cfg: ConfigFile
static var _emap := {}      # 걸음 글 → 엔진 글자
static var _eini := ""
static var _vnum := 0

static func cfg() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(DATA)
	return _cfg

static func _val(code: String, key: String, def: Variant = "") -> Variant:
	return cfg().get_value(code.to_lower(), key, def)

static func exists(code: String) -> bool:
	return cfg().has_section(code.to_lower())

static func all_codes() -> PackedStringArray:
	return cfg().get_sections()

static func walk(code: String) -> String:
	return str(_val(code, "walk", ""))

static func tier(code: String) -> int:
	return int(_val(code, "tier", 0))

static func value(code: String) -> int:
	return int(_val(code, "value", 0))

static func ability_text(code: String, lang: int) -> String:
	return str(_val(code, "ab" if lang == 0 else "ab_en", ""))

static func desc(code: String, lang: int) -> String:
	return str(_val(code, "desc" if lang == 0 else "desc_en", ""))

static func name_of(code: String, lang: int) -> String:
	return str(_val(code, "name" if lang == 0 else "en", "?"))

static func is_monster(code: String) -> bool:
	return tier(code) >= 3

## 화면 기호 (체스 기호)
static func glyph(code: String) -> String:
	match str(_val(code, "look", "p")):
		"k": return "♚"
		"q": return "♛"
		"r": return "♜"
		"b": return "♝"
		"n": return "♞"
	return "♟"

static func badge(code: String) -> String:
	return str(_val(code, "badge", ""))

# ---------- 엔진 ----------
## 이번 판 엔진 설정을 만든다. codes = 판에 나올 수 있는 백 기물 이름들. 돌려줌: [변형 이름, ini 글]
static func build_engine(codes: Array) -> Array:
	_emap.clear()
	_vnum += 1
	var name := "sk%d" % _vnum
	var lines: Array[String] = ["[%s:chess]" % name]
	var n := 0
	for c in codes:
		var low := str(c).to_lower()
		if low in ["p", "n", "b", "r", "q", "k"]:
			continue
		var w := walk(low)
		if w == "" or _emap.has(w) or n >= FREE.length():
			continue
		_emap[w] = FREE[n]
		n += 1
		lines.append("customPiece%d = %s:%s" % [n, FREE[n - 1], w])
	lines.append("promotionPieceTypes = q")
	# 룩에서 키운 기물도 캐슬링 (Board.castle_rook 과 같게)
	var rooks := "r"
	for c in codes:
		var low := str(c).to_lower()
		if not low in ["p", "n", "b", "r", "q", "k"] and look(low) == "r" and _emap.has(walk(low)) and not rooks.contains(_emap[walk(low)]):
			rooks += " " + str(_emap[walk(low)])
	lines.append("castlingRookPieces = " + rooks)
	_eini = "\n".join(lines) + "\n"
	return [name, _eini]

## 칸 이름 → 엔진 글자 (괴물도 걸음만). 모르는 걸음이면 모양이 닮은 처음 기물.
static func engine_letter(code: String) -> String:
	var low := code.to_lower()
	var white := code == code.to_upper()
	var out := low
	if not low in ["p", "n", "b", "r", "q", "k"]:
		out = _emap.get(walk(low), str(_val(low, "look", "p")))
		if out == "k":
			out = "q"
	return out.to_upper() if white else out

## 생김새 갈래 (p · n · b · r · q · k): 부적 (기병대 · 공성 · 순례자) 이 씀
static func look(code: String) -> String:
	return str(_val(code.to_lower(), "look", "p"))
