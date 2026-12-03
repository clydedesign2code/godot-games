@tool
class_name Block
extends StaticBody2D

## 場景物件：牆、房子、桌子、櫃台、樹、路燈、灌木、柵欄、長椅、盆栽、信箱、立牌。
## 原點在物件「底邊中央」（腳底線），世界節點用 y-sort 排前後。
## 光線：太陽在左前上方 → 左／上緣亮、右緣暗，投影落在物件右後方（畫在 z=-5 的子節點）。

enum Style { WALL, HOUSE, TABLE, COUNTER, TREE, LAMP, HEDGE, BACKWALL, FENCE, BENCH, PLANT, MAILBOX, SIGNBOARD, INVISIBLE }

@export var size := Vector2i(16, 16):
	set(value):
		size = value
		_rebuild()
@export var face_height := 4:
	set(value):
		face_height = value
		_redraw_all()
@export var style: Style = Style.WALL:
	set(value):
		style = value
		_redraw_all()
## 配色變化（房子：0 杏色＋赤陶，1 鼠尾草＋石板藍）。
@export var variant := 0:
	set(value):
		variant = value
		_redraw_all()
@export var solid := true:
	set(value):
		solid = value
		_rebuild()
## 碰撞只取底部這麼高（0 = 整塊）。樹、路燈、盆栽只擋底部。
@export var collision_height := 0:
	set(value):
		collision_height = value
		_rebuild()

var _shape: CollisionShape2D
var _shadow: Node2D


func _ready() -> void:
	_rebuild()


func rect() -> Rect2:
	return Rect2(-size.x / 2.0, -size.y, size.x, size.y)


func _redraw_all() -> void:
	queue_redraw()
	if _shadow != null:
		_shadow.queue_redraw()


func _rebuild() -> void:
	_redraw_all()
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = CollisionShape2D.new()
		_shape.name = "Shape"
		add_child(_shape, false, Node.INTERNAL_MODE_FRONT)
	if _shadow == null:
		_shadow = Node2D.new()
		_shadow.name = "Shadow"
		_shadow.z_as_relative = false
		_shadow.z_index = -5
		_shadow.draw.connect(_draw_shadow)
		add_child(_shadow, false, Node.INTERNAL_MODE_FRONT)
	var h := size.y if collision_height <= 0 else mini(collision_height, size.y)
	var box := RectangleShape2D.new()
	box.size = Vector2(size.x, h)
	_shape.shape = box
	_shape.position = Vector2(0, -h / 2.0)
	_shape.disabled = not solid


# ─────────────────────────── 投影 ───────────────────────────

func _draw_shadow() -> void:
	var r := rect()
	var s := _shadow
	match style:
		Style.HOUSE:
			# 房子右後方的地面投影（平行四邊形）
			var pts := PackedVector2Array([
				Vector2(r.end.x - 4, r.end.y), Vector2(r.end.x + 8, r.end.y - 5),
				Vector2(r.end.x + 8, r.position.y + 22), Vector2(r.end.x - 4, r.position.y + 14)])
			s.draw_colored_polygon(pts, Palette.SHADOW_SOFT)
		Style.TREE:
			PixelArt.ellipse(s, Rect2(r.position.x + 3, r.end.y - 5, r.size.x + 2, 6), Palette.SHADOW)
		Style.LAMP:
			if _lamp_lit():
				# 視覺優化 #12：夜裡路燈下的一圈暖光（跟咖啡廳室內燈光同一種半透明暖色，疊兩層，中間亮）
				PixelArt.ellipse(s, Rect2(-15, -6, 30, 12), Palette.WARM_LIGHT)
				PixelArt.ellipse(s, Rect2(-9, -4, 18, 8), Palette.WARM_LIGHT)
			# 視覺優化 #11（2026-12-02）：桿子的影子跟房子、咖啡廳的投影同一個方向（往右 12、往後 5）；
			# 之前是往右 11、往後 7.5，比全鎮其他影子陡。
			s.draw_colored_polygon(PackedVector2Array([
				Vector2(-1, -1), Vector2(1, 0), Vector2(13, -5), Vector2(11, -6)]), Palette.SHADOW)
			PixelArt.ellipse(s, Rect2(10, -8, 6, 4), Palette.SHADOW)
		Style.TABLE:
			PixelArt.ellipse(s, Rect2(r.position.x + 2, r.end.y - 6, r.size.x + 1, 7), Palette.SHADOW)
		Style.COUNTER, Style.BENCH, Style.PLANT, Style.MAILBOX, Style.SIGNBOARD:
			PixelArt.ellipse(s, Rect2(r.position.x + 1, r.end.y - 3, r.size.x + 3, 5), Palette.SHADOW)
		Style.FENCE:
			s.draw_rect(Rect2(r.position.x, r.position.y - 2, r.size.x, 2), Palette.SHADOW)
		Style.HEDGE:
			if r.size.x > r.size.y:
				s.draw_rect(Rect2(r.position.x, r.end.y, r.size.x, 3), Palette.SHADOW)
			else:
				s.draw_rect(Rect2(r.end.x, r.position.y, 3, r.size.y), Palette.SHADOW)


