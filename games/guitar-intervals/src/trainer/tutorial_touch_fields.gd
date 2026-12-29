extends Node
## Let WebKit handle the selection, long press and Paste at the actual field location.

const Titles = preload("res://src/trainer/tutorial_title.gd")
const P = preload("res://src/ui/instrument_theme.gd")

@onready var _field: Control = get_parent()
var _canvas: JavaScriptObject
var _element: JavaScriptObject
var _on_input: JavaScriptObject
var _on_paste: JavaScriptObject
var _last_rect := Rect2()
var _last_size := Vector2.ZERO
var _last_text := ""


func _ready() -> void:
	var doc := JavaScriptBridge.get_interface("document")
	_canvas = doc.getElementById("canvas")
	_element = doc.createElement("input" if _field is LineEdit else "textarea")
	if _field is LineEdit:
		_element.type = "url"
		_element.setAttribute("inputmode", "url")
		_on_paste = JavaScriptBridge.create_callback(_paste_link)
		_element.addEventListener("paste", _on_paste)
	_element.setAttribute("aria-label", _field.accessibility_name)
	_element.setAttribute("placeholder", _field.get("placeholder_text"))
	_element.setAttribute("autocapitalize", "off")
	_element.setAttribute("spellcheck", "false")
	_element.setAttribute("autocomplete", "off")
	_element.style.cssText = (
		"position:absolute;display:none;z-index:2;box-sizing:border-box;appearance:none;"
		+ "border:1px solid;border-radius:4px;font:16px -apple-system,sans-serif;"
		+ "padding:9px;margin:0;resize:none;-webkit-user-select:text;user-select:text;"
		+ "-webkit-touch-callout:default;touch-action:manipulation;outline-offset:-2px;"
	)
	_element.style.backgroundColor = "#" + P.KEY.to_html(false)
	_element.style.color = "#" + P.INK.to_html(false)
	_element.style.borderColor = "#" + P.LINE.to_html(false)
	_element.style.outlineColor = "#" + P.ROOT.to_html(false)
	_on_input = JavaScriptBridge.create_callback(_native_input)
	_element.addEventListener("input", _on_input)
	_canvas.insertAdjacentElement("afterend", _element)
	_field.focus_mode = Control.FOCUS_NONE
	_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field.visibility_changed.connect(_visibility_changed)
	_visibility_changed()


func _paste_link(args: Array) -> void:
	# A complete video URL replaces the previous one, even with no selection.
	# Keep native paste for the first link and partial edits.
	var event: JavaScriptObject = args[0]
	if event.clipboardData == null or _field.text.is_empty():
		return
	var pasted: String = event.clipboardData.getData("text/plain")
	if not Titles.canonical_url(pasted).is_empty():
		_element.select()


func _native_input(_args: Array) -> void:
	_last_text = _element.value
	if _field.text == _last_text:
		return
	var blocked := _field.is_blocking_signals()
	_field.set_block_signals(true)
	_field.text = _last_text
	_field.set_block_signals(blocked)
	if _field is LineEdit:
		_field.text_changed.emit(_last_text)
	else:
		_field.text_changed.emit()


func _visibility_changed() -> void:
	set_process(_field.is_visible_in_tree())
	if not is_processing():
		_hide()


func _hide() -> void:
	_element.blur()
	_element.style.display = "none"
	_last_rect = Rect2()


func _process(_delta: float) -> void:
	# Only cross the JavaScript bridge when the layout or the draft changes.
	var viewport_size := get_viewport().get_visible_rect().size
	var rect := _field.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _field.size)
	if not rect.has_area() or not Rect2(Vector2.ZERO, viewport_size).intersects(rect):
		if _last_rect.has_area():
			_hide()
		return
	if rect != _last_rect or viewport_size != _last_size:
		_last_rect = rect
		_last_size = viewport_size
		var scale := Vector2(_canvas.clientWidth, _canvas.clientHeight) / viewport_size
		_element.style.left = "%fpx" % (_canvas.offsetLeft + rect.position.x * scale.x)
		_element.style.top = "%fpx" % (_canvas.offsetTop + rect.position.y * scale.y)
		_element.style.width = "%fpx" % (rect.size.x * scale.x)
		_element.style.height = "%fpx" % (rect.size.y * scale.y)
		_element.style.display = "block"
	if _field.text != _last_text:
		_last_text = _field.text
		_element.value = _last_text


func _exit_tree() -> void:
	if _on_paste:
		_element.removeEventListener("paste", _on_paste)
	_element.removeEventListener("input", _on_input)
	_element.remove()
