class_name BrickSprites
extends RefCounted
## 체스 벽돌깨기 기물 도트 그림 (12-02). 몸통 모양 (x) 만 적고, 테두리 · 밝은 쪽 · 그림자는 저절로 붙임.
## 내 기물 = 상아색 + 진한 갈색 테두리 · 상대 기물 = 검정 + 빨간 테두리.

const SHAPES := {
	"P": [
		".............",
		".....xxx.....",
		"....xxxxx....",
		"....xxxxx....",
		".....xxx.....",
		"....xxxxx....",
		".....xxx.....",
		".....xxx.....",
		"....xxxxx....",
		"...xxxxxxx...",
		"..xxxxxxxxx..",
		"..xxxxxxxxx..",
		"............."],
	"R": [
		".............",
		".xx.xx.xx.xx.",
		".xxxxxxxxxxx.",
		"..xxxxxxxxx..",
		"...xxxxxxx...",
		"...xxxxxxx...",
		"...xxxxxxx...",
		"...xxxxxxx...",
		"...xxxxxxx...",
		"..xxxxxxxxx..",
		".xxxxxxxxxxx.",
		".xxxxxxxxxxx.",
		"............."],
	"B": [
		"......x......",
		".....xxx.....",
		"....xxxxx....",
		"...xxx.xxx...",
		"...xx.xxxx...",
		"....xxxxx....",
		".....xxx.....",
		"....xxxxx....",
		".....xxx.....",
		".....xxx.....",
		"....xxxxx....",
		"..xxxxxxxxx..",
		"..xxxxxxxxx.."],
	"N": [
		".....x.x.....",
		"....xxxxx....",
		"...xxxxxxx...",
		"..xxx.xxxxx..",
		".xxxxxxxxxx..",
		".xxxxxxxxxxx.",
		"..xx..xxxxxx.",
		"......xxxxxx.",
		".....xxxxxx..",
		"....xxxxxxx..",
		"....xxxxxxx..",
		"..xxxxxxxxxx.",
		"..xxxxxxxxxx."],
	"Q": [
		".x...x.x...x.",
		".xx..xxx..xx.",
		".xxx.xxx.xxx.",
		".xxxxxxxxxxx.",
		"..xxxxxxxxx..",
		"...xxxxxxx...",
		"....xxxxx....",
		"....xxxxx....",
		"....xxxxx....",
		"...xxxxxxx...",
		"..xxxxxxxxx..",
		".xxxxxxxxxxx.",
		".xxxxxxxxxxx."],
	"K": [
		"......x......",
		".....xxx.....",
		"......x......",
		"....xxxxx....",
		".xx.xxxxx.xx.",
		"xxxxxxxxxxxxx",
		"xxxxxxxxxxxxx",
		".xxxxxxxxxxx.",
		"..xxxxxxxxx..",
		"...xxxxxxx...",
		"...xxxxxxx...",
		"..xxxxxxxxx..",
		".xxxxxxxxxxx."],
	# 변형 기물 (12-03): 아치비숍 = 비숍 머리 + 말 귀 · 챈슬러 = 룩 성벽 + 말 머리 · 아마존 = 퀸 왕관 + 말 머리
	"A": [
		"....x...x....",
		"....xx.xx....",
		"....xxxxx....",
		"...xxx.xxx...",
		"...xx.xxxx...",
		"....xxxxx....",
		".....xxx.....",
		"....xxxxx....",
		".....xxx.....",
		"....xxxxx....",
		"...xxxxxxx...",
		"..xxxxxxxxx..",
		"..xxxxxxxxx.."],
	"C": [
		".......x.x...",
		".xx.xxxxxxx..",
		".xxxxxx.xxxx.",
		"..xxxxxxxxxx.",
		"...xxxxx.xx..",
		"...xxxxxx....",
		"...xxxxxxx...",
		"...xxxxxxx...",
		"...xxxxxxx...",
		"..xxxxxxxxx..",
		".xxxxxxxxxxx.",
		".xxxxxxxxxxx.",
		"............."],
	"Z": [
		"x..x.x.x..x..",
		"xx.xxxxx.xx..",
		"xxxxx.xxxxx..",
		".xxxxxxxxxxx.",
		"..xxxxxxxxxxx",
		"...xxxxx.xxx.",
		"....xxxxx....",
		"....xxxxx....",
		"....xxxxx....",
		"...xxxxxxx...",
		"..xxxxxxxxx..",
		".xxxxxxxxxxx.",
		".xxxxxxxxxxx."],
}

const PAL := {
	"me": [Color("2b1d12"), Color("e9dcbc"), Color("fff7e2"), Color("b19f7c")],
	"foe": [Color("ff3b3b"), Color("332d3a"), Color("5e5568"), Color("17131b")],
	"white": [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE],
}

static var _cache := {}

## 기물 그림 (15×15 화소, 테두리 1칸 포함). pal = "me" · "foe" · "white" (맞을 때 번쩍)
static func tex(kind: String, pal: String) -> ImageTexture:
	var key := kind + ":" + pal
	if _cache.has(key):
		return _cache[key]
	var rows: Array = SHAPES.get(kind, SHAPES["P"])
	var h := rows.size()
	var w: int = str(rows[0]).length()
	var img := Image.create(w + 2, h + 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c: Array = PAL[pal]
	var body := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and y < h and x < w and str(rows[y])[x] == "x"
	for y in range(-1, h + 1):
		for x in range(-1, w + 1):
			if body.call(x, y):
				var col: Color = c[1]
				if not body.call(x - 1, y) or not body.call(x, y - 1):
					col = c[2]
				elif not body.call(x + 1, y) or not body.call(x, y + 1):
					col = c[3]
				img.set_pixel(x + 1, y + 1, col)
			elif body.call(x - 1, y) or body.call(x + 1, y) or body.call(x, y - 1) or body.call(x, y + 1):
				img.set_pixel(x + 1, y + 1, c[0])
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t
