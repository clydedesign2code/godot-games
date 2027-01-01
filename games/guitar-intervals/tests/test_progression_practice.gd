extends SceneTree
## Real button and fret input, player signals and layout of lesson 3.

const Trainer = preload("res://src/trainer/trainer.tscn")
const Theory = preload("res://src/theory/fretboard_theory.gd")
const CYCLE := [[60,64,67], [60,65,69], [59,62,67], [60,64,67]]
var practice: Node
var app: Control
var page: Control
var checks := 0
var failed := 0
var pitches: Array = []
var capture_dir := ""


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_dir = argument.trim_prefix("--capture-dir=")
	create_timer(120).timeout.connect(func() -> void:
		push_error("Progression lesson timed out")
		quit(2)
	)
	_run.call_deferred()


func expect(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(detail)


func frames(n := 4) -> void:
	for i in n:
		await process_frame


func tap(key: Control, point := Vector2.INF) -> void:
	if point == Vector2.INF:
		point = key.size * 0.5
	if not root.get_visible_rect().has_point(key.global_position + point):
		app.page_scroll.ensure_control_visible(key)
		await frames()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = key.global_position + point
		root.push_input(event, true)
	await frames()


func pick(point: Vector2i) -> void:
	await tap(page.board, page.board.cell_center(point))


func picture(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await frames()
	RenderingServer.force_draw(false)
	DirAccess.make_dir_recursive_absolute(capture_dir)
	expect(root.get_texture().get_image().save_png(capture_dir.path_join(name + ".png")) == OK, "Save " + name)


func layout(size: Vector2i) -> void:
	root.size = size
	app.page_scroll.scroll_vertical = 0
	await frames(9)
	var view := root.get_visible_rect()
	var keys: Array = [app.mute_button, page.together, page.in_order, page.board, page.identity, page.explanation,
		practice.key_down, practice.key_up, practice.key_name, practice.shift, practice.preview, practice.fingers,
		practice.slower, practice.faster, practice.advance, practice.loop]
	keys.append_array(page.lesson_buttons + page.group_buttons + practice.pattern_keys + practice.chord_keys)
	var window: int = page.board.first_fret
	var fixed: Rect2 = page.board.get_global_rect()
	for i in practice.chords().size():
		practice._select_chord(i)
		await frames()
		for control: Control in keys:
			if not control.is_visible_in_tree():
				continue
			var rect := control.get_global_rect()
			var desc := str(control.accessibility_name, control, " at ", size, " ", rect)
			expect(rect.position.x >= 0 and rect.end.x <= view.size.x, "Overflow " + desc)
			if control is BaseButton:
				expect(rect.size.x >= 44 and rect.size.y >= 44, "Too small " + desc)
			if size.x >= 720 or (size.y >= 780 and size.x >= 360):
				expect(rect.end.y <= view.size.y, "Below fold " + desc)
		expect(page.board.get_global_rect() == fixed and page.board.first_fret == window, "Chord change moved neck at %s" % size)
		for point: Vector2i in page.shape + practice.following().shape:
			var center: Vector2 = page.board.cell_center(point)
			expect(center.x >= 0 and page.board._position_at(center) == point, "Current and next note visible at %s" % size)
		if i == 0:
			print("Layout ",size," board ",fixed," loop ",practice.loop.get_global_rect())
			await picture("progression-%dx%d" % [size.x, size.y])


func _run() -> void:
	root.size = Vector2i(820,1048)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	app = Trainer.instantiate()
	root.add_child(app)
	await frames()
	page = app.guided_lesson
	practice = page.progression
	app.tone_player.playback_started.connect(func(midi: Array[int]) -> void: pitches.append(midi.duplicate()))
	await tap(app.mode_buttons[6])
	await tap(page.lesson_buttons[2])
	expect(page.lesson == 2 and practice.timeline.visible and not page.steps.visible, "Third lesson visible")
	expect(pitches.is_empty(), "No surprise sound on entry")
	expect(page.shape == [Vector2i(2,5),Vector2i(1,5),Vector2i(0,3)], "Start on compact root-position C")
	expect(page.board.moves == {Vector2i(2,5):Vector2i(2,5),Vector2i(1,5):Vector2i(1,6),Vector2i(0,3):Vector2i(0,5)}, "Keep C and move E and G up")
	expect(page.board.note_labels[Vector2i(1,6)] == "F" and page.board.note_labels[Vector2i(0,5)] == "A", "Hollow target spellings")
	await picture("start")
	await tap(page.together)
	expect(pitches.back() == CYCLE[0], "Hear initial C")
	await pick(Vector2i(1,6))
	expect(pitches.back() == [65] and practice.index == 0, "Audition next pitch without advancing")
	await tap(practice.fingers)
	var held: String = page.board.finger_labels[Vector2i(2,5)]
	expect(page.board.barres == {Vector2i(2,5):Vector2i(1,5)}, "C barre connects two strings")
	for i in 4:
		await tap(practice.chord_keys[i])
		expect(pitches.back() == CYCLE[i] and page.board.sounding == page.shape, "Correct actual chord %d" % i)
		expect(practice.index == i and practice.chord_keys[i].button_pressed, "Current step %d selected" % i)
		expect(practice.current().symbol == ["C","F/C","G/B","C"][i], "Slash chord %d" % i)
		expect(page.board.note_labels[page.board.root] == ["C","F","G","C"][i], "Actual root is distinct from bass")
		if i == 1:
			expect(held == "無名指" and page.board.finger_labels[Vector2i(2,5)] == held, "Third string stays put with same finger")
			expect(page.board.barres == {Vector2i(2,5):Vector2i(0,5)}, "Barre passes under the higher F")
			await picture("f-over-c")
		if i == 2:
			await picture("g-over-b")
	await tap(practice.advance)
	expect(practice.index == 1 and pitches.back() == CYCLE[1], "I is shared when looping I IV V I")
	await tap(page.group_buttons[1])
	expect(practice.index == 1 and practice.current().roman == "IV", "Changing strings preserves IV")
	await tap(practice.key_up)
	expect(practice.index == 1 and practice.current().names[0] == "G♭", "Transpose the current step")
	await tap(practice.key_name)
	await tap(page.group_buttons[0])
	expect(pitches.back() == CYCLE[1], "Back to the same F/C")
	await tap(practice.preview)
	expect(page.board.moves.is_empty() and page.board.note_labels.size() == 3 and page.explanation.text.contains("從低到高"), "Hide next locations for memory practice")
	await tap(practice.preview)
	await tap(practice.pattern_keys[1])
	expect(practice.index == 0 and practice.routes[0].max_move <= 2, "I V vi IV moves at most two frets")
	await tap(practice.chord_keys[2])
	expect(practice.current().symbol == "Am/C" and page.board.secondary_labels[page.shape[0]] == "m3", "Minor interval independent of lessons 1 and 2")
	await picture("a-minor")
	var original: Array = page.shape.duplicate()
	await tap(practice.shift)
	expect(practice.position == 1 and practice.index == 2 and page.shape != original, "Alternative neck position preserves step")
	await tap(practice.pattern_keys[3])
	expect(practice.chords().size() == 3 and not practice.chord_keys[3].visible, "Three-step ii V I")
	await tap(practice.chord_keys[2])
	await tap(practice.advance)
	expect(practice.index == 0 and practice.current().roman == "ii", "Return to ii")
	await tap(practice.key_down)
	expect(practice.tonic == 11 and practice.current().names == ["C♯","E","G♯"], "Wrap down to B")
	await tap(practice.key_up)
	await tap(practice.key_up)
	expect(practice.tonic == 1 and practice.current().names == ["E♭","G♭","B♭"], "Spell ii in D flat")
	await picture("flats")
	for first in [2,3,4,1]:
		await tap(page.group_buttons[first - 1])
		expect(page.board.active_rows == [first + 1,first,first - 1] and practice.first_string == first, "Choose strings %d" % first)
		expect(pitches.back()[0] == Theory.midi(page.shape[0]), "Group-specific bass")
	await tap(practice.key_name)
	await tap(practice.pattern_keys[0])
	await tap(practice.fingers)
	expect(page.board.barres.is_empty(), "Barres disappear with the fingering labels")
	await play_checks()
	for size in [Vector2i(1360,900),Vector2i(1180,688),Vector2i(1024,650),Vector2i(1024,768),
			Vector2i(768,1024),Vector2i(744,1040),Vector2i(820,1048),Vector2i(720,700),
			Vector2i(420,820),Vector2i(390,844),Vector2i(360,780),Vector2i(320,680)]:
		await layout(size)
	await tap(practice.key_up)
	await tap(practice.pattern_keys[1])
	await tap(practice.fingers)
	for size in [Vector2i(320,680),Vector2i(390,844),Vector2i(616,844),Vector2i(650,844),
			Vector2i(744,1040),Vector2i(820,680),Vector2i(900,680)]:
		await layout(size)
	app.tone_player.stop()
	await create_timer(0.35).timeout
	await frames()
	print("Progression lesson: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)


func play_checks() -> void:
	for i in 7:
		await tap(practice.faster)
	expect(practice.bpm == 140 and practice.faster.disabled, "Limit the tempo")
	# Simulate a first play with no pre-existing chords in the PCM cache.
	app.tone_player._streams.clear()
	app.tone_player._tones.clear()
	var before := pitches.size()
	await tap(practice.loop)
	expect(practice.playing and practice.beat == 1 and pitches.back() == CYCLE[0], "Loop starts at selected chord")
	await create_timer(0.9).timeout
	expect(practice.index == 0 and practice.beat in [3,4], "Keep chord through four beats")
	expect(app.tone_player._streams.has(str(CYCLE[1])) and pitches.size() == before + 1, "Prepare the next stream silently before the downbeat")
	await picture("loop")
	await create_timer(0.91).timeout
	expect(practice.index == 1 and pitches.back() == CYCLE[1], "Advance on next downbeat")
	await tap(practice.loop)
	expect(not practice.playing and app.tone_player.current_notes.is_empty(), "Stop cuts off sounding chord")
	await tap(practice.loop)
	await tap(app.mute_button)
	expect(not practice.playing and app.tone_player.current_notes.is_empty(), "Mute stops progression")
	var count := pitches.size()
	await tap(practice.loop)
	expect(not practice.playing and pitches.size() == count, "Do not silently advance on mute")
	await tap(app.mute_button)
	await tap(practice.loop)
	app.volume_slider.value = 0
	expect(not practice.playing and app.tone_player.current_notes.is_empty(), "Slider zero stops progression")
	app.volume_slider.value = 70
	await tap(practice.loop)
	await tap(page.in_order)
	expect(not practice.playing and pitches.back() == [60], "Manual audition cancels the loop")
	await tap(practice.loop)
	expect(page.sequence.is_stopped(), "Loop cancels manual arpeggiation")
	practice.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	expect(not practice.playing and app.tone_player.current_notes.is_empty(), "Backgrounding does not leave a loop playing")
	await tap(practice.loop)
	await tap(page.lesson_buttons[1])
	expect(page.lesson == 1 and not practice.playing and page.board.moves.is_empty() and page.tone_strip.visible, "Clean switch to lesson 2")
	await tap(page.compare_chords)
	await tap(page.lesson_buttons[2])
	count = pitches.size()
	await create_timer(1.5).timeout
	expect(pitches.size() == count and page.comparing == 0, "Old comparison cannot change lesson 3")
	await tap(practice.loop)
	await tap(app.mode_buttons[4])
	expect(not practice.playing and app.tone_player.current_notes.is_empty(), "Return to chord lookup stops loop")
	await tap(app.mode_buttons[6])
	await tap(page.lesson_buttons[0])
	expect(page.shape.size() == 2 and page.board.moves.is_empty() and not practice.controls.visible, "Return to dyad")
	await tap(page.lesson_buttons[2])
	await tap(practice.pattern_keys[0])
	for i in 7:
		await tap(practice.slower)
