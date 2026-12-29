extends VBoxContainer
## Start a playable drill from the learner’s reviewed lesson settings.
const Board = preload("res://src/fretboard/fretboard.gd")
const Theory = preload("res://src/theory/fretboard_theory.gd")
const Chords = preload("res://src/theory/inversion_theory.gd")
const P = preload("res://src/ui/instrument_theme.gd")
const TutorialEditor = preload("res://src/trainer/tutorial_editor.gd")
const InversionPractice = preload("res://src/trainer/inversion_practice.gd")
const TOPICS := ["大三和弦琶音", "小三和弦琶音"]

var tone_player: Node
var mono_font: Font
var editor := TutorialEditor.new()
var exercise := VBoxContainer.new()
var lesson_inversions: InversionPractice
var playing := {}
var question := Label.new()
var feedback := Label.new()
var board := Board.new()
var demo := Timer.new()
var advance := Timer.new()
var demo_step := 0
var question_index := 0
var step := 0
var shape: Array = []
var names: Array[String] = []


func _button(parent: Container, caption: String, action: Callable) -> Button:
	var key := Button.new()
	key.text = caption
	key.custom_minimum_size.y = 44
	parent.add_child(key)
	key.pressed.connect(action)
	return key


func _ready() -> void:
	hide()
	add_child(editor)
	editor.start_requested.connect(_start)
	editor.preview_requested.connect(_preview)
	editor.preview_changed.connect(func() -> void:
		if editor.is_visible_in_tree():
			_stop()
	)
	add_child(exercise)
	exercise.hide()
	exercise.add_theme_constant_override("separation", 8)
	for label in [question, feedback]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_color_override("font_color", P.INK)
	question.add_theme_font_size_override("font_size", 20)
	exercise.add_child(question)
	exercise.add_child(feedback)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", P.panel(P.SCREEN, P.LINE, 5, 10))
	exercise.add_child(panel)
	board.read_quiz = true
	board.nearby = false
	board.conceal_answers = true
	panel.add_child(board)
	board.note_pressed.connect(_answer)
	var actions := HFlowContainer.new()
	exercise.add_child(actions)
	_button(actions, "試聽琶音", _listen)
	_button(actions, "下一題", _next)
	_button(actions, "開啟原影片", _open_video)
	_button(actions, "修改練習或換影片", _edit)
	for timer in [demo, advance]:
		timer.one_shot = true
		add_child(timer)
	demo.timeout.connect(_demo_note)
	advance.timeout.connect(_next)


func set_active(value: bool) -> void:
	if not value and visible:
		_stop()
	visible = value
	if lesson_inversions and playing.get("mode") == "inversion":
		lesson_inversions.set_active(value)
	if value and exercise.visible and not shape.is_empty() and step == shape.size():
		advance.start(1.6)


func _start(config: Dictionary) -> void:
	_stop()
	playing = config.duplicate()
	editor.hide()
	if playing.mode == "inversion":
		if not lesson_inversions:
			lesson_inversions = InversionPractice.new()
			lesson_inversions.tone_player = tone_player
			lesson_inversions.mono_font = mono_font
			add_child(lesson_inversions)
			lesson_inversions.lesson_edit_requested.connect(_edit)
			_button(lesson_inversions.practice_actions, "開啟原影片", _open_video)
		lesson_inversions.start_lesson(playing)
	else:
		exercise.show()
		question_index = 0
		_load_question()


func _preview(config: Dictionary) -> void:
	if not editor.is_visible_in_tree() or editor.preview_button.disabled:
		return
	_stop()
	if config.mode == "arpeggio":
		shape = _ascending_shape(config.kind, config.root, config.first)
		_listen()
		return
	var candidates := Chords.span_voicings(config.kind, config.root, config.inversion, config.count, config.first)
	if not candidates.is_empty():
		var pitches: Array[int] = []
		for position in candidates.front():
			pitches.append(Theory.midi(position))
		tone_player.play_notes(pitches)


func _open_video() -> void:
	if playing.has("url"):
		OS.shell_open(playing.url)


func _edit() -> void:
	_stop()
	if lesson_inversions:
		lesson_inversions.set_active(false)
	playing.clear()
	exercise.hide()
	editor.show()


func _stop() -> void:
	demo.stop()
	advance.stop()
	tone_player.stop()


func _next() -> void:
	if not is_visible_in_tree() or not exercise.visible:
		return
	question_index += 1
	_load_question()


func _load_question() -> void:
	_stop()
	step = 0
	var first := (int(playing.first) - 1 + question_index) % 4 + 1
	@warning_ignore("integer_division")
	var root_pc := (int(playing.root) + question_index / 4 * 7) % 12
	var topic: int = playing.kind
	names = Chords.note_names(topic, root_pc)
	shape = _ascending_shape(topic, root_pc, first)
	board.active_rows.assign(Chords.span_rows(3, first))
	board.focus_voicing(shape)
	board.markers.clear()
	board.queue_redraw()
	question.text = "%s%s · %d–%d 弦" % [names[0], TOPICS[topic], first, first + 2]
	_prompt()


static func _ascending_shape(topic: int, root_pc: int, first: int) -> Array:
	for candidate in Chords.span_voicings(topic, root_pc, 0, 3, first):
		var bass := Theory.midi(candidate[0])
		var third := Theory.midi(candidate[1])
		var fifth := Theory.midi(candidate[2])
		if third - bass == Chords.definition(topic).full_tones[1] and fifth - bass == 7:
			return candidate
	return []


func _prompt() -> void:
	feedback.add_theme_color_override("font_color", P.INK)
	feedback.text = "%s　｜　第 %d 弦找 %s（%d/3）" % [" → ".join(names), shape[step].x + 1, names[step], step + 1]


func _answer(position: Vector2i) -> void:
	if not is_visible_in_tree() or not exercise.visible or step >= shape.size():
		return
	demo.stop()
	_play_note(position)
	if position != shape[step]:
		_prompt()
		feedback.text = "再試一次。 " + feedback.text
		return
	board.markers[position] = {"text": names[step], "color": P.ROOT if step == 0 else P.TARGET}
	board.queue_redraw()
	step += 1
	if step == shape.size():
		feedback.add_theme_color_override("font_color", P.SUCCESS)
		feedback.text = "答對了！  " + " → ".join(names)
		advance.start(1.6)
	else:
		_prompt()


func _listen() -> void:
	demo.stop()
	demo_step = 0
	if not shape.is_empty():
		_demo_note()


func _demo_note() -> void:
	_play_note(shape[demo_step])
	demo_step += 1
	if demo_step < shape.size():
		demo.start(0.45)


func _play_note(position: Vector2i) -> void:
	var pitches: Array[int] = [Theory.midi(position)]
	tone_player.play_notes(pitches)
