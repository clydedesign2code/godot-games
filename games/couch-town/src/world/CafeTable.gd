@tool
class_name CafeTable
extends Block

## 咖啡廳圓桌。兩位玩家坐在同一桌時，桌上出現兩杯咖啡和熱氣（佔位回饋）。

@export var table_id := ""

var together := false:
	set(value):
		if together == value:
			return
		together = value
		queue_redraw()

var _steam_phase := 0


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not together:
		return
	var phase := int(Time.get_ticks_msec() / 300) % 2
	if phase != _steam_phase:
		_steam_phase = phase
		queue_redraw()


func _draw() -> void:
	super._draw()
	if not together:
		return
	var r := rect()
	for i in range(2):
		var cx := r.position.x + 3.0 if i == 0 else r.end.x - 7.0
		var cy := r.position.y + 2.0
		draw_rect(Rect2(cx - 1, cy + 3, 6, 1), Palette.CREAM_DARK)    # 杯盤
		draw_rect(Rect2(cx, cy, 4, 3), Palette.PAPER)
		draw_rect(Rect2(cx + 1, cy, 2, 1), Palette.WOOD_DARK)          # 咖啡
		draw_rect(Rect2(cx + 4, cy + 1, 1, 1), Palette.PAPER)          # 杯耳
		var sway := 1.0 if (_steam_phase + i) % 2 == 0 else 0.0
		draw_rect(Rect2(cx + 1 + sway, cy - 2, 1, 1), Color(Palette.PAPER, 0.8))
		draw_rect(Rect2(cx + 2 - sway, cy - 3, 1, 1), Color(Palette.PAPER, 0.5))
