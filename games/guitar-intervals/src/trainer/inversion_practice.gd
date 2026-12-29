extends VBoxContainer
## Explore a chord on a chosen string set, then recall the same voicing on the board.
signal lesson_edit_requested

const Theory = preload("res://src/theory/fretboard_theory.gd")
const Inversions = preload("res://src/theory/inversion_theory.gd")
const Fingering = preload("res://src/theory/guitar_fingering.gd")
const Board = preload("res://src/fretboard/fretboard.gd")
const NeckOverview = preload("res://src/fretboard/neck_overview.gd")
const StringGroupKey = preload("res://src/ui/string_group_key.gd")
const P = preload("res://src/ui/instrument_theme.gd")

const FINGER_NAMES := ["", "食指", "中指", "無名指", "小指"]
const INVERSION_NAMES := ["原位", "第一轉位", "第二轉位", "第三轉位"]
const SHORT_INVERSIONS := ["原位", "一轉", "二轉", "三轉"]
const COMMON_QUALITIES := [0, 1, 6, 4, 5]
const MORE_QUALITIES := [10, 11, 8, 9, 2, 3, 7, 12, 13]
const NO_POSITION := Vector2i(-1, -1)
const BOARD_HEIGHTS := Vector2(290.0, 400.0) # Shortest and tallest single-row board.
const ROOMY_BOARD := 340.0 # Above this the practice panel shares the window too.
const WIDE_KEYS := 948 # Twelve 44 px roots, eleven 4 px gaps, a 14 px gutter and 362 px for strings.
const TABLET_KEYS := 664 # Also fits a 744 px iPad mini in portrait.
enum DisplayMode { NOTE, INTERVAL, BOTH }

var tone_player: Node
var mono_font: Font
var active := false
var string_count := 3
var first_string := 1
var fixed_count := false
var is_practicing := false
var lookup_snapshot := {}
var display_mode := DisplayMode.NOTE
var string_group_label := ""
var root_pc := 0
var chord_index := 0
var inversion := 0
var shapes: Array[Array] = []
var shape_index := 0
var selection: Array[Vector2i] = []
var tones: Array = []
var names: Array[String] = []
var last_position := NO_POSITION
var window_center := 0 # Fret picked on the overview; zero keeps the grip in view.
var rejected_selection: Array[Vector2i] = []
var feedback_pattern := ""
var revealed := true
var complete := false
var correct_count := 0
var mistakes := 0
var rng := RandomNumberGenerator.new()

var board: Control
var overview: Control
var advance: Timer
var root_buttons: Dictionary = {}
var quality_buttons: Dictionary = {}
var more_quality_button: Button
var extra_qualities: HFlowContainer
var count_buttons: Array[Button] = []
var string_group_buttons: Array[Button] = []
var inversion_buttons: Array[Button] = []
var display_buttons: Array[Button] = []
var finger_toggle: CheckButton
var settings: VBoxContainer
var selector_grid: GridContainer
var root_keys: GridContainer
var quality_keys: GridContainer
var region_controls: BoxContainer
var inversion_section: BoxContainer
var display_controls: HBoxContainer
var display_header: BoxContainer
var shell_detail: Label
var board_bar: HFlowContainer
var shape_pager: HBoxContainer
var footer: PanelContainer
var action_bar: BoxContainer
var practice_actions: HBoxContainer
var shape_info: Label
var practice_button: Button
var back_button: Button
var question: Label
var composition: Label
var formula_label: Label
var bass_label: Label
var info_row: HBoxContainer
var instruction: Label
var readout: Label
var feedback: Label
var stats: Label
var listen_button: Button
var reveal_button: Button
var retry_button: Button
var previous_shape_button: Button
var next_shape_button: Button
var shape_counter: Label
var next_button: Button


func _ready() -> void:
	rng.randomize()
	add_theme_constant_override("separation", 10)
	advance = Timer.new()
	advance.one_shot = true
	advance.wait_time = 1.6
	advance.timeout.connect(_next_question)
	add_child(advance)
	_build_controls()
	tone_player.playback_ended.connect(func() -> void:
		board.sounding.clear()
		board.queue_redraw()
	)
	resized.connect(_adapt_layout)
	# The board's height follows the window, which can change while this page keeps its width.
	get_viewport().size_changed.connect(_adapt_layout)
	visible = false


func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(parent: Container, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 44
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _control_group(row: Container, caption: String, caption_color: Color = P.MUTED) -> HBoxContainer:
	var group := HBoxContainer.new()
	group.add_theme_constant_override("separation", 5)
	row.add_child(group)
	group.add_child(_label(caption, 13, caption_color))
	return group


func _flow(parent: Container) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 4)
	parent.add_child(flow)
	return flow


func _section(parent: Container, caption: String) -> GridContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 5)
	parent.add_child(column)
	column.add_child(_label(caption, 14, P.MUTED))
	var keys := GridContainer.new()
	keys.columns = 6
	keys.add_theme_constant_override("h_separation", 4)
	keys.add_theme_constant_override("v_separation", 5)
	column.add_child(keys)
	return keys


