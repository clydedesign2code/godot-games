extends SceneTree
const Trainer = preload("res://src/trainer/trainer.tscn")
const Title = preload("res://src/trainer/tutorial_title.gd")
const Theory = preload("res://src/theory/fretboard_theory.gd")
const ARPEGGIO := "https://www.youtube.com/watch?v=K7F5JDC621M"
const CHORD := "https://www.youtube.com/watch?v=3lpAmd07fvw"
var failed := false

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for url in ["https://youtu.be/K7F5JDC621M?t=30", "https://m.youtube.com/watch?t=30&v=K7F5JDC621M", "https://www.youtube.com/shorts/K7F5JDC621M"]:
		check(Title.canonical_url(url) == ARPEGGIO, "Normalize YouTube video URL")
	for url in ["https://youtube.com.example.org/watch?v=K7F5JDC621M", "https://www.youtube.com/watch?v=bad", "javascript:alert(1)", "https://youtube.com/playlist?list=K7F5JDC621M"]:
		check(Title.canonical_url(url).is_empty(), "Reject invalid source")
	var app := Trainer.instantiate()
	root.add_child(app)
	await process_frame
	check(app.mode_buttons[5].is_visible_in_tree() and not app.practice_tabs.visible, "Open a lesson directly from lookup")
	app.mode_buttons[5].pressed.emit()
	check(not app.practice_tabs.visible and not app.practice_nav_button.button_pressed, "Lesson leaves quizzes collapsed")
	var page = app.tutorial_practice
	var editor = page.editor
	check(page.visible and editor.start_button.disabled, "Require video before starting")
	# Inject metadata at the async response boundary so this suite works offline.
	editor.link_button.pressed.emit()
	check(editor.link_input.text == ARPEGGIO and editor.link_button.text == "清除連結", "The example becomes a replaceable link")
	editor._title_resolved(ARPEGGIO, "The 2 Arpeggio Shapes That Will 10x Your Soloing")
	check(editor.visible and not page.exercise.visible, "Review arpeggio before start")
	editor.preview_button.pressed.emit()
	check(editor.preview_notes.text.contains("C  →  E  →  G") and page.demo_step == 1 and not page.demo.is_stopped(), "Preview arpeggio in the editor")
	check(app.tone_player.current_notes == [Theory.midi(page.shape[0])] and page.playing.is_empty(), "Preview uses the first note without starting practice")
	editor.choose("root", 2)
	check(page.demo.is_stopped() and app.tone_player.current_notes.is_empty(), "Editing the draft cancels the last preview")
	for topic in [0, 1]:
		editor.choose("mode", "arpeggio")
		editor.choose("kind", topic)
		editor.choose("root", 0)
		editor.choose("first", 1)
		editor.start_button.pressed.emit()
		check(page.exercise.visible and page.playing.mode == "arpeggio", "Open confirmed arpeggio")
		for i in 48:
			check(page.shape.size() == 3, "Ascending triad on all roots and groups")
			if page.shape.size() != 3:
				quit(1)
				return
			page._next()
		page.board.note_pressed.emit(page.shape[2])
		check(page.step == 0, "Fifth cannot be played before root")
		page._listen()
		check(page.demo_step == 1 and not page.demo.is_stopped(), "Audition starts one note at a time")
		for p in page.shape:
			page.board.note_pressed.emit(p)
		check(page.step == 3 and page.board.markers.size() == 3 and not page.advance.is_stopped(), "Ordered response completes")
		app.mode_buttons[4].pressed.emit()
		check(page.advance.is_stopped() and page.demo.is_stopped(), "Leaving cancels timers")
		app.mode_buttons[5].pressed.emit()
		await create_timer(1.8).timeout
		check(page.step == 0 and page.board.active_rows == [3,2,1], "Next drill moves to strings 2–4")
		page._edit()
	# A second video and its section should drive a different playable fretboard.
	editor.section_input.text = "D minor arpeggio"
	editor.section_input.text_changed.emit()
	editor.link_input.text = CHORD
	editor.link_input.text_changed.emit(CHORD)
	editor._title_resolved(ARPEGGIO, "The old video's D minor arpeggio")
	check(editor.loading_title and editor.video_title.is_empty() and editor.video_url == CHORD, "Ignore the previous title during replacement")
	check(editor.start_button.disabled and editor.section_input.text.is_empty() and editor.overrides.is_empty() and editor.suggested.is_empty(), "Never start a new video with the old draft")
	editor._title_resolved(CHORD, "How To Play The Cm7 Chord On Guitar - Guvna Guitars")
	check(editor.lookup_status.text.contains("Cm7") and editor.config.url == CHORD, "The replacement title and exercise share the same source")
	check(editor.config.mode == "inversion" and editor.config.kind == 6 and editor.config.root == 0, "Title recommends Cm7")
	editor.choose("count", 3)
	editor.preview_button.pressed.emit()
	check(editor.preview_notes.text.contains("C · E♭ · B♭") and editor.preview_notes.text.contains("省略五度 G"), "Shell preview shows the three sounding notes")
	var shell_notes: Array = app.tone_player.current_notes.map(func(midi: int) -> int: return midi % 12)
	shell_notes.sort()
	check(shell_notes == [0, 3, 10], "Shell preview excludes the perfect fifth")
	editor._reset()
	editor.section_input.text = "Cm7/E♭ 第一轉位，第 2–5 弦"
	editor.section_input.text_changed.emit()
	editor.preview_button.pressed.emit()
	var preview: Array = app.tone_player.current_notes.duplicate()
	check(editor.preview_title.text.contains("Cm7/E♭") and preview.size() == 4 and preview.min() % 12 == 3, "Full preview plays the indicated inversion")
	editor.start_button.pressed.emit()
	var inversion = page.lesson_inversions
	check(is_instance_valid(inversion), "Chord suggestion starts an inversion exercise")
	if not is_instance_valid(inversion):
		quit(1)
		return
	check(inversion.is_practicing and not inversion.revealed and inversion.inversion == 1 and inversion.string_count == 4 and inversion.first_string == 2, "Confirmed bass and region reach playable question")
	inversion.listen_button.pressed.emit()
	check(app.tone_player.current_notes == preview, "The exercise uses the previewed voicing and octaves")
	for pos in inversion.shapes[0]:
		inversion.board.note_pressed.emit(pos)
	check(inversion.complete and inversion.correct_count == 1, "Tutorial inversion is playable and graded")
	inversion.back_button.pressed.emit()
	check(editor.visible and not inversion.active and inversion.advance.is_stopped(), "Back returns to source form and cancels pending transition")
	editor.choose("mode", "arpeggio")
	editor.choose("kind", 1)
	editor.choose("root", 2)
	editor.choose("first", 2)
	editor._title_resolved(CHORD, "G major triad inversion")
	editor._title_resolved(ARPEGGIO, "C major arpeggio")
	editor.start_button.pressed.emit()
	check(page.playing.url == CHORD and page.names == ["D", "F", "A"] and page.board.active_rows == [3,2,1], "Manual edits and chosen starting string group survive a stale title")
	check(Theory.midi(page.shape[0]) % 12 == 2, "First sounding pitch matches edited root")
	page._edit()
	editor.link_input.text = ARPEGGIO
	editor.link_input.text_changed.emit(ARPEGGIO)
	editor._title_resolved(ARPEGGIO, "Warm up your hands")
	check(editor.start_button.disabled and editor.section_input.text == "", "Unclear new source clears prior draft")
	editor.section_input.text = "D minor arpeggio"
	editor.section_input.text_changed.emit()
	check(not editor.start_button.disabled and editor.config.root == 2 and editor.config.kind == 1, "Section alone supplies an actionable suggestion")
	editor.link_button.pressed.emit()
	editor._title_resolved(ARPEGGIO, "D minor arpeggio")
	check(editor.link_input.text.is_empty() and not editor.lookup_status.visible and not editor.section.visible, "Clear hides the old lesson and late title")
	check(editor.start_button.disabled and editor.suggested.is_empty() and editor.config.is_empty(), "Clear discards the previous suggestion")
	check(not editor.preview_panel.visible and editor.preview_button.disabled, "Clearing a link clears its preview")
	check(editor.link_button.text == "用範例連結", "Restore example action for an empty link")
	app.tone_player.stop()
	await create_timer(0.35).timeout
	print("Tutorial review, two sources, 96 arpeggio shapes and playable inversion: ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
