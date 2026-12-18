extends Control
## A thin picture of the whole neck above a zoomed board.
## It marks the frets the board shows and where the current grip sits; a tap moves the board there.

signal fret_picked(fret: int)

const Theory = preload("res://src/theory/fretboard_theory.gd")
const P = preload("res://src/ui/instrument_theme.gd")
const LEFT := 30.0 # Room for open strings before the nut.
const RIGHT := 8.0
const NECK_TOP := 20.0
const NECK_HEIGHT := 34.0

var first_fret := 1
var last_fret := Theory.LAST_FRET
var dots: Dictionary = {} # Vector2i -> Color


func _ready() -> void:
	custom_minimum_size = Vector2(200, 60)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "整條琴頸。點一下，把下方指板移到那幾品。"
	accessibility_name = "整條琴頸總覽"
	resized.connect(queue_redraw)


func show_window(first: int, last: int, grip: Dictionary) -> void:
	first_fret = first
	last_fret = last
	dots = grip.duplicate()
	queue_redraw()


func fret_width() -> float:
	return (size.x - LEFT - RIGHT) / Theory.LAST_FRET


func fret_at(x: float) -> int:
	return clampi(floori((x - LEFT) / fret_width()) + 1, 1, Theory.LAST_FRET)


## Centre of a fret on the strip, for tests and callers that point at it.
func fret_center(fret: int) -> Vector2:
	return Vector2(LEFT + (fret - 0.5) * fret_width(), NECK_TOP + NECK_HEIGHT * 0.5)


func _gui_input(event: InputEvent) -> void:
	var pressed: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	var dragged: bool = event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT
	if pressed or dragged:
		fret_picked.emit(fret_at(event.position.x))
		accept_event()


func _string_y(row: int) -> float:
	return NECK_TOP + 4.0 + row * (NECK_HEIGHT - 8.0) / 5.0


func _draw() -> void:
	var width := fret_width()
	if width <= 0:
		return
	var font := get_theme_font("font")
	var neck := Rect2(LEFT, NECK_TOP, width * Theory.LAST_FRET, NECK_HEIGHT)
	draw_rect(neck, Color("253027"))
	for fret in range(1, Theory.LAST_FRET + 1):
		var x := LEFT + fret * width
		draw_line(Vector2(x, NECK_TOP), Vector2(x, neck.end.y), P.SCREEN_GRID, 1.0, true)
		if fret in [3, 5, 7, 9, 12, 15]:
			var shown := fret >= first_fret and fret <= last_fret
			var caption := str(fret)
			var caption_width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(font, Vector2(x - width * 0.5 - caption_width * 0.5, NECK_TOP - 6), caption,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 12, P.SCREEN_INK if shown else P.SCREEN_MUTED)
	for row in range(6):
		var y := _string_y(row)
		draw_line(Vector2(LEFT, y), Vector2(neck.end.x, y), Color("637366"), 1.0, true)
	draw_line(Vector2(LEFT, NECK_TOP - 2), Vector2(LEFT, neck.end.y + 2), P.SCREEN_INK, 3.0, true)
	# Dim the frets the board is not showing.
	var window_left := 4.0 if first_fret == 1 else LEFT + (first_fret - 1) * width
	var window := Rect2(window_left, NECK_TOP - 3, LEFT + last_fret * width - window_left, NECK_HEIGHT + 6)
	var shade := Color(P.SCREEN, 0.62)
	if window.position.x > LEFT:
		draw_rect(Rect2(LEFT, NECK_TOP, window.position.x - LEFT, NECK_HEIGHT), shade)
	if window.end.x < neck.end.x:
		draw_rect(Rect2(window.end.x, NECK_TOP, neck.end.x - window.end.x, NECK_HEIGHT), shade)
	for position: Vector2i in dots:
		var x := LEFT - 13.0 if position.y == 0 else LEFT + (position.y - 0.5) * width
		draw_circle(Vector2(x, _string_y(position.x)), 3.6, dots[position], true, -1, true)
	draw_rect(window, Color(1, 1, 1, 0.07))
	draw_rect(window, P.SCREEN_INK, false, 2.0)
