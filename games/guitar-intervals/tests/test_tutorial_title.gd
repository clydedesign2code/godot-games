extends SceneTree

const Titles = preload("res://src/trainer/tutorial_title.gd")
const Editor = preload("res://src/trainer/tutorial_editor.gd")
const FIRST := "https://www.youtube.com/watch?v=K7F5JDC621M"
const SECOND := "https://www.youtube.com/watch?v=3lpAmd07fvw"
var replies: Array = []
var failures := 0


func check(value: bool, description: String) -> void:
	if not value:
		failures += 1
		push_error(description)


func _initialize() -> void:
	_run.call_deferred()


func _check_retry() -> void:
	var editor := Editor.new()
	root.add_child(editor)
	var loader := editor.title_loader
	editor.link_input.text_changed.emit(FIRST)
	editor.section_input.text = "D minor arpeggio"
	editor.section_input.text_changed.emit()
	editor.choose("root", 5)
	var original := loader._generation
	loader._completed(HTTPRequest.RESULT_TIMEOUT, 0, [], [], original)
	check(editor.retry_button.is_visible_in_tree() and editor.lookup_status.text.contains("讀不到"), "Offer retry on timeout")
	editor.retry_button.pressed.emit()
	check(editor.loading_title and not editor.retry_button.visible and loader._generation > original, "Retry only once while pending")
	loader._completed(HTTPRequest.RESULT_SUCCESS, 200, [], '{"title":"stale"}'.to_utf8_buffer(), original)
	check(editor.loading_title and editor.video_title.is_empty(), "Ignore a late answer from the first request")
	loader._completed(HTTPRequest.RESULT_SUCCESS, 200, [], '{"title":"Arpeggios"}'.to_utf8_buffer(), loader._generation)
	check(editor.lookup_status.text == "Arpeggios" and not editor.retry_button.visible, "Hide retry on success")
	check(editor.section_input.text == "D minor arpeggio" and editor.config.root == 5 and editor.overrides.root == 5, "Retry preserves the section and edits")
	editor.link_input.text_changed.emit(SECOND)
	loader._completed(HTTPRequest.RESULT_SUCCESS, 503, [], [], loader._generation)
	check(editor.retry_button.visible, "Retry after server failure")
	editor.retry_button.pressed.emit()
	var retry := loader._generation
	editor.link_input.text_changed.emit(FIRST)
	loader._completed(HTTPRequest.RESULT_SUCCESS, 200, [], '{"title":"Cm7"}'.to_utf8_buffer(), retry)
	check(editor.loading_title and editor.video_url == FIRST and editor.video_title.is_empty() and editor.overrides.is_empty(), "Changing videos supersedes the pending retry")
	editor.link_input.text_changed.emit("")
	check(not editor.retry_button.visible and not editor.lookup_row.visible, "No retry for an empty link")
	editor.queue_free()


func _run() -> void:
	_check_retry()
	var titles := Titles.new()
	root.add_child(titles)
	titles.resolved.connect(func(url: String, title: String): replies.append([url, title]))
	for raw in ["https://youtu.be/K7F5JDC621M?t=20", "https://m.youtube.com/shorts/K7F5JDC621M"]:
		check(Titles.canonical_url(raw) == FIRST, "Single-video URL")
	for raw in ["https://youtube.com.evil/watch?v=K7F5JDC621M", "https://youtube.com/playlist?list=abc", "https://youtu.be/short"]:
		check(Titles.canonical_url(raw).is_empty(), "Reject invalid source")
	titles.lookup(FIRST)
	var stale := titles._generation
	titles.lookup(SECOND)
	titles.lookup(FIRST)
	titles._completed(HTTPRequest.RESULT_SUCCESS, 200, [], '{"title":"stale"}'.to_utf8_buffer(), stale)
	check(replies.is_empty(), "Ignore late result even when the original URL is selected again")
	titles._completed(HTTPRequest.RESULT_SUCCESS, 200, [], '{"title":"  title  "}'.to_utf8_buffer(), titles._generation)
	check(replies.pop_back() == [FIRST, "title"], "Return trimmed title")
	for response in [[403, '{"title":"error"}'], [200, "broken"], [200, '{"title":123}']]:
		titles.lookup(SECOND)
		titles._completed(HTTPRequest.RESULT_SUCCESS, response[0], [], response[1].to_utf8_buffer(), titles._generation)
		check(replies.pop_back() == [SECOND, ""], "Missing title allows manual input")
	titles.lookup(SECOND)
	stale = titles._generation
	titles.lookup("")
	titles._completed(HTTPRequest.RESULT_TIMEOUT, 0, [], [], stale)
	check(replies.is_empty() and titles._delay.is_stopped(), "Clearing input cancels pending lookup")
	if "--live" in OS.get_cmdline_user_args():
		for url in [FIRST, SECOND]:
			titles.lookup(url)
			var reply: Array = await titles.resolved
			check(reply[0] == url and not str(reply[1]).is_empty(), "Live YouTube oEmbed title for " + url)
			print("YouTube oEmbed: ", reply)
	print("Tutorial title lookup: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
