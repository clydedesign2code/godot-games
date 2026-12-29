extends Node
## Reads public video titles directly from YouTube's oEmbed endpoint.
signal resolved(url: String, title: String)

const ENDPOINT := "https://www.youtube.com/oembed?format=json&url="
var _delay := Timer.new()
var _request: HTTPRequest
var _url := ""
var _generation := 0


static func canonical_url(raw: String) -> String:
	var text := raw.strip_edges()
	var parts := text.split("://", true, 1)
	if parts.size() != 2 or parts[0].to_lower() not in ["http", "https"]:
		return ""
	var path := parts[1].get_slice("#", 0).split("/", true, 1)
	if path.size() != 2:
		return ""
	var host := path[0].to_lower()
	var route := path[1].get_slice("?", 0)
	var id := ""
	if host == "youtu.be":
		id = route
	elif host in ["www.youtube.com", "youtube.com", "m.youtube.com"]:
		if route == "watch":
			for pair in path[1].get_slice("?", 1).split("&"):
				if pair.begins_with("v="):
					id = pair.substr(2)
					break
		elif route.begins_with("shorts/") or route.begins_with("embed/") or route.begins_with("live/"):
			id = route.split("/", true, 1)[1]
	var valid := RegEx.create_from_string("^[A-Za-z0-9_-]{11}$")
	return "https://www.youtube.com/watch?v=" + id if valid.search(id) else ""


func _init() -> void:
	_delay.one_shot = true
	_delay.wait_time = 0.35
	add_child(_delay)
	_delay.timeout.connect(_fetch)


func lookup(raw: String) -> void:
	_generation += 1
	_delay.stop()
	_cancel_request()
	_url = canonical_url(raw)
	if not _url.is_empty():
		_delay.start()


func _fetch() -> void:
	_request = HTTPRequest.new()
	_request.timeout = 12.0
	_request.body_size_limit = 32 * 1024
	_request.accept_gzip = false
	add_child(_request)
	_request.request_completed.connect(_completed.bind(_generation), CONNECT_ONE_SHOT)
	var err := _request.request(ENDPOINT + _url.uri_encode())
	if err != OK:
		_finish("")


func _completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, generation: int) -> void:
	if generation != _generation:
		return
	var title := ""
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var json := JSON.new()
		if json.parse(body.get_string_from_utf8()) == OK and json.data is Dictionary:
			var value: Variant = json.data.get("title")
			if value is String:
				title = value.strip_edges().left(300)
	_finish(title)


func _finish(title: String) -> void:
	_generation += 1
	_cancel_request()
	resolved.emit(_url, title)


func _cancel_request() -> void:
	if _request:
		_request.cancel_request()
		_request.queue_free()
		_request = null


func _exit_tree() -> void:
	lookup("")