func _setting_keys(parent: Container, caption: String, stretch: float) -> HBoxContainer:
	var section := BoxContainer.new()
	section.vertical = true
	section.alignment = BoxContainer.ALIGNMENT_BEGIN
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.size_flags_stretch_ratio = stretch
	section.add_theme_constant_override("separation", 5)
	parent.add_child(section)
	section.add_child(_label(caption, 14, P.MUTED))
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 4)
	section.add_child(keys)
	return keys


func _choice(parent: Container, caption: String, group: ButtonGroup, action: Callable) -> Button:
	var button := _button(parent, caption, action)
	button.toggle_mode = true
	button.button_group = group
	button.custom_minimum_size.x = 44
	button.add_theme_stylebox_override("hover_pressed", P.key(P.SCREEN, true))
	return button


func _panel_key(button: Button, fill := P.KEY) -> void:
	# Keep the entire hit area while fitting the longest note spellings.
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var style: StyleBoxFlat = P.key(fill) if state == "normal" else button.get_theme_stylebox(state).duplicate()
		style.content_margin_left = 4
		style.content_margin_right = 4
		button.add_theme_stylebox_override(state, style)


func _keys(parent: Container, captions: Array, action: Callable) -> Array[Button]:
	var buttons: Array[Button] = []
	var group := ButtonGroup.new()
	for index in captions.size():
		var button := _button(parent, captions[index], action.bind(index))
		button.toggle_mode = true
		button.button_group = group
		button.add_theme_stylebox_override("hover_pressed", P.key(P.SCREEN, true))
		buttons.append(button)
	return buttons