# ─────────────────────────── 本體 ───────────────────────────

func _draw() -> void:
	var r := rect()
	match style:
		Style.WALL:
			_draw_wall(r)
		Style.BACKWALL:
			_draw_backwall(r)
		Style.HOUSE:
			_draw_house(r)
		Style.TABLE:
			_draw_table(r)
		Style.COUNTER:
			_draw_counter(r)
		Style.TREE:
			_draw_tree(r)
		Style.LAMP:
			_draw_lamp(r)
		Style.HEDGE:
			_draw_hedge(r)
		Style.FENCE:
			_draw_fence(r)
		Style.BENCH:
			_draw_bench(r)
		Style.PLANT:
			_draw_plant(r)
		Style.MAILBOX:
			_draw_mailbox(r)
		Style.SIGNBOARD:
			_draw_signboard(r)
		Style.INVISIBLE:
			if Engine.is_editor_hint():
				draw_rect(r, Color(1, 0, 1, 0.25))


## 室內牆（從上往下看得到牆頂厚度＋一點正面）。
func _draw_wall(r: Rect2) -> void:
	var f := clampi(face_height, 0, int(r.size.y))
	var top := Rect2(r.position, Vector2(r.size.x, r.size.y - f))
	draw_rect(top, Palette.CREAM_DARK)
	draw_rect(Rect2(top.position.x, top.position.y, top.size.x, 1), Palette.CREAM)
	draw_rect(Rect2(top.position.x, top.position.y, 1, top.size.y), Palette.CREAM)
	if f > 0:
		var face := Rect2(r.position.x, r.end.y - f, r.size.x, f)
		draw_rect(face, Palette.CREAM)
		var wain := mini(5, f - 1)
		draw_rect(Rect2(face.position.x, face.end.y - wain, face.size.x, wain), Palette.TEAL_LIGHT)
		draw_rect(Rect2(face.position.x, face.end.y - wain, face.size.x, 1), Palette.TEAL)
		draw_rect(Rect2(face.position.x, face.position.y, face.size.x, 1), Palette.CREAM_DARK)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Palette.INK_SOFT)


## 咖啡廳後牆：牆頂、層架與杯子、菜單黑板、時鐘、腰板。
func _draw_backwall(r: Rect2) -> void:
	var f := clampi(face_height, 6, int(r.size.y))
	var cap := Rect2(r.position, Vector2(r.size.x, r.size.y - f))
	draw_rect(cap, Palette.CREAM_DARK)
	draw_rect(Rect2(cap.position.x, cap.position.y, cap.size.x, 1), Palette.CREAM)
	var face := Rect2(r.position.x, r.end.y - f, r.size.x, f)
	draw_rect(face, Palette.CREAM)
	draw_rect(Rect2(face.position.x, face.position.y, face.size.x, 1), Palette.CREAM_DARK)
	# 腰板
	var wain_top := face.end.y - 7
	draw_rect(Rect2(face.position.x, wain_top, face.size.x, 7), Palette.TEAL_LIGHT)
	draw_rect(Rect2(face.position.x, wain_top, face.size.x, 1), Palette.TEAL)
	var px := face.position.x + 4
	while px < face.end.x - 6:
		draw_rect(Rect2(px, wain_top + 2, 10, 3), Palette.TEAL)
		draw_rect(Rect2(px, wain_top + 2, 10, 1), Palette.TEAL_DARK)
		px += 14
	# 層架（櫃台上方）與杯罐
	var shelf_y := face.position.y + 7
	draw_rect(Rect2(face.position.x + 14, shelf_y, 44, 2), Palette.WOOD)
	draw_rect(Rect2(face.position.x + 14, shelf_y + 2, 44, 1), Palette.WOOD_DARK)
	var items := [Palette.PAPER, Palette.CORAL, Palette.PAPER, Palette.GLASS, Palette.MUSTARD, Palette.PAPER, Palette.GLASS]
	for i in range(items.size()):
		var ix := face.position.x + 17 + i * 6
		var ih := 3 + (i % 2)
		draw_rect(Rect2(ix, shelf_y - ih, 4, ih), items[i])
		draw_rect(Rect2(ix + 3, shelf_y - ih, 1, ih), Palette.CREAM_DARK)
	# 菜單黑板
	var board := Rect2(face.position.x + 84, face.position.y + 2, 26, 10)
	draw_rect(board.grow(1), Palette.WOOD)
	draw_rect(board, Palette.INK_SOFT)
	for row in range(3):
		var w := 14 + (row * 5) % 9
		draw_rect(Rect2(board.position.x + 3, board.position.y + 2 + row * 3, w, 1), Palette.PAPER)
		draw_rect(Rect2(board.end.x - 6, board.position.y + 2 + row * 3, 3, 1), Palette.MUSTARD)
	# 時鐘
	var clock := Rect2(face.position.x + 124, face.position.y + 3, 7, 7)
	PixelArt.ellipse(self, clock.grow(1), Palette.WOOD_DARK)
	PixelArt.ellipse(self, clock, Palette.PAPER)
	draw_rect(Rect2(clock.position.x + 3, clock.position.y + 1, 1, 3), Palette.INK)
	draw_rect(Rect2(clock.position.x + 3, clock.position.y + 3, 2, 1), Palette.INK)
	# 掛畫
	var art := Rect2(face.position.x + 140, face.position.y + 3, 9, 7)
	draw_rect(art.grow(1), Palette.WOOD)
	draw_rect(art, Palette.GLASS)
	draw_rect(Rect2(art.position.x, art.end.y - 3, art.size.x, 3), Palette.GRASS_LIGHT)
	draw_rect(Rect2(art.position.x + 5, art.position.y + 1, 2, 2), Palette.MUSTARD)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Palette.INK_SOFT)


