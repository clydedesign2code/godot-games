extends Control
## Fretboard rendering and hit testing only; the trainer owns question state.

signal note_pressed(position: Vector2i)
signal root_requested(position: Vector2i)
signal fret_window_changed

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
var moves: Dictionary[Vector2i, Vector2i] = {} # Same-string destinations of a chord change.
var refinger: Array[Vector2i] = []
var barres: Dictionary[Vector2i, Vector2i] = {} # First and last notes held by the same finger.
var bass_position := Vector2i(-1, -1) # Optional bass badge, independent of the root.
var secondary_labels: Dictionary = {} # Optional second line inside the same circle.
var active_rows: Array[int] = [] # Strings in the displayed chord or exercise.
var audition_all_rows := false
var listening_target := Vector2i(-1, -1)
var read_quiz: bool = false
var quiz_target := Vector2i(-1, -1)
const RIGHT_MARGIN := 8.0
const MIN_FRET_WIDTH := 50.0
const WINDOW_FRET_WIDTH := 64.0 # A zoomed row keeps frets wide enough for touch and two-line labels.
const WINDOW_MIN_FRETS := 5
var feedback_position := Vector2i(-1, -1)
var feedback_message := ""
var feedback_style := P.panel(FEEDBACK_FILL, P.ROOT, 5, 0)
var first_fret := 1
var last_focused_fret := 0 # Zero shows the complete neck.
var single_bank_height := 300.0
var window_enabled := false # One row: the whole neck when it fits, otherwise the frets around window_focus.
var window_focus: Array = [] # Positions that stay in view.
var window_center := 0 # A fret chosen on the overview; zero follows window_focus.
var max_window_frets := Theory.LAST_FRET # A lesson can keep the comparison in one small area.
var prefer_nut := false # Anchor a comparison at fret 1 when each fret remains tappable.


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


## Chord lookup: keep the grip large in a single row and report which frets are shown.
func set_fret_window(enabled: bool, focus: Array = [], center: int = 0) -> void:
	if enabled == window_enabled and center == window_center and focus == window_focus:
		return
	if window_enabled and not enabled:
		first_fret = 1
		last_focused_fret = 0
	window_enabled = enabled
	window_focus = focus.duplicate()
	window_center = center
	_update_layout()


func set_single_bank_height(value: float) -> void:
	if not is_equal_approx(single_bank_height, value):
		single_bank_height = value
		_update_layout()


func shows_whole_neck() -> bool:
	return first_fret == 1 and _last_fret() == Theory.LAST_FRET


func _fit_window() -> Vector2i:
	var space := size.x - _nut_x() - RIGHT_MARGIN
	if max_window_frets == Theory.LAST_FRET and space / Theory.LAST_FRET >= MIN_FRET_WIDTH:
		return Vector2i(1, Theory.LAST_FRET)
	var low := Theory.LAST_FRET + 1
	var high := 0
	var open := false
	for position: Vector2i in window_focus:
		if position.y == 0:
			open = true
		else:
			low = mini(low, position.y)
			high = maxi(high, position.y)
	if high == 0:
		low = 1
		high = 1
	var following := window_center <= 0
	var count := clampi(floori(space / WINDOW_FRET_WIDTH), WINDOW_MIN_FRETS, max_window_frets)
	# Keep open strings visible. Otherwise only extend to the nut if there
	# is still at least a 44 px touch target at every fret.
	if following and (open or (prefer_nut and space >= high * 44.0)):
		return Vector2i(1, maxi(count, high))
	if following:
		count = maxi(count, high - low + 1)
	var center := (low + high) * 0.5 if following else float(window_center)
	var first := clampi(roundi(center - (count - 1) * 0.5), 1, Theory.LAST_FRET - count + 1)
	return Vector2i(first, first + count - 1)


func _last_fret() -> int:
	return last_focused_fret if last_focused_fret > 0 else Theory.LAST_FRET


func _shown_frets() -> int:
	return _last_fret() - first_fret + 1


