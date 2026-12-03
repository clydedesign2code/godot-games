@tool
class_name CafeFacade
extends Node2D

## 咖啡廳正面牆：招牌、條紋遮雨棚、大窗（看得到店內暖光）、敞開的門口。
## 原點在正面牆底邊中央（跟街道同一條 y-sort 線），所以站在人行道上的玩家畫在它前面。
## 跟著 ../Roof 的 opacity 一起淡出，露出店內的矮牆與地板。

@export var width := 160
@export var height := 34
@export var door_width := 32


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var roof := get_node_or_null("../Roof") as CafeRoof
	if roof != null and not is_equal_approx(modulate.a, roof.opacity):
		modulate.a = roof.opacity


func _draw() -> void:
	var half := width / 2.0
	var wall := Rect2(-half, -height, width, height)
	draw_rect(wall, Palette.CREAM)
	draw_rect(Rect2(wall.position.x, wall.position.y, 1, wall.size.y), Palette.PAPER)
	draw_rect(Rect2(wall.end.x - 3, wall.position.y, 3, wall.size.y), Palette.CREAM_DARK)
	draw_rect(Rect2(wall.position.x, wall.position.y, wall.size.x, 3), Palette.SHADOW_DEEP)
	# 屋簷投影往下用網點淡出（視覺優化 #5，跟民宅一樣）
	var phase := Vector2i(global_position)
	PixelArt.halftone(self, Rect2i(int(wall.position.x), int(wall.position.y) + 3, int(wall.size.x), 2), Palette.CREAM_DARK, PixelArt.DOTS_50, phase)
	PixelArt.halftone(self, Rect2i(int(wall.position.x), int(wall.position.y) + 5, int(wall.size.x), 2), Palette.CREAM_DARK, PixelArt.DOTS_25, phase)
	# 牆腳（咖啡廳主色：深青）
	draw_rect(Rect2(wall.position.x, -4, wall.size.x, 4), Palette.TEAL)
	draw_rect(Rect2(wall.position.x, -4, wall.size.x, 1), Palette.TEAL_LIGHT)
	draw_rect(Rect2(wall.position.x, -1, wall.size.x, 1), Palette.TEAL_DARK)
	var dh := door_width / 2.0
	_draw_awning(Rect2(-half + 2, -height + 10, half - dh - 4, 7))
	_draw_awning(Rect2(dh + 2, -height + 10, half - dh - 4, 7))
	_draw_window(Rect2(-half + 6, -height + 19, half - dh - 12, 11))
	_draw_window(Rect2(dh + 6, -height + 19, half - dh - 12, 11))
	_draw_door(Rect2(-dh, -height + 10, door_width, height - 10))
	_draw_sign(Rect2(-17, -height + 1, 34, 9))


func _draw_awning(r: Rect2) -> void:
	# 遮雨棚在牆上的投影
	draw_rect(Rect2(r.position.x, r.end.y, r.size.x, 3), Palette.SHADOW)
	var x := 0
	while x < int(r.size.x):
		var stripe := Palette.CORAL if (x / 4) % 2 == 0 else Palette.PAPER
		var w := mini(4, int(r.size.x) - x)
		draw_rect(Rect2(r.position.x + x, r.position.y, w, r.size.y - 1), stripe)
		# 波浪下緣：每條中間多垂 1px
		draw_rect(Rect2(r.position.x + x + 1, r.end.y - 1, maxi(1, w - 2), 1), stripe)
		x += 4
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), Palette.CORAL_DARK)
	draw_rect(Rect2(r.position.x, r.position.y + 2, r.size.x, 1), Color(Palette.CORAL_DARK, 0.35))


