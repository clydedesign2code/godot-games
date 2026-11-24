@tool
class_name Ground
extends Node2D

## 地面層：草地、人行道、路緣、馬路（含斑馬線）、咖啡廳木地板、地毯與窗光。只畫圖，不擋路。
## 尺寸以 16px 格為單位思考；數字都是像素。材質變化用固定雜湊，不會閃爍。

@export var level_size := Vector2i(640, 240):
	set(value):
		level_size = value
		queue_redraw()
@export var north_walk := Vector2i(144, 166):   # 北側人行道 y 起訖（之後 2px 是路緣）
	set(value):
		north_walk = value
		queue_redraw()
@export var road := Vector2i(168, 208):
	set(value):
		road = value
		queue_redraw()
@export var south_walk := Vector2i(208, 224):
	set(value):
		south_walk = value
		queue_redraw()
@export var crosswalk_x := Vector2i(296, 344):
	set(value):
		crosswalk_x = value
		queue_redraw()
@export var cafe_floor := Rect2i(248, 44, 144, 88):
	set(value):
		cafe_floor = value
		queue_redraw()
@export var door_mat := Rect2i(304, 132, 32, 12):
	set(value):
		door_mat = value
		queue_redraw()
## 地毯（咖啡廳桌子下）。
@export var rugs: Array[Rect2i] = [Rect2i(266, 84, 60, 18), Rect2i(330, 84, 60, 18)]:
	set(value):
		rugs = value
		queue_redraw()
## 人孔蓋的 x。
@export var manhole_x := 520:
	set(value):
		manhole_x = value
		queue_redraw()
## 宮廟前的廟埕（北側人行道換成大塊花崗石）x 起訖；(0, 0) = 沒有。
@export var plaza_x := Vector2i(0, 0):
	set(value):
		plaza_x = value
		queue_redraw()
## 前窗照進地板的光斑：每個 x 起訖。
@export var sun_windows: Array[Vector2i] = [Vector2i(250, 294), Vector2i(346, 390)]:
	set(value):
		sun_windows = value
		queue_redraw()


func _ready() -> void:
	z_index = -10


func _draw() -> void:
	_draw_grass()
	_draw_walk(north_walk)
	_draw_plaza()
	_draw_kerb(north_walk.y)
	_draw_road()
	_draw_walk(south_walk)
	_draw_cafe_floor()


func _draw_grass() -> void:
	var w := level_size.x
	var h := level_size.y
	draw_rect(Rect2(0, 0, w, h), Palette.GRASS)
	# 大塊明暗斑（避免一整片同色）
	for cy in range(0, h, 16):
		for cx in range(0, w, 16):
			var v := PixelArt.hash2(cx, cy, 1)
			if v < 34:
				PixelArt.ellipse(self, Rect2(cx - 4, cy + 2, 22, 9), Palette.GRASS.lerp(Palette.GRASS_LIGHT, 0.45))
			elif v > 228:
				PixelArt.ellipse(self, Rect2(cx - 2, cy + 4, 18, 7), Palette.GRASS.lerp(Palette.GRASS_DARK, 0.35))
	# 草叢與小花
	for cy in range(0, h, 6):
		for cx in range(0, w, 6):
			var v := PixelArt.hash2(cx, cy, 2)
			var x := cx + v % 5
			var y := cy + (v >> 3) % 5
			if v < 40:
				draw_rect(Rect2(x, y, 1, 2), Palette.GRASS_DARK)
				draw_rect(Rect2(x + 2, y + 1, 1, 1), Palette.GRASS_DARK)
			elif v < 70:
				draw_rect(Rect2(x, y, 1, 1), Palette.GRASS_HL)
			elif v > 250:
				var fc: Color = [Palette.PAPER, Palette.MUSTARD, Palette.CORAL][v % 3]
				draw_rect(Rect2(x, y, 1, 1), fc)
				draw_rect(Rect2(x, y + 1, 1, 1), Palette.GRASS_DARK)