func _house_colors() -> Dictionary:
	if variant == 1:
		return {
			"wall": Palette.SAGE, "wall_dark": Palette.SAGE_DARK,
			"roof": Palette.SLATE, "roof_dark": Palette.SLATE_DARK, "roof_light": Palette.SLATE_LIGHT,
			"shutter": Palette.MUSTARD, "shutter_dark": Palette.MUSTARD_DARK,
			"door": Palette.CORAL, "door_dark": Palette.CORAL_DARK,
		}
	return {
		"wall": Palette.APRICOT, "wall_dark": Palette.APRICOT_DARK,
		"roof": Palette.TERRACOTTA, "roof_dark": Palette.TERRACOTTA_DARK, "roof_light": Palette.TERRACOTTA_LIGHT,
		"shutter": Palette.TEAL_LIGHT, "shutter_dark": Palette.TEAL,
		"door": Palette.INDIGO, "door_dark": Palette.INDIGO_DARK,
	}


## 3/4 俯視的房子：後坡、屋脊、正面瓦片坡、屋簷、正面牆（窗、百葉、花台、門）。
func _draw_house(r: Rect2) -> void:
	var c := _house_colors()
	var f := clampi(face_height, 16, int(r.size.y) - 20)
	var face_top := r.end.y - f
	var roof := Rect2(r.position, Vector2(r.size.x, r.size.y - f))
	# 煙囪（在後坡上）
	var chim := Rect2(r.position.x + r.size.x * 0.68, r.position.y - 6, 10, 14)
	draw_rect(chim, Palette.APRICOT_DARK)
	draw_rect(Rect2(chim.position.x, chim.position.y, 2, chim.size.y), Palette.APRICOT)
	draw_rect(Rect2(chim.position.x - 1, chim.position.y, chim.size.x + 2, 2), Palette.STONE_DARK)
	# 後坡＋屋脊
	draw_rect(Rect2(roof.position.x, roof.position.y, roof.size.x, 8), c["roof_dark"])
	draw_rect(Rect2(roof.position.x, roof.position.y + 8, roof.size.x, 1), c["roof_light"])
	draw_rect(Rect2(roof.position.x, roof.position.y + 9, roof.size.x, 1), c["roof"])
	# 正面坡（視覺優化 #5，2026-12-02）：一列列互相疊壓的瓦片，每列只畫下緣的暗線和下半的縫。
	# 拿掉了每列上緣的亮線和隨機換色（lerp，色盤外）的瓦片——那些讓整片屋頂變成很花的橫條紋。
	# 靠屋脊兩列 25% 亮網點（避開瓦縫）；靠屋簷的暗面就是下面那條實色的屋簷，不再加網點
	# （試過：暗網點疊在瓦縫上會變成一排小柵欄的花紋）。
	var y := roof.position.y + 10
	var row := 0
	while y < roof.end.y - 4:
		var h := mini(6, int(roof.end.y - 4 - y))
		draw_rect(Rect2(roof.position.x, y, roof.size.x, h), c["roof"])
		var x := roof.position.x - (4 if row % 2 == 1 else 0)
		while x < roof.end.x:
			if x >= roof.position.x:
				draw_rect(Rect2(x, y + h - 3, 1, 2), c["roof_dark"])
			x += 8
		draw_rect(Rect2(roof.position.x, y + h - 1, roof.size.x, 1), c["roof_dark"])
		y += 6
		row += 1
	PixelArt.halftone(self, Rect2i(int(roof.position.x), int(roof.position.y) + 10, int(roof.size.x), 2),
		c["roof_light"], PixelArt.DOTS_25, Vector2i(global_position))
	# 左緣受光、右緣背光
	draw_rect(Rect2(roof.position.x, roof.position.y + 8, 1, roof.size.y - 8), c["roof_light"])
	draw_rect(Rect2(roof.end.x - 2, roof.position.y, 2, roof.size.y), c["roof_dark"])
	# 屋簷底
	draw_rect(Rect2(roof.position.x, roof.end.y - 4, roof.size.x, 4), c["roof_dark"])
	draw_rect(Rect2(roof.position.x, roof.end.y - 1, roof.size.x, 1), Palette.INK_SOFT)
	# 正面牆（比屋頂內縮，露出屋簷）
	var wall := Rect2(r.position.x + 4, face_top, r.size.x - 8, f)
	draw_rect(wall, c["wall"])
	draw_rect(Rect2(wall.position.x, wall.position.y, 1, wall.size.y), Palette.PAPER)
	draw_rect(Rect2(wall.end.x - 3, wall.position.y, 3, wall.size.y), c["wall_dark"])
	draw_rect(Rect2(wall.position.x, wall.position.y, wall.size.x, 3), Palette.SHADOW_DEEP)  # 屋簷投影
	# 投影往下用網點淡出（之前只有 3px 的一條，牆跟屋頂看起來黏在一起）
	var wx0 := int(wall.position.x)
	var wy0 := int(wall.position.y)
	var ww := int(wall.size.x)
	PixelArt.halftone(self, Rect2i(wx0, wy0 + 3, ww, 2), c["wall_dark"], PixelArt.DOTS_50, Vector2i(global_position))
	PixelArt.halftone(self, Rect2i(wx0, wy0 + 5, ww, 2), c["wall_dark"], PixelArt.DOTS_25, Vector2i(global_position))
	# 石砌牆腳（一排錯縫石塊）
	var base_top := wall.end.y - 7
	draw_rect(Rect2(wall.position.x, base_top, wall.size.x, 7), Palette.STONE)
	draw_rect(Rect2(wall.position.x, base_top, wall.size.x, 1), Palette.STONE_HL)
	draw_rect(Rect2(wall.position.x, base_top + 3, wall.size.x, 1), Palette.STONE_DARK)
	draw_rect(Rect2(wall.position.x, wall.end.y - 1, wall.size.x, 1), Palette.STONE_DARK)
	var bx := wall.position.x + 3
	var brow := 0
	while bx < wall.end.x:
		draw_rect(Rect2(bx, base_top + 1, 1, 2), Palette.STONE_DARK)
		draw_rect(Rect2(bx + 5, base_top + 4, 1, 2), Palette.STONE_DARK)
		bx += 10
		brow += 1
	draw_rect(Rect2(wall.end.x - 3, base_top, 3, 7), Palette.STONE_DARK)
	# 門
	var door := Rect2(-7, r.end.y - 30, 14, 28)
	draw_rect(door.grow(1), Palette.PAPER)
	draw_rect(door, c["door"])
	draw_rect(Rect2(door.end.x - 3, door.position.y, 3, door.size.y), c["door_dark"])
	draw_rect(Rect2(door.position.x + 2, door.position.y + 2, 6, 5), Palette.GLASS)
	draw_rect(Rect2(door.position.x + 2, door.position.y + 2, 2, 2), Palette.GLASS_HL)
	draw_rect(Rect2(door.end.x - 4, door.position.y + 10, 1, 2), Palette.MUSTARD)
	draw_rect(Rect2(door.position.x - 3, r.end.y - 2, door.size.x + 6, 2), Palette.STONE_LIGHT)
	# 窗：門的左右各兩扇
	var wi := 0
	for wx in [wall.position.x + 12, wall.position.x + 40, wall.end.x - 54, wall.end.x - 26]:
		_draw_window(Vector2(wx, face_top + 11), c, wi)
		wi += 1
	# 門牌
	draw_rect(Rect2(door.end.x + 4, door.position.y + 3, 5, 4), Palette.PAPER)
	draw_rect(Rect2(door.end.x + 5, door.position.y + 4, 3, 2), c["door"])


