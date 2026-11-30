extends Control
## Fretboard rendering and hit testing only; the trainer owns question state.

signal note_pressed(position: Vector2i)
signal root_requested(position: Vector2i)

const Theory = preload("res://src/theory/fretboard_theory.gd")
const P = preload("res://src/ui/instrument_theme.gd")
const INK := P.SCREEN_INK
const MUTED := P.SCREEN_MUTED
const MINT := P.ROOT
const GOLD := P.TARGET
const BLUE := P.FIFTH
const RED := P.ERROR
const FEEDBACK_FILL := Color("ffdbca")
const FEEDBACK_SIZE := 15
const FEEDBACK_WRAP := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE

var root := Vector2i(4, 3)
var nearby: bool = true
var show_notes: bool = false
var selecting_root: bool = false
var conceal_answers: bool = false
var markers: Dictionary = {}
var hovered := Vector2i(-1, -1)
var sounding: Array[Vector2i] = []
var named_positions: Array[Vector2i] = [] # Keep labels after the sound ends.
var note_labels: Dictionary = {} # Primary label for each selected or revealed position.
var finger_labels: Dictionary[Vector2i, String] = {}
var secondary_labels: Dictionary = {} # Optional second line inside the same circle.
var active_rows: Array[int] = [] # Strings in the displayed chord or exercise.
var audition_all_rows := false
var listening_target := Vector2i(-1, -1)
var read_quiz: bool = false
var quiz_target := Vector2i(-1, -1)
const RIGHT_MARGIN := 8.0
const MIN_FRET_WIDTH := 50.0
var feedback_position := Vector2i(-1, -1)
var feedback_message := ""
var feedback_style := P.panel(FEEDBACK_FILL, P.ROOT, 5, 0)
var last_focused_fret := 0 # Zero shows the complete neck.
var single_bank_height := 300.0


func _ready() -> void:
	single_bank_height = maxf(single_bank_height, custom_minimum_size.y)
	custom_minimum_size.x = 250
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_exited.connect(func() -> void:
		hovered = Vector2i(-1, -1)
		tooltip_text = ""
		queue_redraw()
	)
	resized.connect(_update_layout)
	_update_layout()


func set_position_feedback(position: Vector2i, message: String) -> void:
	if feedback_position == position and feedback_message == message:
		return
	feedback_position = position
	feedback_message = message
	set_notify_transform(not message.is_empty())
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and not feedback_message.is_empty():
		queue_redraw()


func focus_voicing(positions: Array) -> void:
	var last := 0
	if not positions.is_empty():
		last = 5
		for position: Vector2i in positions:
			last = maxi(last, position.y)
	if last != last_focused_fret:
		last_focused_fret = last
		_update_layout()


func _last_fret() -> int:
	return last_focused_fret if last_focused_fret > 0 else Theory.LAST_FRET


func _nut_x() -> float:
	return clampf(size.x * 0.17, 62.0, 138.0)


func _bank_count() -> int:
	var capacity := maxi(1, floori((size.x - _nut_x() - RIGHT_MARGIN) / MIN_FRET_WIDTH))
	return ceili(float(_last_fret()) / capacity)


func _column_count() -> int:
	return ceili(float(_last_fret()) / _bank_count())


func _update_layout() -> void:
	hovered = Vector2i(-1, -1)
	tooltip_text = ""
	var banks := _bank_count()
	custom_minimum_size.y = 270.0 * banks if banks > 1 else single_bank_height
	queue_redraw()


func cell_center(position: Vector2i) -> Vector2:
	if position.y > _last_fret():
		return Vector2(-100, -100)
	var y := 46.0 + position.x * _row_height()
	if position.y == 0:
		return Vector2(maxf(22.0, _nut_x() * (0.28 + position.x * 0.058)), y)
	var index := position.y - 1
	var columns := _column_count()
	var bank := floori(float(index) / columns)
	return Vector2(_nut_x() + (index % columns + 0.5) * _column_width(), bank * _bank_height() + y)


func _column_width() -> float:
	return (size.x - _nut_x() - RIGHT_MARGIN) / _column_count()


func _bank_height() -> float:
	return size.y / _bank_count()


func _row_height() -> float:
	return (_bank_height() - 78.0) / 5.0


