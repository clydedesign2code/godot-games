class_name PixelArt
extends RefCounted

## 程序像素畫的共用工具：固定雜湊（同一格每次都畫一樣）、像素橢圓、字元圖。
## 全部以整數像素繪製，搭配 320×180 viewport 不會出現半像素。


## 同一組 (x, y, seed) 永遠回傳同一個 0..255 的值，用來做不會閃爍的材質變化。
static func hash2(x: int, y: int, seed: int = 0) -> int:
	var h := (x * 374761393 + y * 668265263 + seed * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return (h ^ (h >> 16)) & 0xff


## 像素橢圓（逐列填色）。rect 為外接矩形。
static func ellipse(ci: CanvasItem, rect: Rect2, color: Color) -> void:
	var w := int(rect.size.x)
	var h := int(rect.size.y)
	if w <= 0 or h <= 0:
		return
	var cx := w / 2.0
	var cy := h / 2.0
	for row in range(h):
		var dy := (row + 0.5 - cy) / cy
		var half := cx * sqrt(maxf(0.0, 1.0 - dy * dy))
		var x0 := int(round(cx - half))
		var x1 := int(round(cx + half))
		if x1 > x0:
			ci.draw_rect(Rect2(rect.position.x + x0, rect.position.y + row, x1 - x0, 1), color)


## 用字元圖畫小圖：rows 每列一個字串，legend 把字元對應到顏色；'.' 與空白是透明。
## flip = true 時左右鏡像。
static func sprite(ci: CanvasItem, origin: Vector2, rows: PackedStringArray, legend: Dictionary, flip: bool = false) -> void:
	for y in range(rows.size()):
		var line := rows[y]
		var n := line.length()
		var x := 0
		while x < n:
			var ch := line[x]
			if ch == "." or ch == " " or not legend.has(ch):
				x += 1
				continue
			# 合併同色的連續像素，減少繪圖呼叫
			var run := 1
			while x + run < n and line[x + run] == ch:
				run += 1
			var px := (n - x - run) if flip else x
			ci.draw_rect(Rect2(origin.x + px, origin.y + y, run, 1), legend[ch])
			x += run


# ─── 網點（全場唯一的網點規格，2026-12-02 用戶同意；見 docs/VISUAL_POLISH.md） ───
## 4×4 有序抖色（Bayer）。點的位置對齊世界座標，所以全場同一個格線、同一個角度。
## 只用三種密度：DOTS_25、DOTS_50、DOTS_75；顏色只用同一材質相鄰的兩階，不產生新顏色。
## 注意：4×4 的格子要至少兩列（最好四列）才是標示的密度；只畫一列會變成 0%、50% 或 100%。
const BAYER4 := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const DOTS_25 := 4
const DOTS_50 := 8
const DOTS_75 := 12


## (x, y) 這一點在這個密度下要不要點。
static func dot_on(x: int, y: int, level: int) -> bool:
	return BAYER4[(y & 3) * 4 + (x & 3)] < level


## 在 r 範圍內，用 color 點上 level 密度的網點。同一列連續的點合併成一筆。
## phase：畫布原點的世界座標（例如 Vector2i(global_position)），讓不同物件的網點都對齊同一個世界格子；
## 原點本來就在 (0, 0) 或 4 的倍數上的物件可以不給。
static func halftone(ci: CanvasItem, r: Rect2i, color: Color, level: int, phase: Vector2i = Vector2i.ZERO) -> void:
	if level <= 0:
		return
	if level >= 16:
		ci.draw_rect(Rect2(r), color)
		return
	for y in range(r.position.y, r.end.y):
		var x := r.position.x
		while x < r.end.x:
			if not dot_on(x + phase.x, y + phase.y, level):
				x += 1
				continue
			var run := 1
			while x + run < r.end.x and dot_on(x + run + phase.x, y + phase.y, level):
				run += 1
			ci.draw_rect(Rect2(x, y, run, 1), color)
			x += run


## 1px 的亮邊／暗邊框（上左亮、下右暗），讓平面看起來有厚度。
static func bevel(ci: CanvasItem, r: Rect2, light: Color, dark: Color) -> void:
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), light)
	ci.draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), light)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), dark)
	ci.draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), dark)
