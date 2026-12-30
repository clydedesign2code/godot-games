extends VBoxContainer
## Lesson 1. Keep a single grip while changing only the third or adding the fifth.
## All positions are in sounding order, from the thickest string to the thinnest.

const Board = preload("res://src/fretboard/fretboard.gd")
const Theory = preload("res://src/theory/fretboard_theory.gd")
const Chords = preload("res://src/theory/inversion_theory.gd")
const Fingering = preload("res://src/theory/guitar_fingering.gd")
const StringGroupKey = preload("res://src/ui/string_group_key.gd")
const P = preload("res://src/ui/instrument_theme.gd")
const FINGERS := ["", "食指", "中指", "無名指", "小指"]
const COLORS := [P.ROOT, P.TARGET, P.FIFTH]
const NONE := Vector2i(-1, -1)
enum Step { DYAD, TRIAD, TRANSFER }

var tone_player: Node
var mono_font: Font
var step := Step.DYAD
var kind := 0
var first_string := 1
var shape: Array = []
var names: Array[String] = []
var found: Array[int] = []
var revealed := false
var audition := NONE
var sequence := Timer.new()
var sequence_index := 0

var intro := HBoxContainer.new()
var title := Label.new()
var settings := BoxContainer.new()
var third_keys := HBoxContainer.new()
var region := HBoxContainer.new()
var region_label := Label.new()
var stage_buttons: Array[Button] = []
var quality_buttons: Array[Button] = []
var group_buttons: Array[Button] = []
var screen := VBoxContainer.new()
var screen_header := HBoxContainer.new()
var summary := BoxContainer.new()
var identity := Label.new()
var explanation := Label.new()
var board := Board.new()
var tones: Array[Button] = []
var tone_names: Array[Label] = []
var locations: Array[Label] = []
var play_keys := HBoxContainer.new()
var together: Button
var in_order: Button
var footer := BoxContainer.new()
var tip := Label.new()
var actions := HBoxContainer.new()
var fingers := CheckButton.new()
var reveal: Button
var forward: Button


func _ready() -> void:
	hide()
	add_theme_constant_override("separation", 12)
	sequence.one_shot = true
	sequence.wait_time = 0.56
	sequence.timeout.connect(_next_tone)
	add_child(sequence)
	_build_selectors()
	_build_display()
	_build_actions()
	tone_player.playback_ended.connect(_on_playback_ended)
	get_viewport().size_changed.connect(_layout)
	resized.connect(_layout)


func _label(parent: Container, label: Label, font_size: int, color: Color, wrap := false) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)


func _key(parent: Container, caption: String, action: Callable, group: ButtonGroup = null) -> Button:
	var key := Button.new()
	key.text = caption
	key.custom_minimum_size = Vector2(44, 44)
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.pressed.connect(action)
	if group:
		key.toggle_mode = true
		key.button_group = group
	parent.add_child(key)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var style := key.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.content_margin_left = 5
		style.content_margin_right = 5
		key.add_theme_stylebox_override(state, style)
	return key


func _build_selectors() -> void:
	add_child(intro)
	intro.add_theme_constant_override("separation", 10)
	_label(intro, title, 20, P.INK)
	title.text = "第 1 課   從雙音到三和弦"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var steps := HBoxContainer.new()
	steps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	steps.size_flags_stretch_ratio = 1.6
	steps.add_theme_constant_override("separation", 6)
	intro.add_child(steps)
	var stage_group := ButtonGroup.new()
	for i in 3:
		var caption: String = ["1  聽雙音", "2  加五度", "3  換成 D"][i]
		stage_buttons.append(_key(steps, caption, _set_step.bind(i), stage_group))
	add_child(settings)
	settings.add_theme_constant_override("separation", 16)
	third_keys.add_theme_constant_override("separation", 6)
	third_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.add_child(third_keys)
	var quality := ButtonGroup.new()
	for i in 2:
		var button := _key(third_keys, "", _set_kind.bind(i), quality)
		button.custom_minimum_size.y = 52
		button.add_theme_font_size_override("font_size", 17)
		quality_buttons.append(button)
	region.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	region.size_flags_stretch_ratio = 1.35
	region.add_theme_constant_override("separation", 6)
	settings.add_child(region)
	_label(region, region_label, 14, P.MUTED)
	region_label.text = "弦組"
	var strings := ButtonGroup.new()
	for i in 4:
		var key := StringGroupKey.new()
		key.toggle_mode = true
		key.button_group = strings
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.configure(i + 1, 3)
		key.pressed.connect(_set_group.bind(i + 1))
		region.add_child(key)
		group_buttons.append(key)


