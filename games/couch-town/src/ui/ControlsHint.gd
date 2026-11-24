extends CanvasLayer

## 開場在畫面底部顯示操作說明，幾秒後淡出；F1 再叫出來。
## 用 3×5 像素字型直接畫在 320×180 的像素格上；P1、P2 的字用各自的上衣顏色。

@export var show_seconds := 6.0

@onready var _bar: Control = $Bar

var _time_left := 0.0


func _ready() -> void:
	layer = 50
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	_time_left = show_seconds


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F1:
		_time_left = show_seconds if _time_left <= 0.0 else 0.0


func _process(delta: float) -> void:
	_time_left = maxf(0.0, _time_left - delta)
	_bar.modulate.a = clampf(_time_left, 0.0, 1.0)


func _draw_bar() -> void:
	var view := _bar.get_viewport_rect().size
	var y := view.y - 11.0
	_bar.draw_rect(Rect2(0, y, view.x, 11), Color(Palette.INK, 0.78))
	_bar.draw_rect(Rect2(0, y, view.x, 1), Color(Palette.INK_SOFT, 0.9))
	var ty := y + 3.0
	_draw_player_label(Vector2(4, ty), 1, "WASD  E SIT  Q CHANGE")
	var right := "ARROWS  ENTER SIT  RSHIFT CHANGE"
	var right_x := view.x - 4.0 - PixelFont.text_width("P2 " + right)
	_draw_player_label(Vector2(right_x, ty), 2, right)


func _draw_player_label(pos: Vector2, index: int, keys: String) -> void:
	var colors := Palette.player_colors(index)
	PixelFont.draw_text(_bar, pos, "P%d" % index, colors[0], Palette.INK)
	PixelFont.draw_text(_bar, pos + Vector2(PixelFont.ADVANCE * 3, 0), keys, Palette.PAPER, Palette.INK)
