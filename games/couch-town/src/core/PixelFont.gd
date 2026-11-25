class_name PixelFont
extends RefCounted

## 3×5 像素字型（大寫英文、數字、少數符號），直接用 draw_rect 畫，跟 320×180 畫面同一個像素格。
## 每個字 5 列，每列 3 bit（4=左、2=中、1=右）。字距 1px，字寬 4px。

const GLYPHS := {
	"A": [2, 5, 7, 5, 5], "B": [6, 5, 6, 5, 6], "C": [3, 4, 4, 4, 3], "D": [6, 5, 5, 5, 6],
	"E": [7, 4, 6, 4, 7], "F": [7, 4, 6, 4, 4], "G": [3, 4, 5, 5, 3], "H": [5, 5, 7, 5, 5],
	"I": [7, 2, 2, 2, 7], "J": [1, 1, 1, 5, 2], "K": [5, 5, 6, 5, 5], "L": [4, 4, 4, 4, 7],
	"M": [5, 7, 7, 5, 5], "N": [6, 5, 5, 5, 5], "O": [2, 5, 5, 5, 2], "P": [6, 5, 6, 4, 4],
	"Q": [2, 5, 5, 6, 3], "R": [6, 5, 6, 5, 5], "S": [3, 4, 2, 1, 6], "T": [7, 2, 2, 2, 2],
	"U": [5, 5, 5, 5, 7], "V": [5, 5, 5, 5, 2], "W": [5, 5, 7, 7, 5], "X": [5, 5, 2, 5, 5],
	"Y": [5, 5, 2, 2, 2], "Z": [7, 1, 2, 4, 7],
	"0": [7, 5, 5, 5, 7], "1": [2, 6, 2, 2, 7], "2": [6, 1, 2, 4, 7], "3": [6, 1, 2, 1, 6],
	"4": [5, 5, 7, 1, 1], "5": [7, 4, 6, 1, 6], "6": [3, 4, 7, 5, 7], "7": [7, 1, 2, 2, 2],
	"8": [7, 5, 7, 5, 7], "9": [7, 5, 7, 1, 6],
	"+": [0, 2, 7, 2, 0], "-": [0, 0, 7, 0, 0], "/": [1, 1, 2, 4, 4], ":": [0, 2, 0, 2, 0],
	".": [0, 0, 0, 0, 2], "<": [1, 2, 4, 2, 1], ">": [4, 2, 1, 2, 4], "^": [2, 5, 0, 0, 0],
	"v": [0, 0, 0, 5, 2], " ": [0, 0, 0, 0, 0], "!": [2, 2, 2, 0, 2], "?": [6, 1, 2, 0, 2],
	"(": [1, 2, 2, 2, 1], ")": [4, 2, 2, 2, 4], ",": [0, 0, 0, 2, 4], "'": [2, 2, 0, 0, 0], "=": [0, 7, 0, 7, 0],
}

const ADVANCE := 4
const HEIGHT := 5


static func text_width(text: String) -> int:
	return maxi(0, text.length() * ADVANCE - 1)


## 畫一行字。shadow 不是透明色時，往右下先畫一層陰影。scale = 每個字點的像素大小（標題用 2 或 3）。
static func draw_text(ci: CanvasItem, pos: Vector2, text: String, color: Color, shadow: Color = Color(0, 0, 0, 0), scale: int = 1) -> void:
	if shadow.a > 0.0:
		var off := 1 if scale <= 1 else maxi(1, scale / 2)
		_draw_line(ci, pos + Vector2(off, off), text, shadow, scale)
	_draw_line(ci, pos, text, color, scale)


static func text_width_scaled(text: String, scale: int) -> int:
	return text_width(text) * scale


static func _draw_line(ci: CanvasItem, pos: Vector2, text: String, color: Color, scale: int = 1) -> void:
	var x := pos.x
	for i in range(text.length()):
		var ch := text[i]
		var rows: Array = GLYPHS.get(ch, GLYPHS.get(ch.to_upper(), GLYPHS[" "]))
		for y in range(HEIGHT):
			var bits: int = rows[y]
			for bx in range(3):
				if bits & (4 >> bx):
					ci.draw_rect(Rect2(x + bx * scale, pos.y + y * scale, scale, scale), color)
		x += ADVANCE * scale