func _position_at(point: Vector2) -> Vector2i:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return Vector2i(-1, -1)
	var bank := floori(point.y / _bank_height())
	var fret := 0
	if point.x >= _nut_x():
		var column := floori((point.x - _nut_x()) / _column_width())
		fret = bank * _column_count() + column + 1
		if column >= _column_count() or fret > _last_fret():
			return Vector2i(-1, -1)
	elif bank > 0:
		return Vector2i(-1, -1)
	var row := roundi((point.y - bank * _bank_height() - 46.0) / _row_height())
	var position := Vector2i(row, fret)
	if Theory.is_position_valid(position) and absf(cell_center(position).y - point.y) <= _row_height() * 0.5:
		return position
	return Vector2i(-1, -1)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hovered = _position_at(event.position)
		tooltip_text = ""
		if Theory.is_position_valid(hovered):
			tooltip_text = "%d 弦 · 空弦" % (hovered.x + 1) if hovered.y == 0 else "%d 弦 · 第 %d 品" % [hovered.x + 1, hovered.y]
			if not active_rows.is_empty() and not active_rows.has(hovered.x):
				tooltip_text += " · 弦組外，可試聽" if audition_all_rows else " · 此弦組範圍外"
			elif not active_rows.is_empty() and not conceal_answers:
				tooltip_text += " · " + str(note_labels.get(hovered, Theory.pitch_class_name(hovered)))
				if secondary_labels.has(hovered):
					tooltip_text += " · " + str(secondary_labels[hovered])
			elif not conceal_answers:
				tooltip_text += " · %s\n%s" % [Theory.pitch_class_name(hovered), Theory.movement(root, hovered)]
		queue_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var position: Vector2i = _position_at(event.position)
		if Theory.is_position_valid(position):
			if event.double_click and not read_quiz:
				root_requested.emit(position)
			else:
				note_pressed.emit(position)
			accept_event()


