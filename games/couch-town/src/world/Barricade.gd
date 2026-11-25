class_name Barricade
extends StaticBody2D

## 房間之間的木柵欄（一段 10px 深）。很多段疊成一整排，每段各自 y-sort，人物前後關係才對。
## 打開時冒一團煙消失。

const SEG := 10.0

var _open_t := -1.0


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(8, SEG)
	shape.shape = box
	shape.position = Vector2(0, -SEG / 2.0)
	add_child(shape)


func open() -> void:
	if _open_t >= 0.0:
		return
	_open_t = 0.0
	for c in get_children():
		if c is CollisionShape2D:
			(c as CollisionShape2D).set_deferred("disabled", true)
	set_process(true)


func _process(delta: float) -> void:
	if _open_t < 0.0:
		return
	_open_t += delta
	queue_redraw()
	if _open_t > 0.5:
		queue_free()


func _draw() -> void:
	if _open_t >= 0.0:
		var k := _open_t / 0.5
		PixelArt.ellipse(self, Rect2(-6 - k * 4, -14 - k * 4, 12 + k * 8, 12 + k * 8), Color(Palette.PAPER, 1.0 - k))
		return
	# 斜撐的木板＋橫木（暗木輪廓）
	draw_rect(Rect2(-4, -13, 8, 13), Palette.WOOD_DARK)
	draw_rect(Rect2(-3, -12, 6, 3), Palette.WOOD_LIGHT)
	draw_rect(Rect2(-3, -7, 6, 2), Palette.WOOD)
	draw_rect(Rect2(-1, -13, 2, 13), Palette.WOOD)
	draw_rect(Rect2(-4, -1, 8, 1), Palette.INK_SOFT)
	draw_rect(Rect2(-1, -11, 3, 4), Palette.MUSTARD)
	draw_rect(Rect2(0, -10, 1, 2), Palette.VERMILION)