## Left edge of the frets. The column before it names the strings; beside the nut it also holds the open strings.
func _nut_x() -> float:
	return clampf(size.x * 0.1, 56.0, 70.0)


## Centre of the string-name column, where an open string is tapped and marked.
func _open_x() -> float:
	return (_nut_x() - 4.0) * 0.5


func _bank_count() -> int:
	if window_enabled:
		return 1
	var capacity := maxi(1, floori((size.x - _nut_x() - RIGHT_MARGIN) / MIN_FRET_WIDTH))
	return ceili(float(_shown_frets()) / capacity)


func _column_count() -> int:
	return ceili(float(_shown_frets()) / _bank_count())


func _update_layout() -> void:
	hovered = Vector2i(-1, -1)
	tooltip_text = ""
	if window_enabled:
		var shown := _fit_window()
		first_fret = shown.x
		last_focused_fret = 0 if shown == Vector2i(1, Theory.LAST_FRET) else shown.y
	var banks := _bank_count()
	custom_minimum_size.y = 270.0 * banks if banks > 1 else single_bank_height
	queue_redraw()
	fret_window_changed.emit()


## Dots grow with the room each fret has, so labels stay readable on a taller board.
func _dot_radius() -> float:
	# An open-string dot and its ring have to fit the string-name column as well.
	var width := _column_width() * (0.47 if moves.is_empty() else 0.34)
	return clampf(minf(minf(_row_radius(), width), (_nut_x() - 16.0) * 0.5), 14.0, 26.0)


## The dot size the board's height allows. Margins above and below the strings grow with it.
func _row_radius() -> float:
	return clampf(0.07045 * (_bank_height() - 41.0), 14.0, 26.0)


## First string's distance from the top: fret headings stay clear of its dots.
func _top() -> float:
	return maxf(46.0, 28.0 + _row_radius())


## How far the fretboard surface reaches past the outer strings.
func _pad() -> float:
	return maxf(18.0, _row_radius() - 1.0)


## Baseline of the fret headings above the first string, clear of a sounding ring.
func _heading_rise() -> float:
	return maxf(26.0, _row_radius() + 8.0)


func _scaled(font_size: float) -> int:
	return roundi(font_size * _dot_radius() / 18.0)


func cell_center(position: Vector2i) -> Vector2:
	if position.y > _last_fret() or (position.y < first_fret and (position.y > 0 or first_fret > 1)):
		return Vector2(-100, -100)
	var y := _top() + position.x * _row_height()
	if position.y == 0:
		return Vector2(_open_x(), y)
	var index := position.y - first_fret
	var columns := _column_count()
	var bank := floori(float(index) / columns)
	return Vector2(_nut_x() + (index % columns + 0.5) * _column_width(), bank * _bank_height() + y)


func _column_width() -> float:
	return (size.x - _nut_x() - RIGHT_MARGIN) / _column_count()


func _bank_height() -> float:
	return size.y / _bank_count()


func _row_height() -> float:
	return (_bank_height() - _top() - _pad() - 14.0) / 5.0


func _position_at(point: Vector2) -> Vector2i:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return Vector2i(-1, -1)
	var bank := floori(point.y / _bank_height())
	var fret := 0
	if point.x >= _nut_x():
		var column := floori((point.x - _nut_x()) / _column_width())
		fret = first_fret + bank * _column_count() + column
		if column >= _column_count() or fret > _last_fret():
			return Vector2i(-1, -1)
	elif bank > 0 or first_fret > 1:
		return Vector2i(-1, -1)
	var row := roundi((point.y - bank * _bank_height() - _top()) / _row_height())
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
		var first := first_fret + bank * columns
		_draw_bank(first, mini(first + columns - 1, _last_fret()))
	for first in barres:
		var start := cell_center(first)
		var end := cell_center(barres[first])
		if start.x >= 0 and end.x >= 0:
			draw_line(start, end, Color(INK, 0.30), _dot_radius() * 0.65, true)
	_draw_moves()
	_draw_notes()
	_draw_note_badges()
	_draw_position_feedback()


