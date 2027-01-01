extends Node
## Controls and transport for the third guided lesson. The shared lesson owns
## the actual fretboard and player. Only the active chord advances on a beat.

signal chord_selected
signal prepare_next
signal hints_changed
signal stop_requested

const Model = preload("res://src/theory/voice_leading.gd")
const P = preload("res://src/ui/instrument_theme.gd")
const INVERSION_NAMES := ["原位", "第一轉位", "第二轉位"]
const BEATS := 4

var tonic := 0
var pattern := 0
var first_string := 1
var routes: Array[Dictionary] = []
var position := 0
var index := 0
var bpm := 70
var playing := false
var beat := 0
var _phase := 0.0
var _last_tick := 0

var key_controls := HBoxContainer.new()
var key_down: Button
var key_up: Button
var key_name: Button
var shift: Button
var patterns := HBoxContainer.new()
var pattern_keys: Array[Legend] = []
var timeline := HBoxContainer.new()
var chord_keys: Array[Legend] = []
var controls := BoxContainer.new()
var extras := HBoxContainer.new()
var transport := HBoxContainer.new()
var preview := CheckButton.new()
var fingers := CheckButton.new()
var slower: Button
var faster: Button
var rate := Label.new()
var advance: Button
var loop: Button


## Both selectors have two short lines. Measure the spelled chord names so
## accidentals fit on a small phone without moving the other controls.
class Legend extends Button:
	var heading := ""
	var detail := ""
	var dark := false
	var pulse := 0

	func configure(title: String, subtitle: String) -> void:
		heading = title
		detail = subtitle
		accessibility_name = title + " " + subtitle
		queue_redraw()

	func _line(value: String, y: float, px: int, color: Color) -> void:
		var font := get_theme_font("font")
		while px > 12 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 6:
			px -= 1
		var span := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if span > size.x - 6:
			value = value.replace("  ", " ")
			span = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if span <= size.x - 6:
			draw_string(font, Vector2(0, roundf(y)), value, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, color)
			return
		# A long accidental-heavy key such as D♭–A♭–B♭m–G♭ can still run
		# past the edge of a 64 px phone key. Condense only that line.
		draw_set_transform(Vector2(3, roundf(y)), 0, Vector2((size.x - 6) / span, 1))
		draw_string(font, Vector2.ZERO, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
		draw_set_transform(Vector2.ZERO)

	func _draw() -> void:
		var light := dark or button_pressed
		var face := P.SCREEN_INK if light else P.INK
		var sub := P.SCREEN_MUTED if dark else (P.SCREEN_INK if light else P.MUTED)
		if dark and button_pressed:
			face = P.ROOT
			sub = P.SCREEN_INK
		var compact := size.y < 52
		_line(heading, size.y * 0.44, (18 if compact else 21) if dark else 16, face)
		_line(detail, size.y - (10 if dark else 8), 12 if compact or size.x < 94 else 13, sub)
		if dark and button_pressed and pulse > 0:
			var segment := (size.x - 16) / 4.0
			for i in 4:
				var x := 8 + segment * i
				var tint := P.ROOT if i < pulse else P.SCREEN_GRID.lightened(0.18)
				draw_rect(Rect2(x, size.y - 6, segment - 3, 4), tint)


func setup(intro: Container, settings: Container, screen: Container, lesson: Container, key: Callable, accent: Callable) -> void:
	set_process(false)
	intro.add_child(key_controls)
	key_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_controls.add_theme_constant_override("separation", 6)
	key_down = key.call(key_controls, "−", _transpose.bind(-1))
	key_name = key.call(key_controls, "", _reset_key)
	key_up = key.call(key_controls, "＋", _transpose.bind(1))
	key_down.accessibility_name = "降半音"
	key_up.accessibility_name = "升半音"
	key_name.tooltip_text = "回到 C 大調"
	shift = key.call(key_controls, "換把位", _shift_position)
	shift.tooltip_text = "同樣的進行，換到琴頸上的另一組轉位"
	settings.add_child(patterns)
	settings.move_child(patterns, 0)
	patterns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	patterns.size_flags_stretch_ratio = 1.35
	screen.add_child(timeline)
	timeline.add_theme_constant_override("separation", 6)
	var pattern_group := ButtonGroup.new()
	var chord_group := ButtonGroup.new()
	for i in Model.PATTERNS.size():
		var choice := _legend(patterns, pattern_group, false)
		choice.pressed.connect(_select_pattern.bind(i))
		pattern_keys.append(choice)
	for i in 4:
		var chord := _legend(timeline, chord_group, true)
		chord.pressed.connect(_select_chord.bind(i))
		chord_keys.append(chord)
	lesson.add_child(controls)
	controls.add_child(extras)
	controls.add_child(transport)
	transport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.text = "換音提示"
	preview.button_pressed = true
	fingers.text = "顯示指法"
	for option in [preview, fingers]:
		extras.add_child(option)
		option.custom_minimum_size.y = 44
		option.toggled.connect(func(_value: bool) -> void: hints_changed.emit())
	slower = key.call(transport, "−", _tempo.bind(-10))
	rate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rate.add_theme_color_override("font_color", P.INK)
	transport.add_child(rate)
	faster = key.call(transport, "＋", _tempo.bind(10))
	slower.accessibility_name = "減慢 10 BPM"
	faster.accessibility_name = "加快 10 BPM"
	rate.tooltip_text = "每分鐘拍數，每四拍換一次和弦"
	advance = key.call(transport, "下一個 →", _advance)
	loop = key.call(transport, "循環跟彈", _toggle)
	loop.tooltip_text = "從選取的和弦開始，每四拍換一次，再按一次停止"
	accent.call(loop)
	_tempo(0)
	set_active(false)


func _legend(parent: Container, group: ButtonGroup, dark: bool) -> Legend:
	var key := Legend.new()
	key.dark = dark
	key.toggle_mode = true
	key.button_group = group
	key.custom_minimum_size = Vector2(44, 52)
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(key)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var active: bool = state in ["pressed", "hover_pressed"]
		if dark:
			var fill := P.SCREEN.lightened(0.12 if state in ["hover", "hover_pressed"] else 0.05)
			var style := P.panel(fill, P.ROOT if active else P.SCREEN_GRID, 4, 0)
			style.set_border_width_all(2 if active else 1)
			key.add_theme_stylebox_override(state, style)
		else:
			var style := key.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			style.set_content_margin_all(2)
			key.add_theme_stylebox_override(state, style)
	return key


func set_active(on: bool) -> void:
	for panel in [key_controls, patterns, timeline, controls]:
		panel.visible = on
	if not on:
		stop()


func arrange(width: float, short: bool) -> void:
	var narrow := width < 560
	var tiny := width < 330
	var split := width >= 560 and width < 640
	var host := extras if narrow else key_controls
	if shift.get_parent() != host:
		shift.reparent(host, false)
	key_controls.add_theme_constant_override("separation", 1 if tiny else (4 if narrow else 8))
	key_controls.size_flags_stretch_ratio = 1.0 if narrow else 1.20
	key_name.text = Model.scale_name(tonic, 1) + (" 調" if tiny else " 大調")
	key_name.add_theme_font_size_override("font_size", 13 if tiny else 16)
	key_name.size_flags_stretch_ratio = 1.5
	for button in [key_down, key_up, slower, faster]:
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.custom_minimum_size.x = 44 if narrow or split else 50
	shift.add_theme_font_size_override("font_size", 13 if tiny else 15)
	patterns.add_theme_constant_override("separation", 4 if narrow else 6)
	timeline.add_theme_constant_override("separation", 4 if narrow else 6)
	for key in pattern_keys:
		key.custom_minimum_size.y = 44 if narrow else 52
	for key in chord_keys:
		key.custom_minimum_size.y = 48 if narrow else (50 if short else 60)
	controls.vertical = narrow
	controls.add_theme_constant_override("separation", 5 if narrow or split else 16)
	extras.add_theme_constant_override("separation", 3 if tiny or split else 8)
	transport.add_theme_constant_override("separation", 4 if narrow or split else 8)
	for control in [fingers, preview, rate, advance, loop]:
		control.add_theme_font_size_override("font_size", 13 if tiny else (14 if split else 15))
	rate.custom_minimum_size.x = 54 if tiny else (64 if split else 74)
	loop.custom_minimum_size.x = 54 if tiny else (76 if narrow or split else 96)
	advance.text = "下一個" if narrow or split else "下一個 →"
	loop.text = "停止" if playing else ("循環" if tiny else "循環跟彈")


func chords() -> Array:
	return routes[position].chords


func current() -> Dictionary:
	return chords()[index]


func following() -> Dictionary:
	return chords()[Model.next_index(chords(), index)]


func prepare(group: int) -> void:
	if group != first_string or routes.is_empty():
		first_string = group
		_rebuild()


func _rebuild(reset_step := false) -> void:
	stop()
	routes = Model.routes(tonic, pattern, first_string)
	position = 0
	# Compare the same harmonic function when changing key or strings.
	if reset_step:
		index = 0
	for i in pattern_keys.size():
		pattern_keys[i].configure(Model.caption(tonic, i, false), Model.caption(tonic, i, true))
		pattern_keys[i].set_pressed_no_signal(i == pattern)
	key_name.text = Model.scale_name(tonic, 1) + (" 調" if _tiny() else " 大調")
	key_name.accessibility_name = key_name.text + "，按下回到 C 大調"
	shift.disabled = routes.size() < 2
	_update_keys()


func _tiny() -> bool:
	return get_viewport().get_visible_rect().size.x < 386


func _update_keys() -> void:
	var path := chords()
	for i in chord_keys.size():
		var key := chord_keys[i]
		key.visible = i < path.size()
		if not key.visible:
			continue
		key.set_pressed_no_signal(i == index)
		var chord: Dictionary = path[i]
		key.configure(chord.symbol, "%s  %s" % [chord.roman, INVERSION_NAMES[chord.inversion]])
		key.pulse = beat if playing and i == index else 0
		key.tooltip_text = "試聽 " + key.accessibility_name


func _transpose(semitones: int) -> void:
	tonic = posmod(tonic + semitones, 12)
	_rebuild()
	chord_selected.emit()


func _reset_key() -> void:
	_transpose(-tonic)


func _shift_position() -> void:
	stop()
	position = (position + 1) % routes.size()
	_update_keys()
	chord_selected.emit()


func _select_pattern(value: int) -> void:
	pattern = value
	_rebuild(true)
	chord_selected.emit()


func _select_chord(value: int) -> void:
	stop()
	index = value
	_update_keys()
	chord_selected.emit()


func _advance() -> void:
	_select_chord(Model.next_index(chords(), index))


func _tempo(delta: int) -> void:
	bpm = clampi(bpm + delta, 40, 140)
	slower.disabled = bpm == 40
	faster.disabled = bpm == 140
	rate.text = "%d BPM" % bpm


func _toggle() -> void:
	if playing:
		stop()
		stop_requested.emit()
		return
	playing = true
	beat = 1
	_phase = 0.0
	loop.text = "停止"
	_update_keys()
	chord_selected.emit()
	# Start the clock after the first chord has been synthesized and queued.
	# The previous frame may have included a costly key or string change.
	_last_tick = Time.get_ticks_usec()
	set_process(playing)


func _notification(what: int) -> void:
	if playing and what == NOTIFICATION_APPLICATION_PAUSED:
		stop()
		stop_requested.emit()


func stop() -> void:
	set_process(false)
	if not playing:
		return
	playing = false
	beat = 0
	loop.text = "循環" if _tiny() else "循環跟彈"
	_update_keys()


func _process(_delta: float) -> void:
	# Preserve the fractional beat when changing tempo. Never play a burst
	# of missed changes after returning to a backgrounded browser tab.
	var now := Time.get_ticks_usec()
	var elapsed := (now - _last_tick) / 1000000.0
	_last_tick = now
	_phase += minf(elapsed, 0.4) * bpm / 60.0
	if _phase < 1:
		return
	_phase -= 1
	beat = beat % BEATS + 1
	if beat == 1:
		index = Model.next_index(chords(), index)
		_update_keys()
		chord_selected.emit()
	else:
		chord_keys[index].pulse = beat
		chord_keys[index].queue_redraw()
		if beat == 2:
			# Leave three beats to prepare an uncached voicing, well before
			# the downbeat. The current chord keeps sounding meanwhile.
			prepare_next.emit()
