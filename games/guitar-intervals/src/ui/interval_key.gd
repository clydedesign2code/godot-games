extends Button
## A real Button with printed legends, a glyph and a selection LED.

const P = preload("res://src/ui/instrument_theme.gd")
var symbol: String = ""
var caption: String = ""
var index_text: String = ""
var glyph_font: Font
var compact := false


func _ready() -> void:
	# Keep the native caption for keyboard/accessibility semantics.
	text = caption
	accessibility_name = caption
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	toggled.connect(func(_pressed: bool) -> void: queue_redraw())


func set_compact(value: bool) -> void:
	if compact != value:
		compact = value
		text = "" if compact else caption
		queue_redraw()


func _draw() -> void:
	var face: Color = P.SCREEN_INK if button_pressed else P.INK
	var secondary: Color = P.SCREEN_MUTED if button_pressed else P.MUTED
	var typeface: Font = glyph_font if glyph_font != null else get_theme_default_font()
	if compact:
		var short_caption := "三全音" if symbol == "♭5" else caption.replace("／", "/")
		var font_size := 12 if size.x >= 64 else 11
		draw_string(typeface, Vector2(0, 21), symbol, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, face)
		draw_string(get_theme_default_font(), Vector2(0, 40), short_caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, face)
		return
	draw_string(typeface, Vector2(12, 23), symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, face)
	draw_string(get_theme_default_font(), Vector2(12, size.y - 9), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, face)
	# Measure the printed glyphs: character count misclassifies compact mMaj7
	# and puts the index over its longer Chinese caption.
	var symbol_width: float = typeface.get_string_size(symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var index_position := Vector2(size.x - 40, size.y - 9) if 12 + symbol_width > size.x - 40 else Vector2(size.x - 32, 20)
	draw_string(typeface, index_position, index_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, secondary)
	if button_pressed:
		draw_circle(Vector2(size.x - 15, size.y - 13), 3, P.ROOT)