func _build_controls() -> void:
	settings = VBoxContainer.new()
	settings.add_theme_constant_override("separation", 10)
	add_child(settings)
	selector_grid = GridContainer.new()
	selector_grid.columns = 2
	selector_grid.add_theme_constant_override("h_separation", 14)
	selector_grid.add_theme_constant_override("v_separation", 10)
	settings.add_child(selector_grid)
	root_keys = _section(selector_grid, "根音")
	var root_group := ButtonGroup.new()
	for pc in range(12):
		var note := Theory.NOTE_NAMES[pc]
		var root_key := _choice(root_keys, note, root_group, _set_root.bind(pc))
		root_buttons[pc] = root_key
		_panel_key(root_key, P.KEY if note.length() == 1 else P.ACCIDENTAL)
		root_key.add_theme_font_size_override("font_size", 17)
	region_controls = BoxContainer.new()
	region_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector_grid.add_child(region_controls)
	count_buttons = _keys(_setting_keys(region_controls, "弦數", 0.39), ["3", "4", "5"], _set_count)
	for i in count_buttons.size():
		var button := count_buttons[i]
		_panel_key(button)
		button.add_theme_font_size_override("font_size", 17)
		button.custom_minimum_size = Vector2(44, 52)
		button.accessibility_name = "%d 條弦" % (i + 3)
		button.tooltip_text = button.accessibility_name
	var group_keys := _setting_keys(region_controls, "弦組", 0.61)
	var area_group := ButtonGroup.new()
	for first in range(1, 5):
		var key := StringGroupKey.new()
		key.toggle_mode = true
		key.button_group = area_group
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.add_theme_stylebox_override("hover_pressed", P.key(P.SCREEN, true))
		key.configure(first, 3)
		key.pressed.connect(_set_region.bind(first))
		group_keys.add_child(key)
		string_group_buttons.append(key)

	quality_keys = _section(selector_grid, "和弦種類")
	extra_qualities = _flow(quality_keys.get_parent())
	extra_qualities.visible = false
	var quality_group := ButtonGroup.new()
	for id in COMMON_QUALITIES + MORE_QUALITIES:
		var definition := Inversions.definition(id)
		var caption: String = {0: "大三", 1: "小三", 2: "dim", 3: "aug"}.get(id, definition.suffix)
		var key := _choice(quality_keys if id in COMMON_QUALITIES else extra_qualities, caption, quality_group, _set_quality.bind(id))
		if id in COMMON_QUALITIES:
			_panel_key(key)
		key.tooltip_text = definition.name + "　" + definition.formula
		quality_buttons[id] = key
	more_quality_button = _button(quality_keys, "更多", _toggle_more_qualities)
	_panel_key(more_quality_button, P.ACCIDENTAL)
	more_quality_button.custom_minimum_size.x = 44
	more_quality_button.toggle_mode = true
	more_quality_button.tooltip_text = "掛留、六和弦與其他變化和弦"

	var inversion_keys := _setting_keys(selector_grid, "轉位 · 最低音", 1.0)
	inversion_section = inversion_keys.get_parent()
	inversion_buttons = _keys(inversion_keys, INVERSION_NAMES, _set_inversion)
	for button in inversion_buttons:
		_panel_key(button)
		button.custom_minimum_size = Vector2(56, 52)
	var display := PanelContainer.new()
	display.add_theme_stylebox_override("panel", P.panel(P.SCREEN, Color("080e0b"), 6, 12))
	add_child(display)
	# The board moves when the selectors above wrap; its height then follows the room left.
	display.item_rect_changed.connect(_fit_board_height)
	item_rect_changed.connect(_fit_board_height)
	var screen := VBoxContainer.new()
	screen.add_theme_constant_override("separation", 6)
	display.add_child(screen)
	# Title row: what the chord is, and one key to hear it.
	display_header = BoxContainer.new()
	display_header.add_theme_constant_override("separation", 10)
	screen.add_child(display_header)
	var chord_info := _flow(display_header)
	chord_info.add_theme_constant_override("h_separation", 14)
	chord_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var identity := VBoxContainer.new()
	identity.add_theme_constant_override("separation", 0)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chord_info.add_child(identity)
	question = _label("", 24, P.SCREEN_INK)
	identity.add_child(question)
	bass_label = _label("", 15, P.ROOT)
	identity.add_child(bass_label)
	var theory := VBoxContainer.new()
	theory.alignment = BoxContainer.ALIGNMENT_CENTER
	theory.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	theory.add_theme_constant_override("separation", 2)
	chord_info.add_child(theory)
	composition = _label("", 16, P.TARGET)
	theory.add_child(composition)
	var degrees := HBoxContainer.new()
	degrees.add_theme_constant_override("separation", 14)
	theory.add_child(degrees)
	formula_label = _label("", 15, P.SCREEN_MUTED)
	degrees.add_child(formula_label)
	shell_detail = _label("", 15, P.SCREEN_INK)
	degrees.add_child(shell_detail)
	listen_button = _button(display_header, "試聽和弦", _listen)
	listen_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	listen_button.custom_minimum_size = Vector2(102, 48)
	listen_button.add_theme_stylebox_override("normal", P.key(P.ROOT))
	listen_button.add_theme_stylebox_override("hover", P.key(P.ROOT.lightened(0.13)))
	listen_button.add_theme_stylebox_override("pressed", P.key(P.ROOT.darkened(0.08), true))
	var play_focus := P.panel(Color.TRANSPARENT, P.INK, 4, 0)
	play_focus.set_border_width_all(2)
	listen_button.add_theme_stylebox_override("focus", play_focus)
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		listen_button.add_theme_color_override(state, P.INK)
	shape_info = _label("", 15, P.SCREEN_MUTED)
	shape_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.add_child(shape_info)
	# The strip appears only when the board below shows part of the neck.
	overview = NeckOverview.new()
	if mono_font:
		overview.add_theme_font_override("font", mono_font)
	overview.visible = false
	overview.fret_picked.connect(_move_window)
	screen.add_child(overview)
	board = Board.new()
	board.read_quiz = true
	board.nearby = false
	board.conceal_answers = true
	if mono_font:
		board.add_theme_font_override("font", mono_font)
	board.note_pressed.connect(_select_position)
	board.fret_window_changed.connect(_update_overview)
	screen.add_child(board)
	board.item_rect_changed.connect(_fit_board_height)
	board.custom_minimum_size = Vector2(0, 290)
	readout = _label("", 15, P.SCREEN_INK)
	readout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.add_child(readout)
	readout.resized.connect(_fit_board_height)
	# Under the board: other grips for this chord, and what the dots say.
	board_bar = _flow(screen)
	board_bar.add_theme_constant_override("h_separation", 16)
	board_bar.add_theme_constant_override("v_separation", 6)
	board_bar.resized.connect(_fit_board_height)
	shape_pager = HBoxContainer.new()
	shape_pager.add_theme_constant_override("separation", 8)
	board_bar.add_child(shape_pager)
	previous_shape_button = _button(shape_pager, "← 上個指法", _browse_shape.bind(-1))
	previous_shape_button.accessibility_name = "上個指法"
	shape_counter = _label("", 14, P.SCREEN_MUTED)
	shape_pager.add_child(shape_counter)
	next_shape_button = _button(shape_pager, "下個指法 →", _browse_shape.bind(1))
	next_shape_button.accessibility_name = "下個指法"
	display_controls = _control_group(board_bar, "指板標示", P.SCREEN_MUTED)
	display_buttons = _keys(display_controls, ["音名", "音程", "兩者"], _set_display_mode)
	display_buttons[DisplayMode.INTERVAL].tooltip_text = "以和弦根音為基準。R 是根音，m3 是小三度。"
	display_buttons[DisplayMode.BOTH].tooltip_text = "圓點上行顯示音名，下行顯示相對於和弦根音的音程。"
	for button in display_buttons:
		for state in ["pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(state, P.key(P.TARGET, true))
			button.add_theme_color_override("font_%s_color" % state, P.INK)
	display_buttons[display_mode].set_pressed_no_signal(true)
	finger_toggle = CheckButton.new()
	finger_toggle.text = "顯示指法"
	finger_toggle.tooltip_text = "在按弦圓點旁標示建議使用的手指"
	finger_toggle.custom_minimum_size.y = 44
	finger_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		finger_toggle.add_theme_stylebox_override(state, P.key(P.KEY, false))
	finger_toggle.toggled.connect(func(_enabled: bool) -> void: _refresh())
	board_bar.add_child(finger_toggle)

	# The lower panel belongs to practice: its entry keys, then feedback while answering.
	footer = PanelContainer.new()
	footer.add_theme_stylebox_override("panel", P.panel(P.CASE, P.LINE, 5, 12))
	add_child(footer)
	footer.resized.connect(_fit_board_height)
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 6)
	footer.add_child(controls)
	info_row = HBoxContainer.new()
	controls.add_child(info_row)
	instruction = _label("", 15, P.INK)
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_row.add_child(instruction)
	stats = _label("", 13, P.MUTED)
	info_row.add_child(stats)
	feedback = _label("", 15, P.INFO)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.add_child(feedback)
	action_bar = BoxContainer.new()
	action_bar.add_theme_constant_override("separation", 8)
	controls.add_child(action_bar)
	practice_actions = HBoxContainer.new()
	practice_actions.add_theme_constant_override("separation", 8)
	action_bar.add_child(practice_actions)
	practice_actions.add_child(_label("自我練習", 13, P.MUTED))
	reveal_button = _button(practice_actions, "遮住位置", _toggle_reference)
	practice_button = _button(practice_actions, "用這個練習", _enter_practice)
	back_button = _button(practice_actions, "← 返回查閱", _leave_practice)
	var actions := HFlowContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("h_separation", 8)
	action_bar.add_child(actions)
	retry_button = _button(actions, "重練本題", _start_question)
	next_button = _button(actions, "下一題・換根音 →", _next_question)
	next_button.tooltip_text = "保留弦組、和弦種類與轉位，換一個根音。"
	next_button.add_theme_stylebox_override("normal", P.key(P.ROOT))
	next_button.add_theme_stylebox_override("hover", P.key(P.ROOT.lightened(0.08)))


