@tool
class_name WineJar
extends StaticBody2D

## 咖啡廳櫃台旁邊的大酒甕：普通人站在旁邊按互動，仰頭灌一口就變成醉拳師傅（醉 Player.DRUNK_TIME 秒）。
## 醉拳打得退、打得倒殭屍，但殺不死（只有道士的桃木劍能砍倒封進棺材）。
## 酒有限（用戶：酒缸裡的酒也要限定數量）：旁邊的托盤上最多 MAX_STOCK 碗，大家共用；
## 喝掉一碗要等 regen_time 秒才再倒滿一碗（跟宮廟符咒桌一樣有冷卻）。
## 原點在甕底中央。

const MAX_STOCK := 3

@export var regen_time := 30.0
@export var interact_reach := 18.0

var stock := MAX_STOCK
var _regen_left := 0.0
var _slosh := 0.0


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(26, 4)
	shape.shape = box
	shape.position = Vector2(6, -2)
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
	if _slosh > 0.0:
		_slosh = maxf(0.0, _slosh - delta)
		queue_redraw()


## 下一碗還要幾秒（托盤是滿的就是 0）。
func next_in() -> float:
	return maxf(0.0, _regen_left) if stock < MAX_STOCK else 0.0


## 這個人能不能喝（不管還有沒有酒）；用來決定要不要告訴他「酒喝完了」。
func can_drink_here(p: Player) -> bool:
	return p.form == Player.Form.HUMAN and not p.ai_controlled and not p.is_sitting() \
		and p.dragging == null and not p.is_transforming()


func interact_point() -> Vector2:
	return global_position + Vector2(0, 7)


func can_interact(p: Player) -> bool:
	return stock > 0 and can_drink_here(p)


func interact_prompt(_p: Player) -> Array:
	return ["DRINK: DRUNKEN FIST (%d LEFT)" % stock, false]


## 酒喝光了：告訴想喝的人還要等多久。
func idle_note(p: Player) -> String:
	if stock == 0 and can_drink_here(p):
		return "WINE ALL GONE: MORE IN %dS" % int(ceil(next_in()))
	return ""


func interact(p: Player) -> void:
	if not can_interact(p):
		return
	p.start_drinking()
	var was_full := stock == MAX_STOCK
	stock -= 1
	if was_full or _regen_left <= 0.0:
		_regen_left = regen_time
	_slosh = 0.6
	queue_redraw()


func _draw() -> void:
	PixelArt.ellipse(self, Rect2(-7, -3, 15, 5), Palette.SHADOW)
	# 甕身：深褐釉陶，肚子圓、口小
	var lid := -1.0 if _slosh > 0.0 and int(_slosh * 20.0) % 2 == 0 else 0.0
	PixelArt.ellipse(self, Rect2(-7, -14, 14, 14), Palette.INK)
	PixelArt.ellipse(self, Rect2(-6, -13, 12, 12), Palette.WOOD_DARK)
	PixelArt.ellipse(self, Rect2(-6, -13, 8, 9), Palette.TERRACOTTA_DARK)
	draw_rect(Rect2(-4, -11, 2, 3), Palette.TERRACOTTA)
	draw_rect(Rect2(-4, -11, 1, 1), Palette.TERRACOTTA_LIGHT)
	# 甕口與封口：紅布蓋著、綁一圈繩
	draw_rect(Rect2(-4, -16 + lid, 8, 3), Palette.INK)
	draw_rect(Rect2(-3, -16 + lid, 6, 2), Palette.VERMILION)
	draw_rect(Rect2(-3, -16 + lid, 3, 1), Palette.VERMILION_LIGHT)
	draw_rect(Rect2(-4, -14 + lid, 8, 1), Palette.HONEY_DARK)
	# 正面貼一張菱形紅紙（斗方）
	draw_rect(Rect2(-1, -10, 3, 1), Palette.VERMILION)
	draw_rect(Rect2(-2, -9, 5, 2), Palette.VERMILION)
	draw_rect(Rect2(-1, -7, 3, 1), Palette.VERMILION)
	draw_rect(Rect2(0, -9, 1, 2), Palette.INK)
	# 旁邊掛一支竹勺
	draw_rect(Rect2(5, -12, 1, 7), Palette.HONEY)
	draw_rect(Rect2(5, -6, 3, 2), Palette.HONEY_DARK)
	# 右邊的小木托盤：剩幾碗就擺幾碗（白瓷碗、琥珀色的酒）
	draw_rect(Rect2(8, -4, 15, 4), Palette.INK)
	draw_rect(Rect2(9, -4, 13, 2), Palette.WOOD_LIGHT)
	draw_rect(Rect2(9, -2, 13, 1), Palette.WOOD_DARK)
	for i in range(MAX_STOCK):
		var bx := 9 + i * 4
		if i < stock:
			draw_rect(Rect2(bx, -7, 5, 3), Palette.INK)
			draw_rect(Rect2(bx + 1, -7, 3, 2), Palette.PAPER)
			draw_rect(Rect2(bx + 1, -7, 3, 1), Palette.HONEY)
		else:
			draw_rect(Rect2(bx + 1, -5, 3, 1), Color(Palette.WOOD_DARK, 0.6))
	# 倒酒中：托盤上方一條小進度條
	if not Engine.is_editor_hint() and stock < MAX_STOCK:
		var k := 1.0 - _regen_left / regen_time
		draw_rect(Rect2(9, -11, 13, 2), Palette.INK)
		draw_rect(Rect2(9, -11, 13.0 * clampf(k, 0.0, 1.0), 2), Palette.HONEY)
	if _slosh > 0.0:
		# 灑出來的酒花
		var k := 1.0 - _slosh / 0.6
		draw_rect(Rect2(-2 + k * 3, -18 - k * 4, 1, 1), Color(Palette.HONEY_LIGHT, 1.0 - k))
		draw_rect(Rect2(2 - k * 2, -19 - k * 3, 1, 1), Color(Palette.HONEY_LIGHT, 1.0 - k))