func _build_display() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", P.panel(P.SCREEN, Color("080e0b"), 6, 12))
	add_child(panel)
	panel.add_child(screen)
	screen.add_theme_constant_override("separation", 8)
	screen.add_child(screen_header)
	screen_header.add_theme_constant_override("separation", 8)
	summary.vertical = true
	summary.add_theme_constant_override("separation", 2)
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.alignment = BoxContainer.ALIGNMENT_CENTER
	screen_header.add_child(summary)
	_label(summary, identity, 23, P.SCREEN_INK)
	_label(summary, explanation, 15, P.SCREEN_MUTED, true)
	screen_header.add_child(play_keys)
	play_keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	play_keys.add_theme_constant_override("separation", 8)
	in_order = _key(play_keys, "逐音聽", _play_sequence)
	together = _key(play_keys, "一起聽", _play_together)
	together.add_theme_stylebox_override("normal", P.key(P.ROOT))
	together.add_theme_stylebox_override("hover", P.key(P.ROOT.lightened(0.10)))
	together.add_theme_stylebox_override("pressed", P.key(P.ROOT.darkened(0.10), true))
	together.add_theme_color_override("font_pressed_color", P.INK)
	var focus := P.panel(Color.TRANSPARENT, P.INK, 4, 0)
	focus.set_border_width_all(2)
	together.add_theme_stylebox_override("focus", focus)
	board.read_quiz = true
	board.nearby = false
	board.audition_all_rows = true
	board.max_window_frets = 9
	board.add_theme_font_override("font", mono_font)
	board.note_pressed.connect(_tap)
	screen.add_child(board)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 6)
	screen.add_child(strip)
	for i in 3:
		var key := _key(strip, "", _solo.bind(i))
		key.custom_minimum_size.y = 56
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var fill := P.SCREEN_GRID if state != "normal" else P.SCREEN.lightened(0.05)
			key.add_theme_stylebox_override(state, P.panel(fill, P.SCREEN_GRID, 4, 0))
		var content := VBoxContainer.new()
		key.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", 0)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var note := Label.new()
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label(content, note, 16, COLORS[i])
		tone_names.append(note)
		var place := Label.new()
		place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label(content, place, 13, P.SCREEN_INK)
		locations.append(place)
		tones.append(key)


func _build_actions() -> void:
	add_child(footer)
	footer.add_theme_constant_override("separation", 12)
	_label(footer, tip, 15, P.INK, true)
	footer.add_child(actions)
	actions.add_theme_constant_override("separation", 8)
	fingers.text = "顯示指法"
	fingers.custom_minimum_size.y = 44
	fingers.toggled.connect(func(_value: bool) -> void: _draw_shape())
	actions.add_child(fingers)
	reveal = _key(actions, "", _toggle_reveal)
	forward = _key(actions, "", _advance)
	forward.custom_minimum_size.x = 110
	forward.add_theme_stylebox_override("normal", P.key(P.ACCIDENTAL))