func _adapt_layout() -> void:
	# A wide GridContainer holds its previous minimum until the break point
	# is applied. Look at the viewport too when rotating into portrait.
	var width := _selector_width()
	var stacked := width < TABLET_KEYS
	var portrait := not stacked and width < WIDE_KEYS
	var short_landscape := width >= WIDE_KEYS and get_viewport_rect().size.y < 740
	selector_grid.columns = 1 if stacked else 2
	# Reserve space for all four string groups. Switching between 3, 4 and 5
	# strings must not move any of the other controls under the player's hand.
	region_controls.custom_minimum_size.x = 0 if stacked else 362
	root_keys.columns = 12 if width >= WIDE_KEYS else 6
	var key_height := 44 if stacked or portrait or short_landscape else 52
	for key: Button in root_keys.get_children():
		key.custom_minimum_size.y = key_height
	for key: Button in quality_keys.get_children():
		key.custom_minimum_size.y = key_height
	region_controls.vertical = stacked
	region_controls.add_theme_constant_override("separation", 5 if stacked else 10)
	for key in count_buttons + string_group_buttons:
		key.custom_minimum_size.y = 93 if portrait else 52
	# In a short Safari window keep the controls within reach. The text
	# transcript of the grip can follow them, below the fold if needed.
	var screen := board.get_parent()
	var last := screen.get_child_count() - 1
	var readout_index := last if short_landscape else last - 1
	if readout.get_index() != readout_index:
		screen.move_child(readout, readout_index)
	for section: BoxContainer in [region_controls.get_child(0), region_controls.get_child(1), inversion_section]:
		section.vertical = not stacked
		section.add_theme_constant_override("separation", 8 if stacked else 5)
		var label: Label = section.get_child(0)
		label.custom_minimum_size.x = 30 if stacked else 0
	_update_more_caption()
	_update_bass_keys()
	display_header.vertical = width < 480
	listen_button.size_flags_horizontal = Control.SIZE_FILL if display_header.vertical else Control.SIZE_SHRINK_END
	question.add_theme_font_size_override("font_size", 18 if width < 480 else (21 if width < 800 else 24))
	# Narrow screens keep the pager to its arrows so the label switches share the row.
	var compact := width < 800
	previous_shape_button.text = "←" if compact else "← 上個指法"
	next_shape_button.text = "→" if compact else "下個指法 →"
	for arrow: Button in [previous_shape_button, next_shape_button]:
		arrow.custom_minimum_size.x = 48 if compact else 0
	action_bar.vertical = width < 560
	_fit_board_height()


func _selector_width() -> float:
	# 16 px outer margin and 18 px casing on each side, plus an 8 px scrollbar.
	return minf(size.x, get_viewport_rect().size.x - 76.0)


## A taller window gives the board taller rows, as long as the label switches stay in view.
func _fit_board_height() -> void:
	if not is_visible_in_tree() or board.size.y <= 0:
		return
	var top := board.global_position.y
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			top += ancestor.scroll_vertical
			break
		ancestor = ancestor.get_parent()
	# Only sizes that do not depend on the board's own height, so one pass settles it.
	var free := get_viewport_rect().size.y - top
	var transcript_first := readout.get_index() < board_bar.get_index()
	var below_board := board_bar.size.y + 18.0 + (readout.size.y + 6 if transcript_first else 0.0)
	# Prefer showing the practice panel as well; give it up before the board gets cramped.
	var height := free - below_board - footer.size.y - 40.0
	if height < ROOMY_BOARD:
		height = free - below_board - 6.0
	board.set_single_bank_height(clampf(height, BOARD_HEIGHTS.x, BOARD_HEIGHTS.y))