## 窗（視覺優化 #6，2026-12-02）：之前兩棟房子、每一扇窗都一模一樣（同樣的百葉、同樣順序的花），像複製貼上。
## 現在兩棟各有自己的窗：杏色牆（variant 0）是百葉窗＋花台，每扇的花順序不同、其中一扇拉著窗簾；
## 灰綠牆（variant 1）是沒有百葉的白框窗，上有石頭窗楣、下有石頭窗台，兩側的窗拉著窗簾。
## i：這扇窗是第幾扇（0..3，由左到右）。
func _draw_window(p: Vector2, c: Dictionary, i: int = 0) -> void:
	var w := Rect2(p, Vector2(14, 12))
	if variant == 1:
		_draw_sash_window(w, i == 0 or i == 3)
		return
	draw_rect(Rect2(p.x - 4, p.y, 3, 12), c["shutter"])
	draw_rect(Rect2(p.x - 4, p.y + 11, 3, 1), c["shutter_dark"])
	draw_rect(Rect2(w.end.x + 1, p.y, 3, 12), c["shutter"])
	draw_rect(Rect2(w.end.x + 3, p.y, 1, 12), c["shutter_dark"])
	draw_rect(w, Palette.PAPER)
	var glass := w.grow(-1)
	draw_rect(glass, Palette.GLASS)
	draw_rect(Rect2(glass.position.x, glass.end.y - 4, glass.size.x, 4), Palette.GLASS_DARK)
	draw_rect(Rect2(glass.position.x + 1, glass.position.y + 1, 2, 1), Palette.GLASS_HL)
	draw_rect(Rect2(glass.position.x + 1, glass.position.y + 2, 1, 1), Palette.GLASS_HL)
	if i == 1:
		_draw_curtain(glass, true, false)
	draw_rect(Rect2(glass.position.x + glass.size.x / 2.0, glass.position.y, 1, glass.size.y), Palette.PAPER)
	draw_rect(Rect2(glass.position.x, glass.position.y + 4, glass.size.x, 1), Palette.PAPER)
	# 花台：每扇窗的花順序不同
	var box := Rect2(p.x - 1, w.end.y, 16, 3)
	draw_rect(box, Palette.WOOD)
	draw_rect(Rect2(box.position.x, box.end.y - 1, box.size.x, 1), Palette.WOOD_DARK)
	var flowers := [Palette.CORAL, Palette.MUSTARD, Palette.PAPER, Palette.CORAL, Palette.MUSTARD]
	for k in range(5):
		draw_rect(Rect2(box.position.x + 1 + k * 3, box.position.y - 2, 2, 2), Palette.LEAF)
		draw_rect(Rect2(box.position.x + 1 + k * 3, box.position.y - 2, 1, 1), flowers[(k + i * 2) % 5])