func _draw_walk(span: Vector2i) -> void:
	var w := level_size.x
	var y0 := span.x
	var y1 := span.y
	draw_rect(Rect2(0, y0, w, y1 - y0), Palette.STONE)
	var rows := maxi(1, int(round((y1 - y0) / 11.0)))
	var row_h := float(y1 - y0) / rows
	for row in range(rows):
		var ty := y0 + int(row * row_h)
		var th := int((row + 1) * row_h) - int(row * row_h)
		var offset := 8 if row % 2 == 1 else 0
		for tx in range(-offset, w, 16):
			var v := PixelArt.hash2(tx, ty, 5)
			var tile := Rect2(tx, ty, 16, th)
			if v < 70:
				draw_rect(tile, Palette.STONE_LIGHT)
			elif v > 225:
				draw_rect(tile, Palette.STONE_DARK.lerp(Palette.STONE, 0.55))
			draw_rect(Rect2(tx + 1, ty, 14, 1), Palette.STONE_HL)              # 上緣受光
			draw_rect(Rect2(tx, ty, 1, th), Palette.STONE_DARK)                 # 縫
			if v % 7 == 0:
				draw_rect(Rect2(tx + 4 + v % 8, ty + 3 + v % 4, 1, 1), Palette.STONE_DARK)
		draw_rect(Rect2(0, ty + th - 1, w, 1), Palette.STONE_DARK)


## 廟埕：比人行道大的灰色花崗石板，中間一條通往廟門的石板路。
func _draw_plaza() -> void:
	if plaza_x.y <= plaza_x.x:
		return
	var y0 := north_walk.x
	var h := north_walk.y - north_walk.x
	draw_rect(Rect2(plaza_x.x, y0, plaza_x.y - plaza_x.x, h), Palette.STONE_DARK.lerp(Palette.STONE, 0.45))
	var row := 0
	for ty in range(y0, north_walk.y, 7):
		var off := 12 if row % 2 else 0
		for tx in range(plaza_x.x - off, plaza_x.y, 24):
			var x0 := maxi(tx, plaza_x.x)
			var x1 := mini(tx + 24, plaza_x.y)
			if x1 <= x0:
				continue
			var v := PixelArt.hash2(tx, ty, 17)
			if v < 70:
				draw_rect(Rect2(x0, ty, x1 - x0, mini(7, north_walk.y - ty)), Palette.STONE)
			draw_rect(Rect2(x0, ty, x1 - x0, 1), Palette.STONE_LIGHT)
			draw_rect(Rect2(x0, ty, 1, mini(7, north_walk.y - ty)), Palette.STONE_DARK)
		row += 1
	var mid := (plaza_x.x + plaza_x.y) / 2
	draw_rect(Rect2(mid - 12, y0, 24, h), Palette.STONE_LIGHT)
	for ty in range(y0, north_walk.y, 6):
		draw_rect(Rect2(mid - 12, ty, 24, 1), Palette.STONE)
	draw_rect(Rect2(mid - 13, y0, 1, h), Palette.STONE_DARK)
	draw_rect(Rect2(mid + 12, y0, 1, h), Palette.STONE_DARK)


func _draw_kerb(y: int) -> void:
	var w := level_size.x
	draw_rect(Rect2(0, y, w, 1), Palette.STONE_HL)
	draw_rect(Rect2(0, y + 1, w, 1), Palette.STONE_DARK)
	for x in range(0, w, 24):
		draw_rect(Rect2(x, y + 1, 1, 1), Palette.INK_SOFT)


func _draw_road() -> void:
	var w := level_size.x
	var y0 := road.x
	var y1 := road.y
	draw_rect(Rect2(0, y0, w, y1 - y0), Palette.ROAD)
	draw_rect(Rect2(0, y0, w, 2), Palette.ROAD_DARK)                     # 路緣投影
	# 柏油顆粒
	for cy in range(y0 + 2, y1, 3):
		for cx in range(0, w, 3):
			var v := PixelArt.hash2(cx, cy, 8)
			if v < 26:
				draw_rect(Rect2(cx + v % 3, cy, 1, 1), Palette.ROAD_LIGHT)
			elif v > 236:
				draw_rect(Rect2(cx + v % 3, cy, 1, 1), Palette.ROAD_DARK)
	# 中線虛線（斑馬線處留空）
	var mid := (y0 + y1) / 2
	for x in range(4, w, 32):
		if x + 16 > crosswalk_x.x - 4 and x < crosswalk_x.y + 4:
			continue
		draw_rect(Rect2(x, mid - 1, 16, 2), Palette.ROAD_LINE)
		draw_rect(Rect2(x, mid, 16, 1), Palette.ROAD_LINE.lerp(Palette.ROAD, 0.35))
	# 斑馬線：橫條（與車流同方向），有點磨損
	var stripe_y := y0 + 4
	while stripe_y + 3 <= y1 - 3:
		draw_rect(Rect2(crosswalk_x.x, stripe_y, crosswalk_x.y - crosswalk_x.x, 3), Palette.ROAD_LINE)
		for i in range(4):
			var v := PixelArt.hash2(i, stripe_y, 11)
			draw_rect(Rect2(crosswalk_x.x + v % (crosswalk_x.y - crosswalk_x.x), stripe_y + (v >> 4) % 3, 2, 1), Palette.ROAD_LIGHT)
		stripe_y += 6
	# 人孔蓋
	var mh := Rect2(manhole_x, mid + 6, 12, 6)
	PixelArt.ellipse(self, mh, Palette.ROAD_DARK)
	PixelArt.ellipse(self, mh.grow(-1), Palette.ROAD_LIGHT.lerp(Palette.ROAD, 0.5))
	draw_rect(Rect2(mh.position.x + 3, mh.position.y + 2, 6, 1), Palette.ROAD_DARK)
	# 南側路緣（只看得到頂面）
	draw_rect(Rect2(0, y1 - 1, w, 1), Palette.ROAD_DARK)


