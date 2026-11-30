extends SceneTree

const Titles = preload("res://src/trainer/tutorial_title.gd")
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


func _run() -> void:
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
