extends SceneTree
## Exercise the same keys, board hit testing, audio events and timers as the Web game.

const Trainer = preload("res://src/trainer/trainer.tscn")
const Theory = preload("res://src/theory/fretboard_theory.gd")
const Chords = preload("res://src/theory/inversion_theory.gd")
const Palette = preload("res://src/ui/instrument_theme.gd")
const C_FRETS = [[5,5,3], [10,9,8], [3,2,0], [8,7,5]]
const C_INVERSIONS = [
	[[5,5,3], [9,8,8], [12,13,12]],
	[[10,9,8], [14,12,13], [5,5,5]],
	[[3,2,0], [7,5,5], [10,10,9]],
	[[8,7,5], [12,10,10], [15,15,14]],
]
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
		push_error("Guided lesson timed out")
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


func check_pitch_model() -> void:
	for first in range(1,5):
		for pc in [0,2]:
			for kind in [0,1]:
				var grip := Chords.ascending_triad(kind, pc, first)
				expect(grip.size() == 3, "All grips present")
				var bass: int = (60 if first <= 2 else 48) + pc
				for degree in 3:
					var expected := Vector2i(first + 1 - degree, C_FRETS[first-1][degree] + pc - (kind if degree == 1 else 0))
					expect(grip[degree] == expected, "Exact teaching grip %s, expected %s" % [grip, expected])
					expect(Theory.midi(grip[degree]) == bass + [0,4-kind,7][degree], "Ascending intervals with real register")
	for first in range(1,5):
		for kind in 2:
			var cycle := Chords.triad_cycle(kind, 0, first)
			expect(cycle.size() == 3, "All three inversions on group %d" % first)
			for index in cycle.size():
				var grip: Array = cycle[index]
				for voice in 3:
					var role := (index + voice) % 3
					var fret: int = C_INVERSIONS[first-1][index][voice] - (kind if role == 1 else 0)
					expect(grip[voice] == Vector2i(first + 1 - voice, fret), "Exact inversion fret %s at %s / %s / %s" % [grip, first, kind, index])
					expect(Theory.midi(grip[voice]) % 12 == [0,4-kind,7][role], "Rotated chord degrees in ascending order")
					if voice > 0:
						expect(Theory.midi(grip[voice]) > Theory.midi(grip[voice-1]), "Actual lowest pitch comes first")
	for invalid: Array in [[4,0,1],[0,0,0],[1,0,5],[0,12,1]]:
		expect(Chords.triad_cycle(invalid[0], invalid[1], invalid[2]).is_empty(), "Invalid cycle %s" % [invalid])