func set_active(value: bool) -> void:
	if active == value:
		return
	active = value
	if not active:
		board.set_position_feedback(NO_POSITION, "")
		advance.stop()
		tone_player.stop()
	visible = value
	if active:
		_start_question(shape_index)


## A dedicated instance keeps the chord explorer's settings and score separate.
func start_lesson(config: Dictionary) -> void:
	root_pc = config.root
	chord_index = config.kind
	string_count = config.count
	first_string = config.first
	inversion = config.inversion
	correct_count = 0
	mistakes = 0
	fixed_count = true
	is_practicing = true
	active = true
	show()
	back_button.text = "修改練習或換影片"
	_start_question()


func _set_root(value: int) -> void:
	if root_pc != value:
		root_pc = value
		_start_question()


func _set_quality(id: int) -> void:
	if chord_index != id:
		chord_index = id
		if not fixed_count:
			string_count = Inversions.definition(id).full_tones.size()
		if not Inversions.supports_count(id, string_count):
			string_count = 4
		_start_question()


func _toggle_more_qualities() -> void:
	extra_qualities.visible = not extra_qualities.visible
	_update_more_caption()


func _update_more_caption() -> void:
	var compact := _selector_width() < WIDE_KEYS
	# The closed key stands in for the selected quality when the drawer is hidden.
	more_quality_button.set_pressed_no_signal(extra_qualities.visible or chord_index in MORE_QUALITIES)
	if extra_qualities.visible:
		more_quality_button.text = "收合" if compact else "收合 −"
	elif chord_index in MORE_QUALITIES:
		more_quality_button.text = quality_buttons[chord_index].text + ("" if compact else "  更多")
	else:
		more_quality_button.text = "更多" if compact else "更多和弦 ＋"
	more_quality_button.add_theme_font_size_override("font_size", 13 if compact and more_quality_button.text.length() > 4 else 15)
	more_quality_button.accessibility_name = "收合和弦種類" if extra_qualities.visible else "更多和弦種類，已選 " + quality_buttons[chord_index].text


func _update_bass_keys() -> void:
	var width := _selector_width()
	var stacked := width < TABLET_KEYS
	inversion_section.get_child(0).text = "轉位" if stacked else "轉位 · 最低音"
	for i in inversion_buttons.size():
		var key := inversion_buttons[i]
		key.custom_minimum_size = Vector2(48, quality_buttons[0].custom_minimum_size.y)
		var title: String = SHORT_INVERSIONS[i] if width < 1060 else INVERSION_NAMES[i]
		if not stacked and i < names.size():
			title += "  " + names[i]
		key.text = title


func _set_count(index: int) -> void:
	fixed_count = true
	if string_count != index + 3:
		string_count = index + 3
		_start_question()


func _set_region(first: int) -> void:
	fixed_count = true
	if first_string != first:
		first_string = first
		_start_question()


func _set_inversion(index: int) -> void:
	if inversion != index:
		inversion = index
		_start_question()


func _enter_practice() -> void:
	if is_practicing or shapes.is_empty():
		return
	lookup_snapshot = {
		"root": root_pc, "chord": chord_index, "count": string_count,
		"first": first_string, "fixed": fixed_count, "inversion": inversion,
		"shape": shape_index, "revealed": revealed, "display": display_mode,
	}
	is_practicing = true
	revealed = false
	_start_question(shape_index)


func _leave_practice() -> void:
	if lesson_edit_requested.has_connections():
		lesson_edit_requested.emit()
	else:
		return_to_lookup()


func return_to_lookup() -> void:
	if not is_practicing:
		return
	is_practicing = false
	root_pc = lookup_snapshot.root
	chord_index = lookup_snapshot.chord
	string_count = lookup_snapshot.count
	first_string = lookup_snapshot.first
	fixed_count = lookup_snapshot.fixed
	inversion = lookup_snapshot.inversion
	revealed = lookup_snapshot.revealed
	display_mode = lookup_snapshot.display
	var saved_shape: int = lookup_snapshot.shape
	lookup_snapshot.clear()
	_start_question(saved_shape)


