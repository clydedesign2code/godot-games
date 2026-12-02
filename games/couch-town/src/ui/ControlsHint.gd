extends CanvasLayer

## 開場在畫面底部顯示操作說明，幾秒後淡出；F1 再叫出來。切換單人／雙人（F2）時也會再出現。
## 用 3×5 像素字型直接畫在 320×180 的像素格上；P1、P2 的字用各自的上衣顏色。

@export var show_seconds := 6.0

@onready var _bar: Control = $Bar

var _time_left := 0.0


func _ready() -> void:
	layer = 50
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	_time_left = show_seconds
	var level := get_parent()
	if level != null and level.has_signal("p2_ai_changed"):
		level.p2_ai_changed.connect(_on_mode_changed)


func _solo() -> bool:
	var level := get_parent()
	return level != null and level.has_method("is_p2_ai") and level.is_p2_ai()


func _on_mode_changed(_on: bool) -> void:
	_time_left = show_seconds
	_bar.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F1:
		_time_left = show_seconds if _time_left <= 0.0 else 0.0


func _process(delta: float) -> void:
	_time_left = maxf(0.0, _time_left - delta)
	_bar.modulate.a = clampf(_time_left, 0.0, 1.0)


func _draw_bar() -> void:
	var view := _bar.get_viewport_rect().size
	var y := view.y - 18.0
	_bar.draw_rect(Rect2(0, y, view.x, 18), Color(Palette.INK, 0.78))
	_bar.draw_rect(Rect2(0, y, view.x, 1), Color(Palette.INK_SOFT, 0.9))
	# 玩法模式可以提供自己的提示（例如房間模式：Q 是揮劍、E 是貼符）
	var director := get_parent().get_parent() if get_parent() != null else null
	if director != null and director.has_method("controls_lines"):
		var lines: Array = director.controls_lines()
		_draw_player_label(Vector2(4, y + 3), 1, lines[0])
		PixelFont.draw_text(_bar, Vector2(4, y + 11), lines[1], Palette.player_colors(2)[0], Palette.INK)
		PixelFont.draw_text(_bar, Vector2(view.x - 4.0 - PixelFont.text_width(lines[2]), y + 3), lines[2], Palette.MUSTARD, Palette.INK)
		return
	_draw_player_label(Vector2(4, y + 3), 1, "WASD  E SIT  HOLD Q CHANGE  SPACE HOLD BREATH")
	if _solo():
		PixelFont.draw_text(_bar, Vector2(4, y + 11), "P2 IS AI   F2 2 PLAYERS", Palette.player_colors(2)[0], Palette.INK)
	else:
		_draw_player_label(Vector2(4, y + 11), 2, "ARROWS  ENTER SIT  HOLD RSHIFT CHANGE  . HOLD BREATH")
	var tip := "INCENSE -> TAOIST"
	PixelFont.draw_text(_bar, Vector2(view.x - 4.0 - PixelFont.text_width(tip), y + 3), tip, Palette.MUSTARD, Palette.INK)
	# 第二行輪流提示：醉拳、驅魔人（字太多放不下兩個）
	var tip2 := "WINE -> DRUNKEN FIST" if not Rules.church or (Time.get_ticks_msec() / 4000) % 2 == 0 else "CHURCH CROSS -> EXORCIST"
	PixelFont.draw_text(_bar, Vector2(view.x - 4.0 - PixelFont.text_width(tip2), y + 11), tip2, Palette.HONEY_LIGHT, Palette.INK)


func _draw_player_label(pos: Vector2, index: int, keys: String) -> void:
	var colors := Palette.player_colors(index)
	PixelFont.draw_text(_bar, pos, "P%d" % index, colors[0], Palette.INK)
	PixelFont.draw_text(_bar, pos + Vector2(PixelFont.ADVANCE * 3, 0), keys, Palette.PAPER, Palette.INK)