## 灰綠牆房子的窗：白窗框、十字窗櫺、上面石頭窗楣、下面石頭窗台；curtains = 兩邊拉著窗簾。
func _draw_sash_window(w: Rect2, curtains: bool) -> void:
	draw_rect(Rect2(w.position.x - 2, w.position.y - 3, w.size.x + 4, 2), Palette.STONE_LIGHT)
	draw_rect(Rect2(w.position.x - 2, w.position.y - 1, w.size.x + 4, 1), Palette.STONE_DARK)
	draw_rect(w, Palette.PAPER)
	var glass := w.grow(-1)
	draw_rect(glass, Palette.GLASS)
	draw_rect(Rect2(glass.position.x, glass.end.y - 4, glass.size.x, 4), Palette.GLASS_DARK)
	if curtains:
		_draw_curtain(glass, true, true)
	else:
		draw_rect(Rect2(glass.position.x + 1, glass.position.y + 1, 2, 1), Palette.GLASS_HL)
	draw_rect(Rect2(glass.position.x + glass.size.x / 2.0, glass.position.y, 1, glass.size.y), Palette.PAPER)
	draw_rect(Rect2(glass.position.x, glass.position.y + 4, glass.size.x, 1), Palette.PAPER)
	draw_rect(Rect2(w.position.x - 2, w.end.y, w.size.x + 4, 2), Palette.STONE_LIGHT)
	draw_rect(Rect2(w.position.x - 2, w.end.y + 2, w.size.x + 4, 1), Palette.STONE_DARK)


## 窗簾：奶油色的布，內側一條暗褶。
func _draw_curtain(glass: Rect2, left: bool, right: bool) -> void:
	if left:
		draw_rect(Rect2(glass.position.x, glass.position.y, 3, glass.size.y), Palette.CREAM)
		draw_rect(Rect2(glass.position.x + 2, glass.position.y, 1, glass.size.y), Palette.CREAM_DARK)
	if right:
		draw_rect(Rect2(glass.end.x - 3, glass.position.y, 3, glass.size.y), Palette.CREAM)
		draw_rect(Rect2(glass.end.x - 3, glass.position.y, 1, glass.size.y), Palette.CREAM_DARK)


## 圓咖啡桌（3/4 俯視：橢圓桌面＋桌緣＋中柱）。
func _draw_table(r: Rect2) -> void:
	var top := Rect2(r.position.x, r.position.y, r.size.x, r.size.y - 4)
	draw_rect(Rect2(-1, top.end.y - 2, 3, 6), Palette.WOOD_DARK)
	draw_rect(Rect2(-4, r.end.y - 1, 9, 1), Palette.WOOD_DARK)
	PixelArt.ellipse(self, Rect2(top.position.x, top.position.y + 2, top.size.x, top.size.y), Palette.WOOD_DARK)
	PixelArt.ellipse(self, top, Palette.WOOD)
	PixelArt.ellipse(self, top.grow_individual(-2, -1, -3, -2), Palette.WOOD_LIGHT)
	draw_rect(Rect2(top.position.x + 4, top.position.y + 2, 3, 1), Palette.HONEY_LIGHT)