func _start_question(preferred_shape: int = 0) -> void:
	advance.stop()
	tone_player.stop()
	selection.clear()
	last_position = NO_POSITION
	window_center = 0
	complete = false
	if is_practicing:
		revealed = false
	first_string = mini(first_string, 7 - string_count)
	var chord := Inversions.definition(chord_index)
	tones = chord.full_tones
	names = Inversions.note_names(chord_index, root_pc)
	_update_bass_keys()
	var available := Inversions.playable_inversions(chord_index, root_pc, string_count, first_string)
	if inversion not in available:
		inversion = available.front() if not available.is_empty() else 0
	shapes = Inversions.span_voicings(chord_index, root_pc, inversion, string_count, first_string)
	shape_index = clampi(preferred_shape, 0, maxi(0, shapes.size() - 1))
	board.active_rows.assign(Inversions.span_rows(string_count, first_string))
	board.audition_all_rows = not is_practicing
	var numbers := PackedStringArray()
	for i in range(first_string, first_string + string_count):
		numbers.append(str(i))
	string_group_label = "・".join(numbers) + " 弦"
	for pc: int in root_buttons:
		root_buttons[pc].set_pressed_no_signal(pc == root_pc)
	for id: int in quality_buttons:
		quality_buttons[id].set_pressed_no_signal(id == chord_index)
	_update_more_caption()
	for i in count_buttons.size():
		count_buttons[i].disabled = not Inversions.supports_count(chord_index, i + 3)
		count_buttons[i].set_pressed_no_signal(i + 3 == string_count)
	for i in string_group_buttons.size():
		var key = string_group_buttons[i]
		key.visible = i + string_count <= 6
		key.configure(i + 1, string_count)
		key.custom_minimum_size.y = count_buttons[0].custom_minimum_size.y
		key.set_pressed_no_signal(i + 1 == first_string)
	for i in inversion_buttons.size():
		var button := inversion_buttons[i]
		button.visible = i < tones.size()
		if not button.visible:
			continue
		button.disabled = i not in available
		var slash: String = names[0] + chord.suffix + ("/" + names[i] if i else "")
		button.accessibility_name = "%s，%s，最低音 %s" % [INVERSION_NAMES[i], slash, names[i]]
		button.tooltip_text = "%s　最低音 %s" % [slash, names[i]]
		if button.disabled:
			button.tooltip_text += "　此弦組與配置無可用按法"
		button.set_pressed_no_signal(i == inversion)
		if i == inversion:
			question.text = "%s　%s · %d–%d\u00a0弦" % [slash, INVERSION_NAMES[i], first_string, first_string + string_count - 1]
	composition.text = "組成音  %s" % " · ".join(names)
	formula_label.text = "音級  %s" % chord.formula
	bass_label.text = "● 最低音  %s（%s）" % [names[inversion], Inversions.degree_name(chord_index, inversion)]
	instruction.text = "在 %s各選一個位置，以 %s 為最低音。" % [string_group_label, names[inversion]]
	_set_feedback("從任一條亮起的弦開始。再點一次可取消，同弦另一品可換音。", P.INFO)
	if revealed and not shapes.is_empty():
		_show_shape()
	else:
		_refresh()


func _next_question() -> void:
	if not active or not is_practicing:
		return
	var offset := rng.randi_range(1, 11)
	for i in range(11):
		var candidate := (root_pc + 1 + (offset - 1 + i) % 11) % 12
		if inversion in Inversions.playable_inversions(chord_index, candidate, string_count, first_string):
			root_pc = candidate
			_start_question()
			return


func _set_display_mode(index: int) -> void:
	if display_mode == index:
		return
	display_mode = index
	_refresh()


func _set_feedback(value: String, color: Color) -> void:
	board.set_position_feedback(NO_POSITION, "")
	rejected_selection.clear()
	feedback_pattern = value
	_refresh_feedback()
	feedback.add_theme_color_override("font_color", color)


func _refresh_feedback() -> void:
	if not rejected_selection.is_empty():
		var reason := _selection_error(last_position, rejected_selection)
		board.set_position_feedback(last_position, reason.brief)
		feedback.text = reason.detail
	elif feedback_pattern.contains("{bass}"):
		feedback.text = feedback_pattern.replace("{bass}", _pitch_caption(root_pc + int(tones[inversion])))
	else:
		feedback.text = feedback_pattern


func _shape_for(partial: Array[Vector2i]) -> int:
	for index in shapes.size():
		if partial.all(func(position: Vector2i) -> bool: return shapes[index].has(position)):
			return index
	return -1


func _tone_index(position: Vector2i) -> int:
	return tones.find(posmod(Theory.midi(position) - root_pc, 12))


func _pitch_labels(midi: int) -> PackedStringArray:
	var interval := Inversions.interval_label(chord_index, root_pc, midi)
	if display_mode == DisplayMode.INTERVAL:
		return PackedStringArray([interval])
	var distance := posmod(midi - root_pc, 12)
	var degree := tones.find(distance)
	var note: String
	if degree >= 0:
		note = names[degree]
	else:
		var root := Vector2i(5, posmod(root_pc - Theory.OPEN_MIDI[5], 12))
		note = Theory.spelled_note(root, distance, Theory.INTERVALS[distance].letter_steps)
	return PackedStringArray([note, interval] if display_mode == DisplayMode.BOTH else [note])


func _pitch_caption(midi: int) -> String:
	return " / ".join(_pitch_labels(midi))


