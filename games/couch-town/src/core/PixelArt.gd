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


## 1px 的亮邊／暗邊框（上左亮、下右暗），讓平面看起來有厚度。
static func bevel(ci: CanvasItem, r: Rect2, light: Color, dark: Color) -> void:
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), light)
	ci.draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), light)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), dark)
	ci.draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), dark)