func _draw_counter(r: Rect2) -> void:
	var f := clampi(face_height, 3, int(r.size.y) - 3)
	var top := Rect2(r.position, Vector2(r.size.x, r.size.y - f))
	draw_rect(top, Palette.PAPER)
	draw_rect(Rect2(top.position.x, top.end.y - 1, top.size.x, 1), Palette.CREAM_DARK)
	var face := Rect2(r.position.x, r.end.y - f, r.size.x, f)
	draw_rect(face, Palette.WOOD)
	var x := face.position.x + 2
	while x < face.end.x - 6:
		draw_rect(Rect2(x, face.position.y + 1, 8, f - 3), Palette.WOOD_LIGHT)
		draw_rect(Rect2(x + 1, face.position.y + 2, 6, f - 5), Palette.WOOD)
		x += 11
	draw_rect(Rect2(face.position.x, face.end.y - 1, face.size.x, 1), Palette.WOOD_DARK)
	# 咖啡機（珊瑚色機身、金屬頂）
	var m := Rect2(top.position.x + 5, top.position.y - 7, 12, 9)
	draw_rect(m, Palette.CORAL)
	draw_rect(Rect2(m.end.x - 3, m.position.y, 3, m.size.y), Palette.CORAL_DARK)
	draw_rect(Rect2(m.position.x, m.position.y, m.size.x, 2), Palette.STONE_LIGHT)
	draw_rect(Rect2(m.position.x + 3, m.position.y + 5, 3, 2), Palette.INK_SOFT)
	draw_rect(Rect2(m.position.x + 3, m.end.y - 1, 3, 2), Palette.PAPER)
	# 蛋糕罩
	var dome := Rect2(top.position.x + 26, top.position.y - 6, 10, 8)
	PixelArt.ellipse(self, dome, Palette.GLASS)
	draw_rect(Rect2(dome.position.x + 2, dome.position.y + 3, 6, 4), Palette.CORAL)
	draw_rect(Rect2(dome.position.x + 2, dome.position.y + 3, 6, 1), Palette.PAPER)
	draw_rect(Rect2(dome.position.x + 2, dome.position.y + 1, 2, 1), Palette.GLASS_HL)
	draw_rect(Rect2(dome.position.x, dome.end.y - 1, dome.size.x, 1), Palette.STONE_DARK)
	# 收銀機
	var reg := Rect2(top.end.x - 13, top.position.y - 4, 9, 6)
	draw_rect(reg, Palette.INK_SOFT)
	draw_rect(Rect2(reg.position.x + 1, reg.position.y + 1, 4, 2), Palette.GRASS_HL)


## 圓樹冠：左上亮、右下暗，加幾點高光。
## 樹（視覺優化 #9，2026-12-02）：之前全鎮 11 棵都是同一個圓樹冠、只有大小不同。
## 現在依位置固定挑三種形狀之一（不用改場景檔，同一棵樹每次都一樣）：圓的、兩團疊在一起的、細高的。
## 三種都一樣：左上亮、右下暗（LEAF_DARK 外圈、LEAF、左上 LEAF_LIGHT）、幾點 LEAF_HL，樹幹右側暗。
func _draw_tree(r: Rect2) -> void:
	draw_rect(Rect2(-2, r.end.y - 7, 4, 7), Palette.WOOD)
	draw_rect(Rect2(1, r.end.y - 7, 1, 7), Palette.WOOD_DARK)
	var crown := Rect2(r.position.x, r.position.y, r.size.x, r.size.y - 5)
	var cx := crown.position.x
	var cy := crown.position.y
	var cw := crown.size.x
	var ch := crown.size.y
	match PixelArt.hash2(int(position.x), int(position.y), 9) % 3:
		1:
			# 兩團：後面左邊一團大的、前面右邊一團小的，輪廓不再是正圓
			var back := Rect2(cx, cy + floorf(ch * 0.2), floorf(cw * 0.72), floorf(ch * 0.8))
			var front := Rect2(cx + floorf(cw * 0.38), cy, floorf(cw * 0.62), floorf(ch * 0.72))
			for lobe: Rect2 in [back, front]:
				PixelArt.ellipse(self, lobe, Palette.LEAF_DARK)
			for lobe: Rect2 in [back, front]:
				PixelArt.ellipse(self, lobe.grow_individual(0, 0, -2, -2), Palette.LEAF)
			PixelArt.ellipse(self, Rect2(back.position.x + 2, back.position.y + 1, floorf(back.size.x * 0.5), floorf(back.size.y * 0.45)), Palette.LEAF_LIGHT)
			PixelArt.ellipse(self, Rect2(front.position.x + 2, front.position.y + 1, floorf(front.size.x * 0.55), floorf(front.size.y * 0.5)), Palette.LEAF_LIGHT)
		2:
			# 細高：樹冠窄一點、高一點
			var tall := Rect2(cx + floorf(cw * 0.18), cy - 3, floorf(cw * 0.64), ch + 3)
			PixelArt.ellipse(self, tall, Palette.LEAF_DARK)
			PixelArt.ellipse(self, tall.grow_individual(0, 0, -2, -2), Palette.LEAF)
			PixelArt.ellipse(self, Rect2(tall.position.x + 2, tall.position.y + 2, floorf(tall.size.x * 0.5), floorf(tall.size.y * 0.5)), Palette.LEAF_LIGHT)
		_:
			PixelArt.ellipse(self, crown, Palette.LEAF_DARK)
			PixelArt.ellipse(self, crown.grow_individual(0, 0, -2, -2), Palette.LEAF)
			PixelArt.ellipse(self, Rect2(cx + 2, cy + 1, floorf(cw * 0.6), floorf(ch * 0.55)), Palette.LEAF_LIGHT)
	for i in range(4):
		var hx := cx + 3 + (PixelArt.hash2(i, int(position.x)) % maxi(1, int(cw * 0.5)))
		var hy := cy + 2 + (PixelArt.hash2(i, int(position.y), 3) % maxi(1, int(ch * 0.4)))
		draw_rect(Rect2(hx, hy, 2, 1), Palette.LEAF_HL)
	draw_rect(Rect2(cx + 3, crown.end.y - 2, cw - 6, 1), Palette.LEAF_DARK)