func screen_check(size: Vector2i) -> void:
	root.size = size
	app.page_scroll.scroll_vertical = 0
	await frames(9)
	var view := root.get_visible_rect()
	var visible_keys: Array = [app.mute_button, app.practice_nav_button, page.together, page.in_order, page.forward, page.board]
	visible_keys.append_array(page.lesson_buttons + page.stage_buttons + page.quality_buttons + page.group_buttons + page.tones)
	visible_keys.append_array([page.fingers, page.reveal, app.mode_buttons[0], app.mode_buttons[4], app.mode_buttons[5], app.mode_buttons[6]])
	for stage in 3:
		page._set_step(stage)
		await frames()
		for key: Control in visible_keys:
			if not key.is_visible_in_tree():
				continue
			var rect := key.get_global_rect()
			expect(rect.position.x >= 0 and rect.end.x <= view.size.x, "%s overflow %s %s" % [size, key, rect])
			expect(rect.size.x >= 44 and rect.size.y >= 44, "%s too small %s %s" % [size, key, rect])
			if size.x >= 720 or (size.y >= 780 and size.x >= 360):
				expect(rect.end.y <= view.size.y, "%s below fold %s %s" % [size, key, rect])
		var padding := page.forward.get_theme_stylebox("normal").get_minimum_size() as Vector2
		var font := page.forward.get_theme_font("font") as Font
		var text_width := font.get_string_size(page.forward.text, HORIZONTAL_ALIGNMENT_LEFT, -1, page.forward.get_theme_font_size("font_size")).x
		expect(text_width + padding.x <= page.forward.size.x, "Whole next step label at %s" % size)
		var start_y: float = page.board.global_position.y
		var column: int = page.board.first_fret
		page._set_kind(1)
		await frames()
		expect(page.board.first_fret == column and page.board.global_position.y == start_y, "Changing quality holds board still at %s" % size)
		page._set_kind(0)
		await frames()
		for i in 4:
			page._set_group(i + 1)
			await frames(2)
			expect(page.board.global_position.y == start_y, "Changing string groups holds board height at %s" % size)
			for position: Vector2i in page.shape:
				var center: Vector2 = page.board.cell_center(position)
				expect(center.x >= 0 and position == page.board._position_at(center), "Fret in view and tappable at %s" % size)
		page._set_group(1)
		if stage == 0:
			print("Layout ",size," board ",page.board.get_global_rect()," last key ",page.forward.get_global_rect())
			await picture("dyad-%dx%d" % [size.x,size.y])
	page.select_lesson(1)
	await frames()
	visible_keys.append_array([page.compare_bass, page.compare_chords])
	var reference := page.board.get_global_rect() as Rect2
	var window := page.board.first_fret as int
	if size.x >= 744:
		expect(window == 1, "Start at the nut for 123 at %s" % size)
	for index in 3:
		page._select_stage(index)
		await frames()
		if size.x >= 720:
			expect(page.board.get_global_rect() == reference and page.board.first_fret == window, "Stable comparison window at %s" % size)
		for key: Control in visible_keys:
			if not key.is_visible_in_tree():
				continue
			var rect := key.get_global_rect()
			expect(rect.position.x >= 0 and rect.end.x <= view.size.x, "Inversion overflow at %s %s %s" % [size, key, rect])
			expect(rect.size.x >= 44 and rect.size.y >= 44, "Inversion touch target at %s %s" % [size, key])
			if size.x >= 720 or (size.y >= 780 and size.x >= 360):
				expect(rect.end.y <= view.size.y, "%s below fold in lesson 2 %s %s" % [size, key, rect])
		for pos: Vector2i in page.shape:
			expect(pos == page.board._position_at(page.board.cell_center(pos)), "Can tap each inversion note at %s" % size)
		if index == 1:
			await picture("first-%dx%d" % [size.x,size.y])
			var bounds := page.board.get_global_rect() as Rect2
			page._set_kind(1)
			await frames(7)
			if size.x <= 360:
				await picture("minor-first-%dx%d" % [size.x,size.y])
			expect(page.together.get_global_rect().end.x <= size.x, "Minor slash chord fits at %s" % size)
			expect(page.board.get_global_rect() == bounds, "Slash chord holds board still at %s: %s vs %s" % [size,bounds,page.board.get_global_rect()])
			for key: Control in visible_keys:
				if key.is_visible_in_tree():
					expect(key.get_global_rect().end.x <= size.x, "Minor chord overflow at %s %s" % [size,key])
			page._set_kind(0)
			await frames()
		if size in [Vector2i(744,1040), Vector2i(390,844), Vector2i(320,680)]:
			for group in range(1,5):
				page._set_group(group)
				await frames(2)
				var c: Vector2 = page.board.cell_center(page.board.root)
				var fifth_index := 2 - index
				var g: Vector2 = page.board.cell_center(page.shape[fifth_index])
				page._set_kind(1)
				await frames(2)
				expect(c == page.board.cell_center(page.board.root) and g == page.board.cell_center(page.shape[fifth_index]), "Switching C to Cm keeps C and G still at %s, group %d, inversion %d" % [size,group,index])
				if size.x == 390 and group == 1 and index == 0:
					await picture("minor-root-phone")
				for pos: Vector2i in page.shape:
					expect(page.board._position_at(page.board.cell_center(pos)) == pos, "Minor grip in view at %s" % size)
				page._set_kind(0)
			page._set_group(1)
			await frames(2)
	page.select_lesson(0)
	await frames()