func _layout() -> void:
	if not is_visible_in_tree():
		return
	var view := get_viewport_rect().size
	var width := minf(size.x, view.x - (56 if view.x < 650 else 76))
	var narrow := width < 560
	var compact := width < 680
	var short := view.y < 740 and not narrow
	add_theme_constant_override("separation", 8 if short or narrow else 12)
	title.visible = not narrow
	settings.vertical = narrow
	settings.add_theme_constant_override("separation", 8 if narrow else 16)
	region_label.visible = width >= 282
	for key in quality_buttons:
		key.custom_minimum_size.y = 44 if narrow else 52
	# Keep the play keys next to the chord. Give the instruction its own
	# line on phones so that moving the third never moves the fretboard.
	var parent := screen if narrow else summary
	if explanation.get_parent() != parent:
		explanation.reparent(parent, false)
		parent.move_child(explanation, 1)
	summary.vertical = not short or width < 725
	summary.add_theme_constant_override("separation", 2 if summary.vertical else 14)
	identity.add_theme_font_size_override("font_size", 17 if narrow else 23)
	explanation.add_theme_font_size_override("font_size", 13 if narrow else 15)
	screen.add_theme_constant_override("separation", 5 if narrow or short else 8)
	for button in [in_order, together]:
		button.custom_minimum_size = Vector2(64 if narrow else (82 if compact else 100), 44 if short or narrow else 50)
	for i in tones.size():
		tone_names[i].add_theme_font_size_override("font_size", 14 if narrow else 16)
		locations[i].add_theme_font_size_override("font_size", 12 if narrow else 13)
		tones[i].custom_minimum_size.y = 50 if narrow or short else 56
	footer.vertical = narrow
	footer.add_theme_constant_override("separation", 6 if narrow else 12)
	footer.move_child(actions, 0 if narrow else 1)
	var overhead := 566 if narrow else (396 if short else 454)
	if short and summary.vertical:
		overhead += 16
	board.set_single_bank_height(clampf(view.y - overhead, 270, 470 if view.y > view.x else 420))
	_update_identity()


func set_active(value: bool) -> void:
	if value == visible:
		return
	visible = value
	if value:
		_layout()
		_build_shape()
	else:
		_stop()
		_clear_tap()


func _set_step(value: int) -> void:
	if value == step:
		return
	step = value
	found.clear()
	revealed = false
	_build_shape()
	if step != Step.TRANSFER:
		_play_together()


func _advance() -> void:
	if step == Step.TRANSFER:
		kind = 0
		_set_step(Step.DYAD)
	else:
		_set_step(step + 1)


func _set_kind(value: int) -> void:
	if kind != value:
		kind = value
		found.erase(1) # The fifth stays put while the third moves.
		_build_shape()
	_play_together()


func _set_group(first: int) -> void:
	if first != first_string:
		first_string = first
		found.clear()
		_build_shape()
	_play_together()


func _toggle_reveal() -> void:
	revealed = _searching()
	found.clear()
	_build_shape()


func _searching() -> bool:
	return step == Step.TRANSFER and not revealed and found.size() < 2


func _build_shape() -> void:
	_stop()
	_clear_tap()
	var pc := 2 if step == Step.TRANSFER else 0
	var triad := Chords.ascending_triad(kind, pc, first_string)
	names = Chords.note_names(kind, pc)
	shape = triad.slice(0, 2) if step == Step.DYAD else triad
	board.root = shape[0]
	board.active_rows.clear()
	for pos: Vector2i in shape:
		board.active_rows.append(pos.x)
	# Keep the same surrounding frets on all three steps, even on the open G.
	var focus := Chords.ascending_triad(0, 0, first_string) + Chords.ascending_triad(0, 2, first_string)
	board.set_fret_window(true, focus)
	for i in stage_buttons.size():
		stage_buttons[i].set_pressed_no_signal(i == step)
	for i in group_buttons.size():
		group_buttons[i].set_pressed_no_signal(i + 1 == first_string)
	for i in quality_buttons.size():
		quality_buttons[i].text = ("大三度  " if i == 0 else "小三度  ") + Chords.note_names(i, pc)[1]
		quality_buttons[i].set_pressed_no_signal(i == kind)
	_refresh()