## 夜晚回合的路燈是亮的（視覺優化 #12）。直接看這一局的玩法（Rules.mode，進關卡時就設好），不用另外開關、也不用記得關掉。
func _lamp_lit() -> bool:
	return not Engine.is_editor_hint() and Rules.mode == Rules.Mode.NIGHT


func _draw_lamp(r: Rect2) -> void:
	draw_rect(Rect2(-2, r.end.y - 2, 4, 2), Palette.SLATE_DARK)
	draw_rect(Rect2(-1, r.position.y + 5, 2, r.size.y - 6), Palette.SLATE_DARK)
	draw_rect(Rect2(-1, r.position.y + 5, 1, r.size.y - 6), Palette.SLATE)
	var head := Rect2(-3, r.position.y, 6, 5)
	if _lamp_lit():
		PixelArt.ellipse(self, Rect2(-7, head.position.y - 3, 14, 11), Palette.WARM_LIGHT)   # 燈頭的光暈
	draw_rect(head, Palette.SLATE_DARK)
	if _lamp_lit():
		draw_rect(Rect2(head.position.x + 1, head.position.y + 1, 4, 3), Palette.MUSTARD)
		draw_rect(Rect2(head.position.x + 2, head.position.y + 2, 2, 1), Palette.HONEY_LIGHT)
	else:
		draw_rect(Rect2(head.position.x + 1, head.position.y + 1, 4, 3), Palette.PAPER)
		draw_rect(Rect2(head.position.x + 1, head.position.y + 1, 2, 1), Palette.MUSTARD)
	draw_rect(Rect2(head.position.x - 1, head.position.y - 1, 8, 1), Palette.SLATE_DARK)


## 灌木叢（橫的或直的）：後排暗、前排亮，大小錯開，偶爾開花。
func _draw_hedge(r: Rect2) -> void:
	var horizontal := r.size.x >= r.size.y
	var length := r.size.x if horizontal else r.size.y
	var thick := r.size.y if horizontal else r.size.x
	draw_rect(r, Palette.LEAF_DARK)
	var seed := int(position.x + position.y)
	for layer in range(2):
		var t := -4.0 + layer * 5.0
		var i := 0
		while t < length:
			var v := PixelArt.hash2(i, layer, seed)
			var bw := 10.0 + float(v % 9)
			var bh := thick - 2.0 + float((v >> 3) % 4) - layer * 2.0
			var lift := float((v >> 5) % 3) - (1.0 if layer == 0 else -1.0)
			var bush: Rect2
			if horizontal:
				bush = Rect2(r.position.x + t, r.position.y + lift, bw, bh)
			else:
				bush = Rect2(r.position.x + lift - 1.0, r.position.y + t, bh, bw)
			# 視覺優化 #10：後排是深綠的灌木、頂上一點中綠；前排中綠、頂上淺綠——只用色盤的葉子四階（之前後排用 lerp 調色）
			var base: Color = Palette.LEAF if layer == 1 else Palette.LEAF_DARK
			var top: Color = Palette.LEAF_LIGHT if layer == 1 else Palette.LEAF
			PixelArt.ellipse(self, bush, base)
			PixelArt.ellipse(self, Rect2(bush.position.x + 2, bush.position.y + 1, bush.size.x * 0.5, bush.size.y * 0.45), top)
			if layer == 1 and v % 2 == 0:
				draw_rect(Rect2(bush.position.x + 3, bush.position.y + 2, 2, 1), Palette.LEAF_HL)
			if layer == 1 and v % 5 == 0:
				var fc: Color = [Palette.PAPER, Palette.CORAL, Palette.MUSTARD][(v >> 2) % 3]
				draw_rect(Rect2(bush.position.x + bush.size.x * 0.6, bush.position.y + bush.size.y * 0.5, 1, 1), fc)
			t += bw * 0.7
			i += 1