func check_inversions() -> void:
	pitches.clear()
	await tap(page.lesson_buttons[1])
	expect(page.lesson == 1 and page.inversion == 0 and pitches.is_empty(), "Lesson 2 opens silently at C")
	expect(page.fingers.visible and not page.reveal.visible and not page.forward.visible, "Inversion tools only")
	for first in range(1,5):
		await tap(page.group_buttons[first-1])
		for kind in 2:
			await tap(page.quality_buttons[kind])
			var names := ["C","E" if kind == 0 else "E♭","G"]
			var degrees := ["R","3" if kind == 0 else "m3","5"]
			for index in 3:
				await tap(page.stage_buttons[index])
				var symbol: String = [["C","C/E","C/G"],["Cm","Cm/E♭","Cm/G"]][kind][index]
				expect(page.identity.text.begins_with(symbol + " ") and page.stage_buttons[index].button_pressed, "Correct symbol " + symbol)
				expect(page.board.bass_position == page.shape[0] and page.board.note_labels[page.board.root] == "C", "Bass badge is independent of root")
				var expected: Array[int] = []
				for voice in 3:
					var role := (index + voice) % 3
					var position: Vector2i = page.shape[voice]
					var fret: int = C_INVERSIONS[first-1][index][voice] - (kind if role == 1 else 0)
					expected.append(Theory.OPEN_MIDI[first+1-voice] + fret)
					expect(page.board.note_labels[position] == names[role] and page.board.secondary_labels[position] == degrees[role], "Root-relative spelling " + symbol)
					expect(page.board.markers[position].color == [Palette.ROOT, Palette.TARGET, Palette.FIFTH][role], "Preserve role colors " + symbol)
					expect(page.tone_names[voice].text.ends_with(names[role]), "Role strip ordered low to high")
				expect(pitches.back() == expected and page.board.sounding == page.shape, "Actual voicing for %s / %s" % [first,symbol])
				if first == 2 and index == 2:
					expect(page.tip.text.contains("降低八度"), "Explain why 234 uses a lower G")
	await tap(page.group_buttons[0])
	await tap(page.quality_buttons[0])
	await tap(page.stage_buttons[1])
	await tap(page.fingers)
	expect(page.board.finger_labels.size() == 3, "Finger suggestions can accompany the bass badge")
	await picture("ce-fingers")
	await tap(page.fingers)
	await tap(page.tones[0])
	expect(pitches.back() == [64], "Solo first inversion bass")
	await pick(page.board.root)
	expect(pitches.back() == [72], "Tap high C, still a root")
	pitches.clear()
	await tap(page.in_order)
	await create_timer(1.25).timeout
	expect(pitches == [[64],[67],[72]], "Ascending C/E arpeggio")
	pitches.clear()
	await tap(page.compare_bass)
	expect(page.inversion == 0 and page.board.sounding == [page.shape[0]], "Bass-only comparison starts on C")
	await create_timer(2.90).timeout
	expect(pitches == [[60],[64],[67]] and page.inversion == 2, "All three isolated bass notes")
	pitches.clear()
	await tap(page.compare_chords)
	await create_timer(1.50).timeout
	expect(page.inversion == 1 and page.compare_chords.text == "停止", "First inversion indicated during playback")
	await picture("compare-chords")
	await create_timer(3.0).timeout
	expect(pitches == [[60,64,67],[64,67,72],[67,72,76]] and page.inversion == 2, "A complete C, C/E, C/G pass")
	expect(page.comparing == 0 and page.compare_chords.text == "比較和弦", "Comparison ends and stays on C/G")
	await tap(page.compare_chords)
	await tap(page.compare_chords)
	expect(page.comparing == 0 and page.sequence.is_stopped() and app.tone_player.current_notes.is_empty(), "Cancel a pass by tapping again")
	await tap(page.compare_chords)
	await tap(page.stage_buttons[2])
	expect(page.sequence.is_stopped() and pitches.back() == [67,72,76], "Jump to C/G during a comparison")
	await tap(page.compare_bass)
	await tap(page.group_buttons[2])
	expect(page.sequence.is_stopped() and pitches.back() == [48,52,55], "Switch string group during a comparison")
	await tap(page.compare_bass)
	await tap(app.mute_button)
	await tap(page.compare_chords)
	expect(page.comparing == 0 and page.sequence.is_stopped() and page.tip.text.contains("靜音"), "No comparison while muted")
	await tap(app.mute_button)
	await tap(page.group_buttons[0])
	await tap(page.compare_chords)
	await tap(page.lesson_buttons[0])
	var count := pitches.size()
	await create_timer(1.43).timeout
	expect(page.lesson == 0 and page.step == 0 and page.board.bass_position == Vector2i(-1,-1) and pitches.size() == count, "Return to lesson 1 with no stale playback or badge")