func _draw_bank(first: int, last: int) -> void:
	var cw: float = _column_width()
	var pad := _pad()
	var top: float = cell_center(Vector2i(0, first)).y
	var bottom: float = cell_center(Vector2i(5, first)).y
	var right := _nut_x() + cw * (last - first + 1)
	for fret in range(first, last + 1):
		var x: float = cell_center(Vector2i(0, fret)).x
		var active: bool = not nearby or absi(fret - root.y) <= Theory.LOCAL_RADIUS
		if active:
			draw_rect(Rect2(x - cw * 0.5, top - pad, cw, bottom - top + pad * 2), Color("253027"))
		# Narrow frets carry the number alone, so neighbouring headings never touch.
		_text(Vector2(x, top - _heading_rise()), "第 %d 品" % fret if cw >= 62.0 else str(fret), INK if active else MUTED, 13 if cw >= 62.0 else 14, true)
		draw_line(Vector2(x + cw * 0.5, top - pad), Vector2(x + cw * 0.5, bottom + pad), P.SCREEN_GRID, 1.0, true)
		if fret in [3, 5, 7, 9, 12, 15]:
			draw_circle(Vector2(x, bottom + pad + 7), 2.5, MUTED)
			if fret == 12:
				draw_circle(Vector2(x + 9, bottom + pad + 7), 2.5, MUTED)
	var name_size := 13 if _dot_radius() < 16.0 else (14 if _dot_radius() < 22.0 else 16)
	var font: Font = get_theme_font("font")
	for string_index in range(6):
		var y: float = cell_center(Vector2i(string_index, first)).y
		var active_string := active_rows.is_empty() or active_rows.has(string_index)
		# String number and open note share the column; a dot on the open string replaces them.
		if first > 1 or not _shows_dot(Vector2i(string_index, 0)):
			var ink := INK if active_string else MUTED
			var baseline := y + name_size * 0.36
			var number := str(string_index + 1)
			_text(Vector2(_open_x() - 6.0 - font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x, baseline), number, ink, name_size)
			_text(Vector2(_open_x() + 6.0, baseline), Theory.STRING_NAMES[string_index], ink, name_size)
		draw_line(Vector2(_nut_x(), y), Vector2(right, y), Color("637366") if active_string else P.SCREEN_GRID, 1.0 + string_index * 0.22, true)
	if first == 1:
		# The nut: open strings are tapped and marked on the string names to its left.
		_text(Vector2(_open_x(), top - _heading_rise()), "空弦", MUTED, 12, true)
		draw_line(Vector2(_nut_x(), top - pad), Vector2(_nut_x(), bottom + pad), INK, 4.0, true)
	else:
		draw_line(Vector2(_nut_x(), top - pad), Vector2(_nut_x(), bottom + pad), P.SCREEN_GRID, 1.0, true)


## True when a note dot is drawn on this position, so nothing else is written there.
func _shows_dot(position: Vector2i) -> bool:
	if named_positions.has(position) or position == (quiz_target if read_quiz else root):
		return true
	if not moves.is_empty() and moves.values().has(position):
		return true
	return markers.has(position) and (audition_all_rows or active_rows.is_empty() or active_rows.has(position.x))


## A hollow target is a preview only. A tapped note takes precedence over it.
func _draw_moves() -> void:
	if moves.is_empty():
		return
	var radius := _dot_radius()
	var small := maxf(10.0, radius * 0.68)
	var ink := Color("c2d4c6")
	for source in moves:
		var target := moves[source]
		if source == target or target in named_positions:
			continue
		var here := cell_center(source)
		var there := cell_center(target)
		if here.x < 0 or there.x < 0:
			continue
		var direction := signf(there.x - here.x)
		var left := here + Vector2(direction * (radius + 4), 0)
		var right := there - Vector2(direction * (small + 3), 0)
		var length := (right.x - left.x) * direction
		if length > 4:
			var wing := minf(6, length * 0.65)
			var base := right - Vector2(wing * direction, 0)
			draw_line(left, right, ink, 1.8, true)
			draw_polyline(PackedVector2Array([base + Vector2.UP * wing, right, base + Vector2.DOWN * wing]), ink, 2.0, true)
		draw_circle(there, small, P.SCREEN)
		draw_arc(there, small, 0, TAU, 48, ink, 1.6, true)
		var label: String = note_labels.get(target, Theory.pitch_class_name(target))
		var px := clampi(roundi(small * (1.0 if label.length() > 1 else 1.15)), 11, 16)
		_text(there + Vector2(0, px * 0.35), label, ink, px, true)


