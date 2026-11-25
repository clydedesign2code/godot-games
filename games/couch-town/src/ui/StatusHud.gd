extends CanvasLayer

## 左上角狀態：真人玩家當道士時，顯示剩下幾張符咒（貼在殭屍額頭可以定住它）與按鍵。

@onready var _panel: Control = $Panel


func _ready() -> void:
	layer = 49
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_draw_panel)


func _process(_delta: float) -> void:
	_panel.queue_redraw()


func _draw_panel() -> void:
	var level := get_parent()
	if level == null or not level.has_method("players"):
		return
	var y := 3.0
	for p: Player in level.players():
		if p.ai_controlled or p.form != Player.Form.TAOIST:
			continue
		var colors := Palette.player_colors(p.player_index)
		var keys := "Q SWORD  E SEAL" if p.player_index == 1 else "RSHIFT SWORD  ENTER SEAL"
		var text_x := 16.0 + Player.TALISMANS * 6.0 + 4.0
		var width := text_x + PixelFont.text_width(keys) + 4.0
		_panel.draw_rect(Rect2(2, y - 1, width, 12), Color(Palette.INK, 0.7))
		PixelFont.draw_text(_panel, Vector2(4, y + 2), "P%d" % p.player_index, colors[0], Palette.INK)
		for i in range(Player.TALISMANS):
			var x := 16 + i * 6
			if i < p.talismans:
				_panel.draw_rect(Rect2(x, y, 4, 9), Palette.MUSTARD)
				_panel.draw_rect(Rect2(x + 1, y + 2, 2, 1), Palette.VERMILION)
				_panel.draw_rect(Rect2(x + 1, y + 4, 1, 3), Palette.VERMILION)
			else:
				_panel.draw_rect(Rect2(x, y, 4, 9), Color(Palette.MUSTARD_DARK, 0.4))
		PixelFont.draw_text(_panel, Vector2(text_x, y + 2), keys, Palette.PAPER, Palette.INK)
		y += 14.0