func _update_identity() -> void:
	if names.is_empty():
		return
	var caption := "C ＋ " + names[1] if step == Step.DYAD else names[0] + ("m" if kind else "")
	var label: String = ("大三度" if kind == 0 else "小三度") if step == Step.DYAD else Chords.definition(kind).name
	identity.text = caption
	if title.visible or get_viewport_rect().size.x >= 360:
		identity.text += ("    " if title.visible else "  ") + label


func _refresh() -> void:
	_update_identity()
	var third := "大三度" if kind == 0 else "小三度"
	var symbol := names[0] + ("m" if kind else "")
	var steps: int = Theory.midi(shape[1]) - Theory.midi(shape[0])
	var info := ["根音", third, "五度"]
	var root: Vector2i = shape[0]
	var offset: int = root.y - shape[1].y
	var move := "同品" if offset == 0 else "往琴頭退 %d 品" % offset
	if step == Step.DYAD:
		explanation.text = "%d 弦到 %d 弦%s，高 %d 個半音。" % [root.x + 1, root.x, move, steps]
		tip.text = "先點 C，再按「一起聽」。切換大小三度，聽一品的差別。"
		forward.text = "加五度 G →"
	elif step == Step.TRIAD:
		explanation.text = "從 C 往上 7 個半音，就是五度 G。"
		tip.text = [
			"保留 C 和 G，只移動中間的音。每四拍換一次 C 和 Cm。",
			"和 123 弦的音高相同。試著只移動三度，在 C 和 Cm 之間切換。",
			"比 234 弦低一個八度。G 用空弦，切換 C 和 Cm 時讓它繼續響。",
			"和 345 弦的音高相同。這次的 G 要按在第 4 弦第 5 品。",
		][first_string - 1]
		forward.text = "換成 D →"
	else:
		forward.text = "回到雙音"
		reveal.text = "看位置" if _searching() else "再找一次"
		if _searching():
			var target := 2 if 1 in found else 1
			var start := "從 D 開始" if found.is_empty() else "找對了"
			explanation.text = "%s，在第 %d 弦找%s %s。" % [start, shape[target].x + 1, info[target], names[target]]
			tip.text = "先聽，再點出三度與五度。想對照時按「看位置」。"
		else:
			var start := "答對了！"
			if revealed:
				start = "比 C 高兩品，" if kind == 0 else "比 Cm 高兩品，"
			explanation.text = "%s%s 由 %s 組成。" % [start, symbol, "、".join(names)]
			tip.text = "換一組弦，再從根音推一次。也可以改變三度比較 D 和 Dm。"
	for i in 3:
		tones[i].visible = i < shape.size()
		if not tones[i].visible:
			continue
		var point: Vector2i = shape[i]
		var fret := "空弦" if point.y == 0 else "%d 品" % point.y
		tone_names[i].text = "%s  %s" % [info[i], names[i]]
		locations[i].text = "%d 弦  %s" % [point.x + 1, fret if _shown(i) else "？品"]
		tones[i].accessibility_name = "試聽 " + tone_names[i].text + "，" + locations[i].text
	reveal.visible = step == Step.TRANSFER
	fingers.visible = step != Step.TRANSFER
	_draw_shape()
	_update_audio_tip()


func _shown(index: int) -> bool:
	return index == 0 or not _searching() or found.has(index)


func _clear_tap() -> void:
	audition = NONE
	board.set_position_feedback(NONE, "")


func _draw_shape() -> void:
	board.conceal_answers = _searching()
	board.markers.clear()
	board.named_positions.clear()
	board.note_labels.clear()
	board.secondary_labels.clear()
	board.finger_labels.clear()
	var finger_ids: Array[int] = []
	if fingers.visible and fingers.button_pressed:
		# Prepare the same left hand even before the fifth is sounded.
		finger_ids = Fingering.fingers(Chords.ascending_triad(kind, 0, first_string))
	for i in shape.size():
		if not _shown(i):
			continue
		var position: Vector2i = shape[i]
		board.markers[position] = {"text": "", "color": COLORS[i]}
		board.named_positions.append(position)
		board.note_labels[position] = names[i]
		board.secondary_labels[position] = Chords.interval_label(kind, Theory.midi(shape[0]) % 12, Theory.midi(position))
		if i < finger_ids.size() and finger_ids[i] > 0:
			board.finger_labels[position] = FINGERS[finger_ids[i]]
	if audition != NONE and audition not in shape:
		board.named_positions.append(audition)
	board.queue_redraw()