func _draw_notes() -> void:
	var radius := _dot_radius()
	for string_index in range(6):
		var active_string := active_rows.is_empty() or active_rows.has(string_index)
		if not active_string and not audition_all_rows:
			continue
		for fret in range(_last_fret() + 1):
			if fret < first_fret and (fret > 0 or first_fret > 1):
				continue
			var position := Vector2i(string_index, fret)
			var center: Vector2 = cell_center(position)
			if fret > 0 and show_notes and not conceal_answers and Theory.in_scope(root, position, nearby):
				if selecting_root:
					draw_circle(center, 14, Color("344538"))
				_text(center + Vector2(0, 5), Theory.pitch_class_name(position), INK if selecting_root else MUTED, 14 if selecting_root else 12, true)
			if position == hovered:
				draw_circle(center, radius + 3, Color(1, 1, 1, 0.10))
			if markers.has(position):
				var marker: Dictionary = markers[position]
				draw_circle(center, radius - 2, marker.color)
				if not named_positions.has(position):
					_text(center + Vector2(0, _scaled(5)), marker.text, P.SCREEN, _scaled(14), true)
	if read_quiz:
		if Theory.is_position_valid(quiz_target) and not markers.has(quiz_target):
			var target_center := cell_center(quiz_target)
			draw_circle(target_center, radius + 3, Color(MINT, 0.18))
			draw_circle(target_center, radius - 2, MINT)
	else:
		var root_center: Vector2 = cell_center(root)
		draw_circle(root_center, radius + 3, Color(MINT, 0.18))
		draw_circle(root_center, radius - 2, MINT)
		if not named_positions.has(root):
			_text(root_center + Vector2(0, _scaled(5)), "R", P.SCREEN, _scaled(15), true)
	for position in named_positions:
		var center := cell_center(position)
		if center.x < 0:
			continue
		var fill: Color = P.SCREEN_GRID
		var colored: bool = false
		if markers.has(position):
			fill = markers[position].color
			colored = true
		elif position == (quiz_target if read_quiz else root):
			fill = MINT
			colored = true
		draw_circle(center, radius, fill)
		var label: String = note_labels.get(position, Theory.pitch_class_name(position))
		var ink := P.SCREEN if colored else INK
		var secondary: String = secondary_labels.get(position, "")
		if not secondary.is_empty():
			_text(center + Vector2(0, -_scaled(1)), label, ink, _scaled(13 if label.length() <= 2 else 12), true)
			_text(center + Vector2(0, _scaled(12)), secondary, ink, _scaled(12 if secondary.length() < 4 else 11), true)
		else:
			_text(center + Vector2(0, _scaled(4.5)), label, ink, _scaled(12 if label.length() > 2 else 14), true)
	if Theory.is_position_valid(listening_target):
		draw_arc(cell_center(listening_target), radius + 2, 0, TAU, 48, GOLD, 1.5, true)
	var ring := minf(radius + 5.0, _row_height() * 0.5 - 1.5)
	for position in sounding:
		if cell_center(position).x >= 0:
			draw_arc(cell_center(position), ring, 0, TAU, 48, INK, 2.0, true)