func _run() -> void:
	check_pitch_model()
	root.size = Vector2i(768,1024)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	app = Trainer.instantiate()
	root.add_child(app)
	await frames()
	page = app.guided_lesson
	app.tone_player.playback_started.connect(func(midi: Array[int]) -> void: pitches.append(midi.duplicate()))
	expect(app.mode == 4 and not page.visible, "Keep chord lookup as home")
	await tap(app.mode_buttons[6])
	expect(app.mode == 6 and page.visible and not app.practice_tabs.visible, "Guide is a top-level mode")
	expect(page.shape == [Vector2i(2,5),Vector2i(1,5)] and page.names.slice(0,2) == ["C","E"], "C and E first")
	expect(page.board.named_positions == page.shape and page.board.active_rows == [2,1], "Dyad has two notes on separate strings")
	expect(pitches.is_empty(), "No surprise sound on entry")
	await tap(page.together)
	expect(pitches.back() == [60,64] and page.board.sounding == page.shape, "Both tones at once")
	await tap(page.quality_buttons[1])
	expect(pitches.back() == [60,63] and page.board.note_labels[Vector2i(1,4)] == "E♭", "Only the third moved; spell E flat")
	expect(page.board.secondary_labels[Vector2i(1,4)] == "m3", "Minor interval label")
	await tap(page.tones[1])
	expect(pitches.back() == [63], "Hear one role")
	expect(page.tones[1].get_theme_stylebox("normal").border_width_top == 2 and page.tones[0].get_theme_stylebox("normal").border_width_top == 1, "Only the sounding role lights up")
	var previous := page.shape.duplicate() as Array
	var before := page.board.cell_center(previous[0]) as Vector2
	await tap(page.forward)
	expect(page.shape.slice(0,2) == previous and page.board.cell_center(previous[0]) == before, "Adding the fifth keeps both original positions still")
	expect(pitches.back() == [60,63,67] and page.step == 1, "Cm sounded")
	await tap(page.fingers)
	expect(page.board.finger_labels.size() == 3, "Show finger names only on demand")
	await picture("cm-fingers")
	await tap(page.quality_buttons[0])
	expect(pitches.back() == [60,64,67] and page.board.markers.size() == 3, "C major reference")
	await tap(page.group_buttons[1])
	expect(pitches.back() == [60,64,67] and page.shape[0] == Vector2i(3,10), "Same pitches on 234")
	await tap(page.group_buttons[2])
	expect(pitches.back() == [48,52,55] and page.locations[2].text.contains("空弦"), "Lower register, open G")
	expect(page.tip.text.contains("低一個八度") and page.tip.text.contains("空弦"), "Explain the changed register and technique")
	expect(not page.board.finger_labels.has(Vector2i(2,0)), "No finger on open G")
	await pick(Vector2i(2,0))
	expect(pitches.back() == [55], "Tap the open fifth")
	await picture("open-fifth")
	await tap(page.group_buttons[3])
	expect(pitches.back() == [48,52,55] and page.shape[0] == Vector2i(5,8), "456 positions")
	await tap(page.stage_buttons[0])
	expect(pitches.back() == [48,52] and page.board.markers.size() == 2, "Remove fifth directly")
	await tap(page.group_buttons[0])
	await tap(page.stage_buttons[1])
	pitches.clear()
	await tap(page.in_order)
	await create_timer(1.32).timeout
	expect(pitches == [[60],[64],[67]] and page.sequence.is_stopped(), "Three single tones in register, with no fourth note")
	await tap(page.in_order)
	await tap(page.quality_buttons[1])
	expect(page.sequence.is_stopped() and pitches.back() == [60,63,67], "Changing the third cancels the demo")
	await tap(page.in_order)
	await tap(app.mute_button)
	expect(page.sequence.is_stopped() and app.tone_player.current_notes.is_empty(), "Mute cancels pending notes")
	await tap(page.together)
	expect(page.board.sounding.is_empty() and page.tip.text.contains("靜音"), "No phantom notes while muted")
	await tap(app.mute_button)
	await tap(page.in_order)
	app.volume_slider.value = 0
	expect(page.sequence.is_stopped() and page.tip.text.contains("音量"), "Setting volume to zero cancels pending notes")
	app.volume_slider.value = 70
	await tap(page.quality_buttons[0])
	await tap(page.forward)
	expect(page.step == 2 and page.board.named_positions == [Vector2i(2,7)] and page.board.finger_labels.is_empty(), "D keeps only the root in view")
	await tap(page.together)
	expect(pitches.back() == [62,66,69] and page.board.sounding == [Vector2i(2,7)], "Hear D without revealing answers")
	await tap(page.tones[2])
	expect(pitches.back() == [69] and page.board.sounding.is_empty() and page.tones[2].get_theme_stylebox("normal").border_width_top == 2, "Hear A by name while its fret stays hidden")
	await pick(Vector2i(2,2))
	expect(page.found.is_empty() and page.board.feedback_message.contains("第 1 弦"), "Correct note on the wrong string gets a string hint")
	expect(page._hint_at(Vector2i(1,10)).contains("第 1 弦"), "Recognise an A even on the string reserved for the third")
	await pick(Vector2i(1,6))
	expect(page.found.is_empty() and page.board.feedback_message.contains("小三度") and page.board.feedback_message.contains("琴橋"), "F instead of F sharp gets a local one-fret hint")
	await picture("find-D")
	await pick(Vector2i(0,5))
	expect(page.found == [2] and page.board.feedback_message.is_empty(), "Can find the fifth first")
	await tap(page.quality_buttons[1])
	expect(page.found == [2] and pitches.back() == [62,65,69], "Keep the fifth when switching between D and D minor")
	await pick(Vector2i(1,6))
	expect(not page._searching() and page.explanation.text.contains("答對") and page.board.markers.size() == 3, "Completes without auto-advancing")
	await tap(page.reveal)
	expect(page._searching() and page.board.markers.size() == 1, "Repeat independently")
	await tap(page.reveal)
	expect(not page._searching() and page.revealed and page.board.markers.size() == 3, "Show positions without recording success")
	await tap(page.forward)
	expect(page.step == 0 and page.kind == 0 and page.shape.size() == 2, "Return to starting dyad")
	await tap(page.in_order)
	await tap(app.mode_buttons[5])
	await create_timer(0.7).timeout
	expect(not page.visible and page.sequence.is_stopped() and app.tone_player.current_notes.is_empty() and app.tutorial_practice.visible, "Existing video lesson still separate and no stale tones")
	await tap(app.mode_buttons[6])
	await tap(page.fingers)
	await check_inversions()
	for dimensions in [Vector2i(1360,900),Vector2i(1180,688),Vector2i(1024,683),Vector2i(1024,650),Vector2i(1024,768),Vector2i(900,760),Vector2i(768,1024),Vector2i(744,1040),Vector2i(820,1048),Vector2i(720,700),Vector2i(420,820),Vector2i(390,844),Vector2i(360,780),Vector2i(320,680),Vector2i(768,1024)]:
		await screen_check(dimensions)
	await tap(app.mode_buttons[4])
	expect(app.mode == 4 and app.inversion_practice.root_pc == 0 and app.inversion_practice.chord_index == 0, "Leaving the guide keeps lookup unchanged")
	app.tone_player.stop()
	await create_timer(0.35).timeout
	await frames()
	print("Guided lesson: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)
