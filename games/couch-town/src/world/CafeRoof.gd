@tool
class_name CafeRoof
extends Node2D

## 咖啡廳屋頂。平常蓋住室內；有任何玩家走進室內就淡出（正面牆 CafeFacade 跟著淡出），
## 這樣同一張地圖裡，一人在店裡、一人在街上，鏡頭也能同時看到兩人。
## 建築投影畫在不會淡出的子節點上。

## 屋頂覆蓋範圍（本節點座標）。
@export var roof_rect := Rect2(-4, -12, 168, 98):
	set(value):
		roof_rect = value
		queue_redraw()
## 「在室內」的判定範圍（本節點座標）。
@export var interior_rect := Rect2(8, 16, 144, 92)
## 建築底邊（本節點座標的 y），用來畫投影。
@export var base_y := 120.0
@export var fade_speed := 8.0

var opacity := 1.0
var _shadow: Node2D


func _ready() -> void:
	z_index = 20
	_shadow = Node2D.new()
	_shadow.name = "Shadow"
	_shadow.z_as_relative = false
	_shadow.z_index = -5
	_shadow.draw.connect(_draw_shadow)
	add_child(_shadow, false, Node.INTERNAL_MODE_FRONT)


func any_player_inside() -> bool:
	if Engine.is_editor_hint() or not is_inside_tree():
		return false
	for node in get_tree().get_nodes_in_group("players"):
		var p := node as Node2D
		if p != null and interior_rect.has_point(to_local(p.global_position)):
			return true
	return false


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var target := 0.0 if any_player_inside() else 1.0
	var next := move_toward(opacity, target, fade_speed * delta)
	if not is_equal_approx(next, opacity):
		opacity = next
		# 只讓自己淡出（self_modulate 不影響投影子節點）
		self_modulate.a = opacity


func _draw_shadow() -> void:
	var r := roof_rect
	var right := r.end.x
	_shadow.draw_colored_polygon(PackedVector2Array([
		Vector2(right - 4, base_y), Vector2(right + 8, base_y - 5),
		Vector2(right + 8, r.position.y + 22), Vector2(right - 4, r.position.y + 14)]), Palette.SHADOW_SOFT)


func _draw() -> void:
	var r := roof_rect
	# 後坡與屋脊
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 8), Palette.TEAL_DARK)
	draw_rect(Rect2(r.position.x, r.position.y + 8, r.size.x, 1), Palette.TEAL_LIGHT)
	draw_rect(Rect2(r.position.x, r.position.y + 9, r.size.x, 1), Palette.TEAL)
	# 正面坡：魚鱗瓦（每片底緣圓角），錯縫
	var y := r.position.y + 10
	var row := 0
	while y < r.end.y - 4:
		var h := mini(6, int(r.end.y - 4 - y))
		draw_rect(Rect2(r.position.x, y, r.size.x, h), Palette.TEAL)
		draw_rect(Rect2(r.position.x, y, r.size.x, 1), Palette.TEAL_LIGHT)
		var x := r.position.x + (4 if row % 2 == 1 else 0)
		var k := 0
		while x < r.end.x:
			var v := PixelArt.hash2(k, row, 21)
			if v < 40:
				draw_rect(Rect2(x + 1, y + 1, 6, h - 2), Palette.TEAL_LIGHT.lerp(Palette.TEAL, 0.5))
			elif v > 230:
				draw_rect(Rect2(x + 1, y + 1, 6, h - 2), Palette.TEAL_DARK.lerp(Palette.TEAL, 0.5))
			k += 1
			draw_rect(Rect2(x, y + h - 1, 1, 1), Palette.TEAL_DARK)
			draw_rect(Rect2(x + 7, y + h - 1, 1, 1), Palette.TEAL_DARK)
			draw_rect(Rect2(x + 1, y + 1, 1, 1), Palette.TEAL_LIGHT)
			x += 8
		y += 6
		row += 1
	draw_rect(Rect2(r.position.x, r.position.y + 8, 1, r.size.y - 8), Palette.TEAL_LIGHT)
	draw_rect(Rect2(r.end.x - 2, r.position.y, 2, r.size.y), Palette.TEAL_DARK)
	# 天窗與排氣管
	var sky := Rect2(r.position.x + 30, r.position.y + 22, 18, 10)
	draw_rect(sky.grow(1), Palette.PAPER)
	draw_rect(sky, Palette.GLASS)
	draw_rect(Rect2(sky.position.x, sky.end.y - 3, sky.size.x, 3), Palette.GLASS_DARK)
	draw_rect(Rect2(sky.position.x + 2, sky.position.y + 1, 4, 1), Palette.GLASS_HL)
	draw_rect(Rect2(sky.position.x + sky.size.x / 2.0, sky.position.y, 1, sky.size.y), Palette.PAPER)
	var vent := Rect2(r.end.x - 34, r.position.y - 4, 6, 12)
	draw_rect(vent, Palette.STONE)
	draw_rect(Rect2(vent.end.x - 2, vent.position.y, 2, vent.size.y), Palette.STONE_DARK)
	draw_rect(Rect2(vent.position.x - 1, vent.position.y, vent.size.x + 2, 2), Palette.STONE_DARK)
	# 屋簷
	draw_rect(Rect2(r.position.x, r.end.y - 4, r.size.x, 4), Palette.TEAL_DARK)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Palette.INK_SOFT)
