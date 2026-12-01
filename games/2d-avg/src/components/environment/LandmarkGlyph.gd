@tool
class_name LandmarkGlyph
extends Node2D

## 「回望才看懂」的佔位地標：沿折線散落鏽斑。
## 近看（鏡頭 zoom 1）只是間距很大的零碎色塊；俯瞰（約 0.38）才連成形狀。
## 形狀與故事意義為佔位，待用戶決定。

@export var strokes: Array[PackedVector2Array] = []:
	set(value):
		strokes = value
		queue_redraw()
@export var spacing: float = 150.0:
	set(value):
		spacing = maxf(value, 20.0)
		queue_redraw()
@export var patch_size: Vector2 = Vector2(46, 30):
	set(value):
		patch_size = value
		queue_redraw()
@export var color: Color = Color(0.62, 0.36, 0.25, 0.75):
	set(value):
		color = value
		queue_redraw()
@export var seed_value: int = 3:
	set(value):
		seed_value = value
		queue_redraw()
## 干擾鏽斑：近看時把線條打散成雜訊；密度低於線條，俯瞰時線條仍浮現。
@export var noise_rect: Rect2 = Rect2():
	set(value):
		noise_rect = value
		queue_redraw()
@export var noise_count: int = 0:
	set(value):
		noise_count = value
		queue_redraw()


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for stroke in strokes:
		for i in range(stroke.size() - 1):
			var a: Vector2 = stroke[i]
			var b: Vector2 = stroke[i + 1]
			var length := a.distance_to(b)
			var steps := maxi(1, int(length / spacing))
			for s in range(steps + 1):
				var p := a.lerp(b, float(s) / steps)
				p += Vector2(rng.randf_range(-10, 10), rng.randf_range(-10, 10))
				var w := patch_size.x * rng.randf_range(0.7, 1.2)
				var h := patch_size.y * rng.randf_range(0.7, 1.2)
				draw_rect(Rect2(p - Vector2(w, h) * 0.5, Vector2(w, h)), color)
	for _n in range(noise_count):
		var q := noise_rect.position + Vector2(rng.randf() * noise_rect.size.x, rng.randf() * noise_rect.size.y)
		var nw := patch_size.x * rng.randf_range(0.5, 1.1)
		var nh := patch_size.y * rng.randf_range(0.5, 1.1)
		draw_rect(Rect2(q - Vector2(nw, nh) * 0.5, Vector2(nw, nh)), color)


## 測試用：回傳所有鏽斑中心點數量
func patch_count() -> int:
	var n := 0
	for stroke in strokes:
		for i in range(stroke.size() - 1):
			n += maxi(1, int(stroke[i].distance_to(stroke[i + 1]) / spacing)) + 1
	return n