func _selection_error(position: Vector2i, proposed: Array[Vector2i]) -> Dictionary[String, String]:
	var degree := _tone_index(position)
	var clicked := _pitch_caption(Theory.midi(position))
	if degree < 0:
		return {
			"brief": "%s 不在和弦裡" % clicked,
			"detail": "%s 不在本題的組成音裡，請再試一品。" % clicked,
		}
	if string_count == 3 and tones.size() == 4 and degree == 2:
		return {
			"brief": "這個三音按法省略五度 %s" % names[degree],
			"detail": "三弦配置省略五度 %s，請選根音、三度或%s。" % [clicked, Inversions.degree_name(chord_index, 3)],
		}
	var lowest := position
	var frets: Array[int] = []
	var occupied_rows: Array[int] = []
	for other in proposed:
		occupied_rows.append(other.x)
		if other != position and _tone_index(other) == degree and string_count <= tones.size():
			return {
				"brief": "第 %d 弦已選了 %s" % [other.x + 1, names[degree]],
				"detail": "%d 弦已選了 %s。每個組成音各用一次，試試其他和弦音。" % [other.x + 1, clicked],
			}
		if Theory.midi(other) < Theory.midi(lowest):
			lowest = other
		if other.y > 0:
			frets.append(other.y)
	var bass := names[inversion]
	var bass_caption := _pitch_caption(root_pc + int(tones[inversion]))
	# Once every unused string starts above this pitch, later choices cannot change the bass.
	var could_add_lower: bool = board.active_rows.any(func(row: int) -> bool:
		return row not in occupied_rows and Theory.OPEN_MIDI[row] < Theory.midi(lowest)
	)
	if not could_add_lower and _tone_index(lowest) != inversion:
		return {
			"brief": "%s 會是最低音，本題需 %s" % [names[_tone_index(lowest)], bass],
			"detail": "%s 是和弦音，但這組指法的最低音會是 %s。%s的最低音要是 %s（%s）。" % [
				clicked, _pitch_caption(Theory.midi(lowest)), INVERSION_NAMES[inversion], bass_caption, Inversions.degree_name(chord_index, inversion)],
		}
	if not frets.is_empty() and int(frets.max()) - int(frets.min()) > Theory.LOCAL_RADIUS:
		return {
			"brief": "%d 到 %d 品超過 4 品跨度" % [frets.min(), frets.max()],
			"detail": "目前要按 %d 到 %d 品，超過 4 品的跨度。試試同音的另一個位置。" % [frets.min(), frets.max()],
		}
	return {
		"brief": "%s 是和弦音，這裡配不出 %s 低音的指法" % [names[degree], bass],
		"detail": "%s 是和弦音，但這個位置無法與其他弦組成最低音為 %s 的完整指法。" % [clicked, bass_caption],
	}


func _select_position(position: Vector2i) -> void:
	if not active or not Theory.is_position_valid(position):
		return
	if is_practicing and not board.active_rows.has(position.x):
		if not complete and not revealed:
			_set_feedback("本題使用 %s。請點亮起的弦。" % string_group_label, P.INFO)
			board.set_position_feedback(position, "本題使用第 %d 至 %d 弦" % [first_string, first_string + string_count - 1])
		return
	last_position = position
	_play([position], true)
	if not is_practicing or complete or revealed:
		_refresh()
		return
	if selection.has(position):
		selection.erase(position)
		_set_feedback("已移除 %d 弦的音，可以重新選品。" % (position.x + 1), P.INFO)
	else:
		var proposed: Array[Vector2i] = []
		for selected in selection:
			if selected.x != position.x:
				proposed.append(selected)
		proposed.append(position)
		var match_index := _shape_for(proposed)
		if match_index < 0:
			mistakes += 1
			rejected_selection.assign(proposed)
			feedback.add_theme_color_override("font_color", P.ERROR)
		else:
			selection.assign(proposed)
			selection.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x > b.x)
			if selection.size() == string_count:
				shape_index = match_index
				complete = true
				correct_count += 1
				_set_feedback("答對了！最低音是 {bass}（%s），即將進入下一題。" % Inversions.degree_name(chord_index, inversion), P.SUCCESS)
				advance.start()
			else:
				_set_feedback("已選 %d / %d 音，請繼續補齊其他弦。" % [selection.size(), string_count], P.INFO)
	_refresh()


func _play(positions: Array, highlight: bool) -> void:
	var pitches: Array[int] = []
	for position: Vector2i in positions:
		pitches.append(Theory.midi(position))
	board.sounding.clear()
	if tone_player.play_notes(pitches) and highlight:
		board.sounding.assign(positions)
	board.queue_redraw()


func _listen() -> void:
	if not active or shapes.is_empty():
		return
	if not is_practicing and revealed and window_center > 0:
		_move_window(0)
	if complete:
		advance.stop()
		_set_feedback("已保留這題。可以再聽、切換指法或按下一題。", P.SUCCESS)
	if selection.is_empty():
		_play(shapes[shape_index], false)
	else:
		_play(selection, true)


func _toggle_reference() -> void:
	if shapes.is_empty():
		return
	advance.stop()
	if revealed:
		revealed = false
		_start_question(shape_index)
		return
	revealed = true
	if not selection.is_empty():
		shape_index = maxi(0, _shape_for(selection))
	_show_shape()


func _browse_shape(step: int) -> void:
	if not active or not (revealed or complete) or shapes.size() < 2:
		return
	advance.stop()
	shape_index = posmod(shape_index + step, shapes.size())
	_show_shape()


func _show_shape() -> void:
	tone_player.stop()
	selection.assign(shapes[shape_index])
	last_position = NO_POSITION
	window_center = 0
	_set_feedback("橘色為最低音 {bass}（%s）。可點選各弦試聽，或播放整個指法。" % Inversions.degree_name(chord_index, inversion), P.INFO)
	_refresh()