func _draw_cafe_floor() -> void:
	var f := Rect2(cafe_floor)
	draw_rect(f, Palette.HONEY)
	# 木地板：每列 6px，木條長度與色調錯開
	var row := 0
	var y := int(f.position.y)
	while y < int(f.end.y):
		var x := int(f.position.x) - (row * 11) % 24
		var i := 0
		while x < int(f.end.x):
			var v := PixelArt.hash2(i, row, 13)
			var length := 16 + (v % 3) * 8
			var x0 := maxi(x, int(f.position.x))
			var x1 := mini(x + length, int(f.end.x))
			if x1 > x0:
				var tone: Color = [Palette.HONEY, Palette.HONEY_LIGHT, Palette.HONEY_DARK.lerp(Palette.HONEY, 0.5)][v % 3]
				draw_rect(Rect2(x0, y, x1 - x0, 6), tone)
				draw_rect(Rect2(x0, y, x1 - x0, 1), Palette.HONEY_LIGHT)
				draw_rect(Rect2(x1 - 1, y, 1, 6), Palette.HONEY_DARK)
			x += length
			i += 1
		draw_rect(Rect2(f.position.x, y + 5, f.size.x, 1), Palette.HONEY_DARK)
		y += 6
		row += 1
	# 牆腳陰影
	draw_rect(Rect2(f.position.x, f.position.y, f.size.x, 4), Palette.SHADOW)
	draw_rect(Rect2(f.position.x, f.position.y, 3, f.size.y), Palette.SHADOW)
	# 地毯
	for rug in rugs:
		var rr := Rect2(rug)
		draw_rect(rr.grow(1), Palette.TEAL)
		draw_rect(rr, Palette.SAGE)
		draw_rect(rr.grow(-2), Palette.SAGE_DARK)
		draw_rect(rr.grow(-3), Palette.SAGE)
		for k in range(int(rr.position.x) + 6, int(rr.end.x) - 4, 8):
			draw_rect(Rect2(k, rr.position.y + 1, 2, 1), Palette.CORAL)
			draw_rect(Rect2(k, rr.end.y - 2, 2, 1), Palette.CORAL)
	# 前窗照進來的光斑（往右上斜）
	for span in sun_windows:
		var pts := PackedVector2Array([
			Vector2(span.x, f.end.y), Vector2(span.y, f.end.y),
			Vector2(span.y + 10, f.end.y - 16), Vector2(span.x + 10, f.end.y - 16)])
		draw_colored_polygon(pts, Palette.SUN_PATCH)
	# 門口：門檻是地板，中間一塊小地墊
	var mat := Rect2(door_mat)
	draw_rect(mat, Palette.HONEY)
	draw_rect(Rect2(mat.position.x, mat.position.y, mat.size.x, 1), Palette.HONEY_DARK)
	var rug := Rect2(mat.position.x + 6, mat.position.y + 3, mat.size.x - 12, mat.size.y - 6)
	draw_rect(rug, Palette.WOOD)
	draw_rect(rug.grow(-1), Palette.CORAL_DARK)
	for k in range(int(rug.position.x) + 2, int(rug.end.x) - 1, 3):
		draw_rect(Rect2(k, rug.position.y + 1, 1, rug.size.y - 2), Palette.WOOD)