func _text(at: Vector2, value: String, color: Color, font_size: int = 15, centered: bool = false) -> void:
	var font: Font = get_theme_font("font")
	var offset: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2.0 if centered else 0.0
	draw_string(font, at - Vector2(offset, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw() -> void:
	if _row_height() <= 0 or _column_width() <= 0:
		return
	var columns := _column_count()
	for bank in range(_bank_count()):
		var first := bank * columns + 1
		_draw_bank(first, mini(first + columns - 1, _last_fret()))
	_draw_notes()
	_draw_finger_labels()
	_draw_position_feedback()


func _draw_bank(first: int, last: int) -> void:
	var cw: float = _column_width()
	var top: float = cell_center(Vector2i(0, first)).y
	var bottom: float = cell_center(Vector2i(5, first)).y
	var right := _nut_x() + cw * (last - first + 1)
	for fret in range(first, last + 1):
		var x: float = cell_center(Vector2i(0, fret)).x
		var active: bool = not nearby or absi(fret - root.y) <= Theory.LOCAL_RADIUS
		if active:
			draw_rect(Rect2(x - cw * 0.5, top - 18, cw, bottom - top + 36), Color("253027"))
		_text(Vector2(x, top - 26), "第 %d 品" % fret, INK if active else MUTED, 13, true)
		draw_line(Vector2(x + cw * 0.5, top - 18), Vector2(x + cw * 0.5, bottom + 18), P.SCREEN_GRID, 1.0, true)
		if fret in [3, 5, 7, 9, 12, 15]:
			draw_circle(Vector2(x, bottom + 25), 2.5, MUTED)
			if fret == 12:
				draw_circle(Vector2(x + 9, bottom + 25), 2.5, MUTED)
	for string_index in range(6):
		var y: float = cell_center(Vector2i(string_index, first)).y
		var active_string := active_rows.is_empty() or active_rows.has(string_index)
		if first > 1:
			_text(Vector2(_nut_x() - 24.0, y + 5), "%d  %s" % [string_index + 1, Theory.STRING_NAMES[string_index]], INK if active_string else MUTED, 14, true)
		draw_line(Vector2(_nut_x(), y), Vector2(right, y), Color("637366") if active_string else P.SCREEN_GRID, 1.0 + string_index * 0.22, true)
	if first == 1:
		_draw_headstock(top, bottom)


func _draw_headstock(top: float, bottom: float) -> void:
	var nut := _nut_x()
	var wood := Color("967852")
	var chrome := Color("d2d6cc")
	# Six inline tuners follow the swept edge; each remains on its string's hit row.
	var outline := PackedVector2Array([
		Vector2(nut, top - 13), Vector2(nut * 0.85, top - 13),
		Vector2(nut * 0.72, top - 17), Vector2(nut * 0.55, top - 23),
		Vector2(nut * 0.28, top - 23), Vector2(nut * 0.17, top - 17),
		Vector2(nut * 0.13, top - 6), Vector2(nut * 0.39, bottom + 7),
		Vector2(nut * 0.46, bottom + 18), Vector2(nut * 0.57, bottom + 21),
		Vector2(nut * 0.66, bottom + 18), Vector2(nut * 0.76, bottom + 12),
		Vector2(nut * 0.86, bottom + 11), Vector2(nut, bottom + 11)
	])
	draw_colored_polygon(outline, wood)
	outline.append(outline[0])
	draw_polyline(outline, Color("c1a27c"), 1.5, true)
	for row in range(6):
		var post := cell_center(Vector2i(row, 0))
		var key_x := maxf(6.0, post.x - nut * 0.25)
		var key := Vector2(key_x, post.y)
		draw_line(key, post, chrome, 3.0, true)
		draw_line(key - Vector2(0, 5), key + Vector2(0, 5), chrome, 6.0, true)
		draw_line(post, Vector2(nut, post.y), Color("e3d6bf"), 1.1 + row * 0.2, true)
		draw_circle(post, 13.5, chrome, true, -1, true)
		draw_circle(post, 12, Color("343b36"), true, -1, true)
		_text(post + Vector2(0, 4), "%d %s" % [row + 1, Theory.STRING_NAMES[row]], INK, 11, true)
	_text(Vector2(nut * 0.5, top - 28), "空弦", MUTED, 12, true)
	draw_line(Vector2(nut, top - 18), Vector2(nut, bottom + 18), INK, 4.0, true)


func _draw_notes() -> void:
	for string_index in range(6):
		var active_string := active_rows.is_empty() or active_rows.has(string_index)
		if not active_string and not audition_all_rows:
			continue
		for fret in range(_last_fret() + 1):
			var position := Vector2i(string_index, fret)
			var center: Vector2 = cell_center(position)
			if fret > 0 and show_notes and not conceal_answers and Theory.in_scope(root, position, nearby):
				if selecting_root:
					draw_circle(center, 14, Color("344538"))
				_text(center + Vector2(0, 5), Theory.pitch_class_name(position), INK if selecting_root else MUTED, 14 if selecting_root else 12, true)
			if position == hovered:
				draw_circle(center, 21, Color(1, 1, 1, 0.10))
			if markers.has(position):
				var marker: Dictionary = markers[position]
				draw_circle(center, 16, marker.color)
				if not named_positions.has(position):
					_text(center + Vector2(0, 5), marker.text, P.SCREEN, 14, true)
	if read_quiz:
		if Theory.is_position_valid(quiz_target) and not markers.has(quiz_target):
			var target_center := cell_center(quiz_target)
			draw_circle(target_center, 21, Color(MINT, 0.18))
			draw_circle(target_center, 16, MINT)
	else:
		var root_center: Vector2 = cell_center(root)
		draw_circle(root_center, 21, Color(MINT, 0.18))
		draw_circle(root_center, 16, MINT)
		if not named_positions.has(root):
			_text(root_center + Vector2(0, 5), "R", P.SCREEN, 15, true)
	for position in named_positions:
		var center := cell_center(position)
		var fill: Color = P.SCREEN_GRID
		var colored: bool = false
		if markers.has(position):
			fill = markers[position].color
			colored = true
		elif position == (quiz_target if read_quiz else root):
			fill = MINT
			colored = true
		draw_circle(center, 18, fill)
		var label: String = note_labels.get(position, Theory.pitch_class_name(position))
		var ink := P.SCREEN if colored else INK
		var secondary: String = secondary_labels.get(position, "")
		if not secondary.is_empty():
			_text(center + Vector2(0, -1), label, ink, 13 if label.length() <= 2 else 12, true)
			_text(center + Vector2(0, 12), secondary, ink, 12 if secondary.length() < 4 else 11, true)
		else:
			_text(center + Vector2(0, 4.5), label, ink, 12 if label.length() > 2 else 14, true)
	if Theory.is_position_valid(listening_target):
		draw_arc(cell_center(listening_target), 20, 0, TAU, 48, GOLD, 1.5, true)
	for position in sounding:
		draw_arc(cell_center(position), 23, 0, TAU, 48, INK, 2.0, true)


func _draw_finger_labels() -> void:
	var font := get_theme_font("font")
	for position: Vector2i in finger_labels:
		var center := cell_center(position)
		var caption := finger_labels[position]
		var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 8
		var badge := Rect2(center + Vector2(24, -10), Vector2(width, 20))
		# Each string has one grip note. Leave room for a second, auditioned note.
		var prefer_left := badge.end.x > size.x - RIGHT_MARGIN
		for other in named_positions:
			if other == position or other.x != position.x:
				continue
			var other_center := cell_center(other)
			if badge.grow(19).has_point(other_center):
				prefer_left = true
		if prefer_left:
			badge.position.x = center.x - 24 - width
		# A tapped neighbouring fret can occupy the last free side on a narrow bank.
		for other in named_positions:
			if other != position and other.x == position.x and badge.grow(19).has_point(cell_center(other)):
				badge.position.y = center.y - 34
		badge.position.x = clampf(badge.position.x, 1, size.x - width - 1)
		draw_rect(badge, P.SCREEN)
		_text(badge.position + Vector2(4, 15), caption, INK, 13)


func _feedback_rect() -> Rect2:
	if feedback_message.is_empty() or not Theory.is_position_valid(feedback_position):
		return Rect2()
	var center := cell_center(feedback_position)
	var visible_area := Rect2(Vector2.ZERO, size).intersection(get_global_transform_with_canvas().affine_inverse() * get_viewport_rect())
	var parent := get_parent_control()
	while parent:
		if parent.clip_contents:
			visible_area = visible_area.intersection(get_global_transform().affine_inverse() * parent.get_global_rect())
		parent = parent.get_parent_control()
	visible_area = visible_area.grow(-4)
	if not visible_area.grow(22).has_point(center) or visible_area.size.x < 32 or visible_area.size.y < 30:
		return Rect2()

	var font := get_theme_font("font")
	var width := minf(ceilf(font.get_string_size(feedback_message, HORIZONTAL_ALIGNMENT_LEFT, -1, FEEDBACK_SIZE).x) + 20, minf(280, visible_area.size.x))
	var height := ceilf(font.get_multiline_string_size(feedback_message, HORIZONTAL_ALIGNMENT_LEFT, width - 20, FEEDBACK_SIZE, -1, FEEDBACK_WRAP).y) + 12
	var origin := center + Vector2(27, -height * 0.5)
	if origin.x + width > visible_area.end.x:
		origin.x = center.x - 27 - width
	if origin.x < visible_area.position.x:
		# A narrow bank may have room for the caption only above or below the note.
		origin.x = center.x - width * 0.5
		origin.y = center.y - 24 - height
		if origin.y < visible_area.position.y:
			origin.y = center.y + 24
	origin.x = clampf(origin.x, visible_area.position.x, visible_area.end.x - width)
	origin.y = clampf(origin.y, visible_area.position.y, maxf(visible_area.position.y, visible_area.end.y - height))
	return Rect2(origin.round(), Vector2(width, height))


func _draw_position_feedback() -> void:
	var badge := _feedback_rect()
	if not badge.has_area():
		return
	var center := cell_center(feedback_position)
	var edge := center.clamp(badge.position, badge.end)
	draw_line(center + center.direction_to(edge) * 20, edge, FEEDBACK_FILL, 2, true)
	draw_arc(center, 20, 0, TAU, 48, FEEDBACK_FILL, 3, true)
	draw_style_box(feedback_style, badge)
	var font := get_theme_font("font")
	draw_multiline_string(font, badge.position + Vector2(10, 6 + font.get_ascent(FEEDBACK_SIZE)), feedback_message, HORIZONTAL_ALIGNMENT_LEFT, badge.size.x - 20, FEEDBACK_SIZE, -1, P.INK, FEEDBACK_WRAP)