## The overview strip asks for another part of the neck.
func _move_window(fret: int) -> void:
	if window_center != fret:
		window_center = fret
		_refresh()


func _update_overview() -> void:
	overview.visible = board.window_enabled and not board.shows_whole_neck()
	if overview.visible:
		var grip := {}
		for position: Vector2i in board.markers:
			grip[position] = board.markers[position].color
		overview.show_window(board.first_fret, board._last_fret(), grip)


func _describe_voicing(showing_shape: bool) -> String:
	if string_count == 3 and tones.size() == 4:
		return "三弦配置省略五度 %s，保留根音、三度與%s。" % [names[2], Inversions.degree_name(chord_index, 3)]
	var details := PackedStringArray()
	var extra := string_count - tones.size()
	if extra > 0:
		details.append("%d 條弦 · %d 個和弦音" % [string_count, tones.size()])
		if showing_shape:
			var counts := PackedInt32Array()
			counts.resize(tones.size())
			for position in selection:
				counts[_tone_index(position)] += 1
			var repeated := PackedStringArray()
			for i in counts.size():
				if counts[i] > 1:
					repeated.append("%s（%s）佔 %d 條弦" % [names[i], Inversions.degree_name(chord_index, i), counts[i]])
			details.append("、".join(repeated))
		else:
			details.append("另有 %d 個弦位重複和弦音" % extra)
	if not Inversions.supports_count(chord_index, 3):
		details.append("保留變化五度 %s" % names[2])
	return "　｜　".join(details)


func _refresh() -> void:
	board.named_positions.assign(selection)
	board.note_labels.clear()
	board.secondary_labels.clear()
	board.finger_labels.clear()
	board.markers.clear()
	if last_position != NO_POSITION and not board.named_positions.has(last_position):
		board.named_positions.append(last_position)
	for position: Vector2i in board.named_positions:
		var labels := _pitch_labels(Theory.midi(position))
		board.note_labels[position] = labels[0]
		if labels.size() > 1:
			board.secondary_labels[position] = labels[1]
	var bass_midi := 128
	for position in selection:
		if _tone_index(position) == inversion:
			bass_midi = mini(bass_midi, Theory.midi(position))
	for position in selection:
		var color := P.ROOT if Theory.midi(position) == bass_midi else P.TARGET
		board.markers[position] = {"text": board.note_labels[position], "color": color}
	board.queue_redraw()
	var showing_shape := (complete or revealed) and not shapes.is_empty()
	# Lookup zooms on the grip. Recall keeps the whole neck, so the view never hints at the answer.
	var zoom := showing_shape and not is_practicing
	board.set_fret_window(zoom, shapes[shape_index] if zoom else [], window_center if zoom else 0)
	_update_overview()
	finger_toggle.disabled = not showing_shape
	var fingers: Array[int] = []
	if showing_shape:
		fingers = Fingering.fingers(shapes[shape_index])
	shape_info.text = _describe_voicing(showing_shape)
	var shell := string_count == 3 and tones.size() == 4 and Inversions.supports_count(chord_index, 3)
	shell_detail.visible = shell and not is_practicing
	shell_detail.text = "省略五度 " + names[2] if shell else ""
	shell_detail.tooltip_text = shape_info.text
	shape_info.visible = not shape_info.text.is_empty() and not shell_detail.visible
	var entries := PackedStringArray()
	for row: int in board.active_rows:
		var slot := "%d 弦  —" % (row + 1)
		for position in selection:
			if position.x == row:
				var fret := "空弦" if position.y == 0 else "%d 品" % position.y
				slot = "%d 弦 %s  %s" % [row + 1, fret, _pitch_caption(Theory.midi(position))]
				if showing_shape and position.y > 0 and finger_toggle.button_pressed:
					var finger: String = FINGER_NAMES[fingers[shapes[shape_index].find(position)]]
					board.finger_labels[position] = finger
				break
		entries.append(slot)
	readout.text = "   ｜   ".join(entries)
	_refresh_feedback()
	stats.text = "答對 %d 題　錯點 %d 次" % [correct_count, mistakes]
	listen_button.text = "試聽和弦" if showing_shape or selection.is_empty() else "播放已選音"
	listen_button.disabled = shapes.is_empty()
	reveal_button.text = "遮住位置" if revealed else "查看位置"
	reveal_button.visible = not complete
	practice_button.visible = not is_practicing
	practice_button.disabled = shapes.is_empty()
	back_button.visible = is_practicing
	settings.visible = not is_practicing
	info_row.visible = is_practicing
	instruction.visible = is_practicing and not showing_shape
	stats.visible = is_practicing
	feedback.visible = is_practicing
	next_button.visible = is_practicing
	retry_button.visible = is_practicing and (complete or revealed)
	previous_shape_button.disabled = shapes.size() <= 1
	next_shape_button.disabled = previous_shape_button.disabled
	shape_counter.visible = showing_shape
	shape_pager.visible = showing_shape
	shape_counter.text = "指法 %d / %d" % [shape_index + 1, shapes.size()]
	for i in display_buttons.size():
		display_buttons[i].set_pressed_no_signal(i == display_mode)