## 白色木柵欄。
func _draw_fence(r: Rect2) -> void:
	var rail_y := r.position.y + 4
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, r.size.y), Palette.GRASS_DARK)
	draw_rect(Rect2(r.position.x, rail_y, r.size.x, 2), Palette.CREAM_DARK)
	draw_rect(Rect2(r.position.x, rail_y + 5, r.size.x, 2), Palette.CREAM_DARK)
	var x := r.position.x + 1
	while x < r.end.x - 2:
		draw_rect(Rect2(x, r.position.y + 1, 3, r.size.y - 1), Palette.CREAM)
		draw_rect(Rect2(x + 1, r.position.y, 1, 1), Palette.CREAM)
		draw_rect(Rect2(x + 2, r.position.y + 1, 1, r.size.y - 1), Palette.CREAM_DARK)
		draw_rect(Rect2(x, r.end.y - 1, 3, 1), Palette.STONE_DARK)
		x += 6


func _draw_bench(r: Rect2) -> void:
	draw_rect(Rect2(r.position.x + 2, r.end.y - 3, 2, 3), Palette.INK_SOFT)
	draw_rect(Rect2(r.end.x - 4, r.end.y - 3, 2, 3), Palette.INK_SOFT)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 2), Palette.WOOD)
	draw_rect(Rect2(r.position.x, r.position.y + 2, r.size.x, 1), Palette.WOOD_DARK)
	draw_rect(Rect2(r.position.x, r.position.y + 3, r.size.x, 2), Palette.WOOD_LIGHT)
	draw_rect(Rect2(r.position.x, r.position.y + 5, r.size.x, 1), Palette.WOOD_DARK)


func _draw_plant(r: Rect2) -> void:
	var pot := Rect2(r.position.x + 1, r.end.y - 5, r.size.x - 2, 5)
	draw_rect(pot, Palette.TERRACOTTA)
	draw_rect(Rect2(pot.end.x - 2, pot.position.y, 2, pot.size.y), Palette.TERRACOTTA_DARK)
	draw_rect(Rect2(pot.position.x - 1, pot.position.y, pot.size.x + 2, 1), Palette.TERRACOTTA_LIGHT)
	var leaves := Rect2(r.position.x - 1, r.position.y, r.size.x + 2, r.size.y - 4)
	PixelArt.ellipse(self, leaves, Palette.LEAF_DARK)
	PixelArt.ellipse(self, leaves.grow_individual(0, 0, -2, -1), Palette.LEAF)
	PixelArt.ellipse(self, Rect2(leaves.position.x + 1, leaves.position.y + 1, leaves.size.x * 0.5, leaves.size.y * 0.5), Palette.LEAF_LIGHT)


func _draw_mailbox(r: Rect2) -> void:
	draw_rect(Rect2(-1, r.end.y - 5, 2, 5), Palette.SLATE_DARK)
	var box := Rect2(r.position.x, r.position.y, r.size.x, r.size.y - 5)
	draw_rect(box, Palette.CORAL)
	draw_rect(Rect2(box.end.x - 2, box.position.y, 2, box.size.y), Palette.CORAL_DARK)
	draw_rect(Rect2(box.position.x, box.position.y, box.size.x, 1), Palette.PAPER)
	draw_rect(Rect2(box.position.x + 1, box.position.y + 2, box.size.x - 3, 1), Palette.INK_SOFT)


## 人行道上的 A 字立牌（畫一杯咖啡，不寫字）。
func _draw_signboard(r: Rect2) -> void:
	var b := Rect2(r.position.x, r.position.y, r.size.x, r.size.y - 1)
	draw_rect(b, Palette.WOOD)
	draw_rect(b.grow(-1), Palette.INK_SOFT)
	draw_rect(Rect2(b.position.x + 2, b.position.y + 3, 4, 3), Palette.PAPER)
	draw_rect(Rect2(b.position.x + 6, b.position.y + 4, 1, 1), Palette.PAPER)
	draw_rect(Rect2(b.position.x + 3, b.position.y + 2, 1, 1), Palette.STONE)
	draw_rect(Rect2(b.position.x + 2, b.end.y - 3, b.size.x - 4, 1), Palette.MUSTARD)
	draw_rect(Rect2(b.position.x, r.end.y - 1, 1, 1), Palette.WOOD_DARK)
	draw_rect(Rect2(b.end.x - 1, r.end.y - 1, 1, 1), Palette.WOOD_DARK)