func _draw_note_badges() -> void:
	var font := get_theme_font("font")
	var radius := _dot_radius()
	var font_size := 13 if radius < 21.0 else 15
	var gap := radius + 6
	var captions := finger_labels
	if named_positions.has(bass_position):
		captions = finger_labels.duplicate()
		captions[bass_position] = "低音" + (" · " + finger_labels[bass_position] if finger_labels.has(bass_position) else "")
	if not moves.is_empty():
		captions = finger_labels.duplicate()
		for position in moves:
			if moves[position] == position:
				var hint := "換指" if position in refinger else "留"
				captions[position] = hint + (" · " + finger_labels[position] if finger_labels.has(position) else "")
	for position: Vector2i in captions:
		var center := cell_center(position)
		if center.x < 0:
			continue
		var caption := captions[position]
		var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 8
		var badge := Rect2(center + Vector2(gap, -(font_size + 7) * 0.5), Vector2(width, font_size + 7))
		# Each string has one grip note. Leave room for a second, auditioned note.
		var prefer_left := badge.end.x > size.x - RIGHT_MARGIN
		for other in named_positions:
			if other == position or other.x != position.x:
				continue
			var other_center := cell_center(other)
			if badge.grow(radius + 1).has_point(other_center):
				prefer_left = true
		if prefer_left:
			badge.position.x = center.x - gap - width
		# Put finger labels on the free side of the solid note. Near either
		# edge of a phone use the space beyond the arrow instead.
		if moves.has(position) and moves[position] != position:
			var target_x := cell_center(moves[position]).x
			if target_x > center.x:
				badge.position.x = center.x - gap - width
				if badge.position.x < 1:
					badge.position.x = target_x + gap
			else:
				badge.position.x = center.x + gap
				if badge.end.x > size.x - 1:
					badge.position.x = target_x - gap - width
		# A tapped neighbouring fret can occupy the last free side on a narrow bank.
		for other in named_positions:
			if other != position and other.x == position.x and badge.grow(radius + 1).has_point(cell_center(other)):
				badge.position.y = center.y - radius - font_size - 3
		badge.position.x = clampf(badge.position.x, 1, size.x - width - 1)
		draw_rect(badge, P.SCREEN)
		_text(badge.position + Vector2(4, font_size + 2), caption, INK, font_size)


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
	if center.x < 0 or not visible_area.grow(22).has_point(center) or visible_area.size.x < 32 or visible_area.size.y < 30:
		return Rect2()
	var reach := _dot_radius() + 9

	var font := get_theme_font("font")
	var width := minf(ceilf(font.get_string_size(feedback_message, HORIZONTAL_ALIGNMENT_LEFT, -1, FEEDBACK_SIZE).x) + 20, minf(280, visible_area.size.x))
	var height := ceilf(font.get_multiline_string_size(feedback_message, HORIZONTAL_ALIGNMENT_LEFT, width - 20, FEEDBACK_SIZE, -1, FEEDBACK_WRAP).y) + 12
	var origin := center + Vector2(reach, -height * 0.5)
	if origin.x + width > visible_area.end.x:
		origin.x = center.x - reach - width
	if origin.x < visible_area.position.x:
		# A narrow bank may have room for the caption only above or below the note.
		origin.x = center.x - width * 0.5
		origin.y = center.y - reach + 3 - height
		if origin.y < visible_area.position.y:
			origin.y = center.y + reach - 3
	origin.x = clampf(origin.x, visible_area.position.x, visible_area.end.x - width)
	origin.y = clampf(origin.y, visible_area.position.y, maxf(visible_area.position.y, visible_area.end.y - height))
	return Rect2(origin.round(), Vector2(width, height))


func _draw_position_feedback() -> void:
	var badge := _feedback_rect()
	if not badge.has_area():
		return
	var center := cell_center(feedback_position)
	var edge := center.clamp(badge.position, badge.end)
	var ring := _dot_radius() + 2
	draw_line(center + center.direction_to(edge) * ring, edge, FEEDBACK_FILL, 2, true)
	draw_arc(center, ring, 0, TAU, 48, FEEDBACK_FILL, 3, true)
	draw_style_box(feedback_style, badge)
	var font := get_theme_font("font")
	draw_multiline_string(font, badge.position + Vector2(10, 6 + font.get_ascent(FEEDBACK_SIZE)), feedback_message, HORIZONTAL_ALIGNMENT_LEFT, badge.size.x - 20, FEEDBACK_SIZE, -1, P.INK, FEEDBACK_WRAP)
