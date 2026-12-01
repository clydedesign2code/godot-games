@tool
class_name TalismanTable
extends StaticBody2D

## 宮廟前的符咒桌：道士符咒用完了來這裡拿（站在旁邊按互動，直接拿到補滿為止）。
## 桌上最多 MAX_STOCK 張；拿走之後要等冷卻（regen_time 秒）才會生出新的一張，不會一直馬上有。

const MAX_STOCK := 5

@export var regen_time := 20.0
@export var interact_reach := 18.0

var stock := MAX_STOCK
var _regen_left := 0.0


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(14, 4)
	shape.shape = box
	shape.position = Vector2(0, -2)
	add_child(shape)
	if not Engine.is_editor_hint():
		add_to_group("interactables")


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if stock < MAX_STOCK:
		_regen_left -= delta
		if _regen_left <= 0.0:
			stock += 1
			_regen_left = regen_time if stock < MAX_STOCK else 0.0
			queue_redraw()
	queue_redraw()


## 下一張還要幾秒（桌上是滿的就是 0）。
func next_in() -> float:
	return maxf(0.0, _regen_left) if stock < MAX_STOCK else 0.0


func interact_point() -> Vector2:
	return global_position + Vector2(0, 6)


func can_interact(p: Player) -> bool:
	return p.form == Player.Form.TAOIST and p.talismans < Player.TALISMANS and stock > 0


func interact_prompt(_p: Player) -> Array:
	return ["TAKE TALISMANS (%d ON TABLE)" % stock, false]


## 桌上空了：告訴道士下一張還要等多久。
func idle_note(p: Player) -> String:
	if stock == 0 and p.form == Player.Form.TAOIST and p.talismans < Player.TALISMANS:
		return "NEW TALISMAN IN %dS" % int(ceil(next_in()))
	return ""


func interact(p: Player) -> void:
	if not can_interact(p):
		return
	var take := mini(stock, Player.TALISMANS - p.talismans)
	p.talismans += take
	var was_full := stock == MAX_STOCK
	stock -= take
	if was_full or _regen_left <= 0.0:
		_regen_left = regen_time
	queue_redraw()


func _draw() -> void:
	PixelArt.ellipse(self, Rect2(-7, -3, 16, 5), Palette.SHADOW)
	# 小紅供桌
	draw_rect(Rect2(-7, -9, 14, 3), Palette.INK)
	draw_rect(Rect2(-6, -9, 12, 2), Palette.VERMILION)
	draw_rect(Rect2(-6, -6, 2, 6), Palette.VERMILION_DARK)
	draw_rect(Rect2(4, -6, 2, 6), Palette.VERMILION_DARK)
	draw_rect(Rect2(-6, -6, 12, 1), Palette.VERMILION_DARK)
	# 桌上的黃符（剩幾張就畫幾張，疊在一起）
	for i in range(stock):
		var x := -5 + i * 2
		draw_rect(Rect2(x, -13 - (i % 2), 2, 5), Palette.MUSTARD)
		draw_rect(Rect2(x, -12 - (i % 2), 1, 2), Palette.VERMILION)
	# 補充中：一條小進度條
	if not Engine.is_editor_hint() and stock < MAX_STOCK:
		var k := 1.0 - _regen_left / regen_time
		draw_rect(Rect2(-6, -16, 12, 2), Palette.INK)
		draw_rect(Rect2(-6, -16, 12.0 * clampf(k, 0.0, 1.0), 2), Palette.MUSTARD)