func _tap(point: Vector2i) -> void:
	if not is_visible_in_tree() or not Theory.is_position_valid(point):
		return
	_stop()
	_clear_tap()
	audition = point
	var degree := shape.find(point)
	if _searching() and degree > 0 and not found.has(degree):
		found.append(degree)
		_refresh()
	else:
		if _searching() and degree < 0:
			board.set_position_feedback(point, _hint_at(point))
		_draw_shape()
	_sound([point])


func _hint_at(point: Vector2i) -> String:
	for i in [1, 2]:
		var goal: Vector2i = shape[i]
		if not found.has(i) and Theory.midi(point) % 12 == Theory.midi(goal) % 12:
			return "%s 音名對了，換到第 %d 弦試試。" % [names[i], goal.x + 1]
	for i in [1, 2]:
		if found.has(i):
			continue
		var goal: Vector2i = shape[i]
		if point.x == goal.x:
			var delta := goal.y - point.y
			var current := Theory.pitch_class_name(point)
			if i == 1 and absi(delta) == 1 and Theory.midi(point) - Theory.midi(shape[0]) in [3, 4]:
				current = "小三度" if delta > 0 else "大三度"
			return "%s，往%s %d 品是 %s。" % [current, "琴橋" if delta > 0 else "琴頭", absi(delta), names[i]]
	var target := 2 if 1 in found else 1
	return "保留根音 D，試試第 %d 弦的 %s。" % [shape[target].x + 1, names[target]]


func _update_audio_tip() -> void:
	if tone_player.muted:
		tip.text = "目前已靜音，按上方的「靜音」可恢復試聽。"
	elif tone_player.volume_percent <= 0.0:
		tip.text = "音量為 0，請調高上方音量再試聽。"


func update_audio_state() -> void:
	if is_visible_in_tree():
		_refresh()


func _stop() -> void:
	sequence.stop()
	tone_player.stop()


func _on_playback_ended() -> void:
	_highlight_tones([])
	board.sounding.clear()
	board.queue_redraw()
	if tone_player.muted or tone_player.volume_percent <= 0.0:
		sequence.stop()


func _highlight_tones(points: Array) -> void:
	# A hidden tone can light up by name without giving away the fret.
	for i in shape.size():
		var active := points.has(shape[i])
		for state in ["normal", "hover"]:
			var style := tones[i].get_theme_stylebox(state) as StyleBoxFlat
			style.border_color = COLORS[i] if active else P.SCREEN_GRID
			style.set_border_width_all(2 if active else 1)


func _sound(points: Array) -> bool:
	var pitches: Array[int] = []
	for point: Vector2i in points:
		pitches.append(Theory.midi(point))
	if not tone_player.play_notes(pitches):
		return false
	_highlight_tones(points)
	board.sounding.clear()
	for point: Vector2i in points:
		if board.named_positions.has(point):
			board.sounding.append(point)
	board.queue_redraw()
	return true


func _prepare_listening() -> void:
	_stop()
	_clear_tap()
	_draw_shape()


func _solo(i: int) -> void:
	if not is_visible_in_tree() or i >= shape.size():
		return
	_prepare_listening()
	_sound([shape[i]])


func _play_together() -> void:
	if not is_visible_in_tree():
		return
	_prepare_listening()
	_sound(shape)


func _play_sequence() -> void:
	if not is_visible_in_tree():
		return
	_prepare_listening()
	sequence_index = 0
	_next_tone()


func _next_tone() -> void:
	if not is_visible_in_tree() or sequence_index >= shape.size():
		return
	if _sound([shape[sequence_index]]):
		sequence_index += 1
		if sequence_index < shape.size():
			sequence.start()
