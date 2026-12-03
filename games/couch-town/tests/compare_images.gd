extends SceneTree

## 視覺優化的改前／改後對照圖（用戶 2026-12-02：每次做視覺優化都要記錄前後對比）。
## 把兩張圖上下疊成一張：上面「BEFORE」、下面「AFTER」，各自有一條用本專案像素字體寫的標籤列。
## 用法（不用開視窗）：
##   Godot --headless --path games/couch-town --script res://tests/compare_images.gd -- \
##     --before=<改前.png> --after=<改後.png> --out=<對照.png> [--title=<說明，英文大寫>]
## 標籤字放大 SCALE 倍，配合 ArtCapture 的 4 倍截圖。
## 全局規則（2026-12-02）：舊的對照圖永遠不覆蓋——--out 已經有檔案就不寫、回傳錯誤；同一個物件再改一次就用新的編號或日期存一組新的。

const SCALE := 4
const BAR := 9 * SCALE
const GAP := 2 * SCALE


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	if not (args.has("before") and args.has("after") and args.has("out")):
		push_error("need --before= --after= --out=")
		quit(1)
		return
	if FileAccess.file_exists(args["out"]):
		push_error("%s already exists: old comparisons are never overwritten; use a new number or date" % args["out"])
		quit(1)
		return
	var before := Image.load_from_file(args["before"])
	var after := Image.load_from_file(args["after"])
	if before == null or after == null:
		push_error("could not load images")
		quit(1)
		return
	before.convert(Image.FORMAT_RGBA8)
	after.convert(Image.FORMAT_RGBA8)
	var w := maxi(before.get_width(), after.get_width())
	var h := BAR + before.get_height() + GAP + BAR + after.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Palette.INK)
	var title: String = String(args.get("title", "")).to_upper()
	var y := 0
	_label(out, y, "BEFORE" + ("  " + title if title != "" else ""), Palette.PAPER)
	y += BAR
	out.blit_rect(before, Rect2i(Vector2i.ZERO, before.get_size()), Vector2i(0, y))
	y += before.get_height() + GAP
	_label(out, y, "AFTER" + ("  " + title if title != "" else ""), Palette.MUSTARD)
	y += BAR
	out.blit_rect(after, Rect2i(Vector2i.ZERO, after.get_size()), Vector2i(0, y))
	var err := out.save_png(args["out"])
	quit(0 if err == OK else 1)


## 在第 y 列畫一條標籤列，用 PixelFont 的 3×5 字形放大 SCALE 倍寫字。
func _label(img: Image, y: int, text: String, color: Color) -> void:
	img.fill_rect(Rect2i(0, y, img.get_width(), BAR), Palette.INK)
	var x := 2 * SCALE
	var top := y + 2 * SCALE
	for i in range(text.length()):
		var ch := text[i]
		var rows: Array = PixelFont.GLYPHS.get(ch, PixelFont.GLYPHS[" "])
		for row in range(PixelFont.HEIGHT):
			var bits: int = rows[row]
			for bx in range(3):
				if bits & (4 >> bx):
					img.fill_rect(Rect2i(x + bx * SCALE, top + row * SCALE, SCALE, SCALE), color)
		x += PixelFont.ADVANCE * SCALE
