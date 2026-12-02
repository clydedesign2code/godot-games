extends CanvasLayer

## 左上角狀態：真人玩家當道士時，顯示剩下幾張符咒（貼在殭屍額頭可以定住它）與按鍵；
## 當醉拳師傅時，顯示還醉多久（酒退了就變回普通人）、被咬了幾下（三下才感染）與按鍵。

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
		if not p.ai_controlled and p.form == Player.Form.FIGHTER:
			_draw_fighter(p, y)
			y += 14.0
			continue
		if not p.ai_controlled and p.form == Player.Form.EXORCIST:
			_draw_exorcist(p, y)
			y += 14.0
			continue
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


## 驅魔人：剩幾瓶聖水（藍色小瓶）＋按鍵。
func _draw_exorcist(p: Player, y: float) -> void:
	var colors := Palette.player_colors(p.player_index)
	var keys := "Q DAGGER  E HOLY WATER" if p.player_index == 1 else "RSHIFT DAGGER  ENTER HOLY WATER"
	var text_x := 16.0 + Player.HOLY_WATER * 6.0 + 4.0
	var width := text_x + PixelFont.text_width(keys) + 4.0
	_panel.draw_rect(Rect2(2, y - 1, width, 12), Color(Palette.INK, 0.7))
	PixelFont.draw_text(_panel, Vector2(4, y + 2), "P%d" % p.player_index, colors[0], Palette.INK)
	for i in range(Player.HOLY_WATER):
		var x := 16 + i * 6
		var full := i < p.holy_water
		_panel.draw_rect(Rect2(x + 1, y, 2, 2), Palette.STONE_LIGHT if full else Color(Palette.STONE_DARK, 0.5))
		_panel.draw_rect(Rect2(x, y + 2, 4, 7), Palette.GLASS if full else Color(Palette.SLATE_DARK, 0.4))
		if full:
			_panel.draw_rect(Rect2(x, y + 3, 1, 4), Palette.GLASS_HL)
	PixelFont.draw_text(_panel, Vector2(text_x, y + 2), keys, Palette.PAPER, Palette.INK)


func _draw_fighter(p: Player, y: float) -> void:
	var colors := Palette.player_colors(p.player_index)
	var keys := "Q PUNCH" if p.player_index == 1 else "RSHIFT PUNCH"
	var bites := "BITES %d/%d" % [p.bites, Player.FIGHTER_BITES]
	var bar_w := 30.0
	var bites_x := 16.0 + bar_w + 5.0
	var keys_x := bites_x + PixelFont.text_width(bites) + 6.0
	var width := keys_x + PixelFont.text_width(keys) + 4.0
	_panel.draw_rect(Rect2(2, y - 1, width, 12), Color(Palette.INK, 0.7))
	PixelFont.draw_text(_panel, Vector2(4, y + 2), "P%d" % p.player_index, colors[0], Palette.INK)
	# 還醉多久：琥珀色的酒量條，快退了會閃
	var k := clampf(p.drunk_left() / Player.DRUNK_TIME, 0.0, 1.0)
	_panel.draw_rect(Rect2(16, y + 2, bar_w, 5), Palette.INK)
	var blink := p.drunk_left() < 8.0 and (Time.get_ticks_msec() / 250) % 2 == 0
	_panel.draw_rect(Rect2(17, y + 3, (bar_w - 2.0) * k, 3), Palette.CORAL if blink else Palette.HONEY)
	PixelFont.draw_text(_panel, Vector2(bites_x, y + 2), bites, Palette.CORAL if p.bites > 0 else Palette.PAPER, Palette.INK)
	PixelFont.draw_text(_panel, Vector2(keys_x, y + 2), keys, Palette.PAPER, Palette.INK)