func _draw_window(r: Rect2) -> void:
	draw_rect(r.grow(1), Palette.PAPER)
	draw_rect(r, Palette.GLASS)
	# 下半部：店內的暖色、桌子剪影與燈
	var inner := Rect2(r.position.x, r.position.y + 4, r.size.x, r.size.y - 4)
	draw_rect(inner, Palette.HONEY_DARK)
	draw_rect(Rect2(inner.position.x, inner.end.y - 3, inner.size.x, 3), Palette.WOOD)
	for i in range(int(r.size.x / 12.0)):
		var cx := r.position.x + 6 + i * 12
		draw_rect(Rect2(cx - 3, inner.end.y - 4, 6, 1), Palette.WOOD_DARK)
		draw_rect(Rect2(cx, inner.position.y, 1, 2), Palette.INK_SOFT)
		draw_rect(Rect2(cx - 1, inner.position.y + 2, 3, 1), Palette.MUSTARD)
	# 玻璃反光
	draw_rect(Rect2(r.position.x + 2, r.position.y + 1, 5, 1), Palette.GLASS_HL)
	draw_rect(Rect2(r.position.x + 1, r.position.y + 2, 3, 1), Palette.GLASS_HL)
	# 窗格
	var x := r.position.x + 12
	while x < r.end.x - 1:
		draw_rect(Rect2(x, r.position.y, 1, r.size.y), Palette.PAPER)
		x += 12
	# 窗台
	draw_rect(Rect2(r.position.x - 2, r.end.y + 1, r.size.x + 4, 1), Palette.PAPER)
	draw_rect(Rect2(r.position.x - 2, r.end.y + 2, r.size.x + 4, 1), Palette.CREAM_DARK)


func _draw_door(r: Rect2) -> void:
	draw_rect(Rect2(r.position.x - 2, r.position.y - 2, r.size.x + 4, r.size.y + 2), Palette.PAPER)
	draw_rect(Rect2(r.end.x, r.position.y - 2, 2, r.size.y + 2), Palette.CREAM_DARK)
	# 敞開的門口：上暗下亮（看到店裡的地板）
	var rows := int(r.size.y)
	for i in range(rows):
		var t := float(i) / maxf(1.0, rows - 1.0)
		var c := Palette.INK_SOFT.lerp(Palette.WOOD_DARK, clampf(t * 1.6, 0.0, 1.0))
		if t > 0.7:
			c = Palette.HONEY_DARK
		draw_rect(Rect2(r.position.x, r.position.y + i, r.size.x, 1), c)
	# 往內推開的門板
	draw_rect(Rect2(r.position.x, r.position.y, 4, r.size.y - 3), Palette.INDIGO)
	draw_rect(Rect2(r.position.x + 3, r.position.y, 1, r.size.y - 3), Palette.INDIGO_DARK)
	draw_rect(Rect2(r.position.x + 1, r.position.y + 2, 2, 5), Palette.GLASS_DARK)
	# 門口吊燈的光
	draw_rect(Rect2(r.position.x + r.size.x / 2.0 - 1, r.position.y, 2, 2), Palette.MUSTARD)
	PixelArt.ellipse(self, Rect2(r.position.x + 6, r.position.y + 2, r.size.x - 12, 6), Palette.WARM_LIGHT)
	# 門檻
	draw_rect(Rect2(r.position.x - 2, -2, r.size.x + 4, 2), Palette.STONE_LIGHT)


func _draw_sign(r: Rect2) -> void:
	draw_rect(r.grow(1), Palette.WOOD_DARK)
	draw_rect(r, Palette.WOOD)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), Palette.WOOD_LIGHT)
	# 杯子圖示＋ CAFE
	var cx := r.position.x + 3
	var cy := r.position.y + 3
	draw_rect(Rect2(cx, cy, 4, 4), Palette.PAPER)
	draw_rect(Rect2(cx + 4, cy + 1, 1, 2), Palette.PAPER)
	draw_rect(Rect2(cx + 1, cy - 2, 1, 1), Palette.PAPER)
	draw_rect(Rect2(cx + 2, cy - 1, 1, 1), Palette.PAPER)
	PixelFont.draw_text(self, Vector2(cx + 8, r.position.y + 2), "CAFE", Palette.PAPER, Palette.WOOD_DARK)
