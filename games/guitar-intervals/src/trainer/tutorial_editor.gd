extends VBoxContainer
## Review a suggested drill before starting. A late title can only fill untouched fields.
signal start_requested(config: Dictionary)

const Titles = preload("res://src/trainer/tutorial_title.gd")
const Suggestions = preload("res://src/trainer/tutorial_suggestion.gd")
const Chords = preload("res://src/theory/inversion_theory.gd")
const Theory = preload("res://src/theory/fretboard_theory.gd")
const P = preload("res://src/ui/instrument_theme.gd")
const StringGroupKey = preload("res://src/ui/string_group_key.gd")
const EXAMPLE_URL := "https://www.youtube.com/watch?v=K7F5JDC621M"
const MODES := {"arpeggio": "逐音琶音", "inversion": "和弦轉位"}
const FIELDS := {"root": "根音", "kind": "和弦", "inversion": "轉位", "count": "弦數", "first": "弦組"}
const INVERSIONS := ["原位", "第一轉位", "第二轉位", "第三轉位"]
const KIND_ORDER := [0, 1, 6, 4, 5, 10, 11, 8, 9, 2, 3, 7, 12, 13]

var link_input := LineEdit.new()
var section_input := TextEdit.new()
var lookup_status := Label.new()
var review_status := Label.new()
var start_button := Button.new()
var example_button := Button.new()
var config: Dictionary = {}

var title_loader := Titles.new()
var video_url := ""
var video_title := ""
var loading_title := false
var suggested := {}
var suggestion_source := ""
var overrides := {}
var open_field := ""
var section := VBoxContainer.new()
var review := VBoxContainer.new()
var fields := HFlowContainer.new()
var choices := HFlowContainer.new()
var mode_keys := {}
var field_keys := {}
var reset_button := Button.new()
var _web_paste: JavaScriptObject
var _web_shortcut: JavaScriptObject


func _ready() -> void:
	add_theme_constant_override("separation", 9)
	add_child(title_loader)
	title_loader.resolved.connect(_title_resolved)

	var link_row := HBoxContainer.new()
	add_child(link_row)
	link_input.placeholder_text = "貼上 YouTube 教學影片連結"
	link_input.accessibility_name = link_input.placeholder_text
	link_input.custom_minimum_size = Vector2(100, 46)
	link_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	link_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	link_row.add_child(link_input)
	link_input.text_changed.connect(_link_changed)
	example_button.text = "用範例連結"
	_add_key(link_row, example_button, _use_example)
	_add_label(self, lookup_status)

	add_child(section)
	section.add_theme_constant_override("separation", 4)
	var caption := Label.new()
	caption.text = "段落說明（選填）"
	_add_label(section, caption)
	section_input.placeholder_text = "例如 Cm7 第一轉位，練第 2–5 弦"
	section_input.accessibility_name = "段落說明"
	section_input.custom_minimum_size.y = 66
	section_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	section_input.add_theme_stylebox_override("normal", P.panel(P.KEY, P.LINE, 4, 9))
	var focus := P.panel(Color.TRANSPARENT, P.ROOT, 4, 0)
	focus.set_border_width_all(2)
	section_input.add_theme_stylebox_override("focus", focus)
	section_input.add_theme_color_override("font_color", P.INK)
	section_input.add_theme_color_override("caret_color", P.INK)
	section_input.add_theme_color_override("font_placeholder_color", P.MUTED)
	section.add_child(section_input)
	section_input.text_changed.connect(_suggest)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", P.panel(P.CASE, P.LINE, 6, 12))
	section.add_child(panel)
	panel.add_child(review)
	review.add_theme_constant_override("separation", 8)
	_add_label(review, review_status)
	var modes := HFlowContainer.new()
	review.add_child(modes)
	for mode: String in MODES:
		var key := Button.new()
		key.text = MODES[mode]
		key.toggle_mode = true
		_add_key(modes, key, choose.bind("mode", mode))
		mode_keys[mode] = key
	review.add_child(fields)
	for field: String in FIELDS:
		var key := Button.new()
		key.toggle_mode = true
		_add_key(fields, key, _toggle_field.bind(field))
		field_keys[field] = key
	review.add_child(choices)
	var actions := HFlowContainer.new()
	review.add_child(actions)
	start_button.text = "開始練習"
	start_button.add_theme_stylebox_override("normal", P.key(P.ROOT))
	start_button.add_theme_stylebox_override("hover", P.key(P.ROOT.lightened(0.09)))
	_add_key(actions, start_button, _start)
	reset_button.text = "重新套用建議"
	_add_key(actions, reset_button, _reset)
	_link_changed("")
	if OS.has_feature("web"):
		var window := JavaScriptBridge.get_interface("window")
		_web_shortcut = JavaScriptBridge.create_callback(_on_web_shortcut)
		_web_paste = JavaScriptBridge.create_callback(_on_web_paste)
		window.addEventListener("keydown", _web_shortcut, true)
		window.addEventListener("paste", _web_paste, true)


func _exit_tree() -> void:
	if _web_paste:
		var window := JavaScriptBridge.get_interface("window")
		window.removeEventListener("keydown", _web_shortcut, true)
		window.removeEventListener("paste", _web_paste, true)


func _handles_web_input(event: JavaScriptObject) -> bool:
	if not is_visible_in_tree() or not (link_input.has_focus() or section_input.has_focus()):
		return false
	# On touch devices the browser's native input/textarea already forwards its
	# complete value and caret to Godot. The desktop IME div only forwards composition.
	var element = event.target
	return element != null and (element.tagName in ["CANVAS", "BODY"] or element.isContentEditable == true)


func _on_web_shortcut(args: Array) -> void:
	var event: JavaScriptObject = args[0]
	if not _handles_web_input(event) or event.altKey or not (event.metaKey or event.ctrlKey):
		return
	match str(event.key).to_lower():
		"v":
			# Allow the browser to deliver the real paste event. The engine's V
			# handler can otherwise paste its previous asynchronous clipboard value.
			event.stopImmediatePropagation()
		"a":
			event.stopImmediatePropagation()
			event.preventDefault()
			if link_input.has_focus():
				link_input.select_all()
			else:
				section_input.select_all()


func _on_web_paste(args: Array) -> void:
	var event: JavaScriptObject = args[0]
	if not _handles_web_input(event) or event.clipboardData == null:
		return
	var pasted: String = event.clipboardData.getData("text/plain")
	if pasted.is_empty():
		return
	event.preventDefault()
	event.stopImmediatePropagation()
	if link_input.has_focus():
		var single_line := pasted.replace("\r", "").replace("\n", "")
		var caret := link_input.caret_column
		if link_input.has_selection():
			caret = link_input.get_selection_from_column()
			link_input.delete_text(caret, link_input.get_selection_to_column())
			link_input.deselect()
			link_input.caret_column = caret
		link_input.insert_text_at_caret(single_line)
		link_input.text_changed.emit(link_input.text)
	else:
		section_input.insert_text_at_caret(pasted.replace("\r\n", "\n").replace("\r", "\n"))


func _add_label(parent: Control, label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", P.INK)
	parent.add_child(label)


func _add_key(parent: Container, key: Button, action: Callable) -> void:
	key.custom_minimum_size = key.custom_minimum_size.max(Vector2(44, 44))
	key.add_theme_stylebox_override("hover_pressed", P.key(P.SCREEN, true))
	parent.add_child(key)
	key.pressed.connect(action)


func _use_example() -> void:
	link_input.text = EXAMPLE_URL
	_link_changed(EXAMPLE_URL)


func _link_changed(raw: String) -> void:
	var url: String = Titles.canonical_url(raw)
	if url != video_url:
		video_url = url
		video_title = ""
		overrides.clear()
		open_field = ""
		section_input.text = ""
		loading_title = not url.is_empty()
		title_loader.lookup(url)
	section.visible = not url.is_empty()
	if url.is_empty():
		lookup_status.text = "請貼上單支 YouTube 影片的網址。" if not raw.strip_edges().is_empty() else ""
		lookup_status.visible = not lookup_status.text.is_empty()
		config.clear()
		start_button.disabled = true
	else:
		_suggest()


func _title_resolved(url: String, title: String) -> void:
	if url.is_empty() or url != video_url:
		return
	video_title = title
	loading_title = false
	_suggest()


func _suggest() -> void:
	if video_url.is_empty():
		return
	suggested = Suggestions.infer(video_title, section_input.text)
	suggestion_source = "依影片標題建議"
	if not section_input.text.strip_edges().is_empty():
		var section_fields: Dictionary = Suggestions.infer("", section_input.text)
		if not section_fields.is_empty():
			suggestion_source = "依段落說明建議" if section_fields == suggested else "依標題與段落說明建議"
	lookup_status.visible = true
	if loading_title:
		lookup_status.text = "正在讀取影片標題…"
	elif video_title.is_empty():
		lookup_status.text = "讀不到影片標題。可以在下方貼上標題或段落說明。"
	else:
		lookup_status.text = video_title
	_refresh()


func choose(field: String, value: Variant) -> void:
	if video_url.is_empty():
		return
	overrides[field] = value
	if field == "mode" and config.mode != value:
		# These fields have a different meaning or range in a three-note arpeggio.
		for dependent in ["kind", "inversion", "count"]:
			overrides.erase(dependent)
	elif field == "count" and int(config.first) + int(value) > 7:
		overrides["first"] = 7 - int(value)
	open_field = ""
	_refresh()


func _reset() -> void:
	overrides.clear()
	open_field = ""
	_refresh()


func _toggle_field(field: String) -> void:
	open_field = "" if open_field == field else field
	_refresh()


func _refresh() -> void:
	var picked := suggested.duplicate()
	picked.merge(overrides, true)
	var mode: String = picked.get("mode", "")
	var kind: int = picked.get("kind", 0)
	if mode == "arpeggio" and not overrides.has("mode"):
		if int(overrides.get("kind", 0)) > 1 or int(overrides.get("count", 3)) > 3 or int(overrides.get("inversion", 0)) > 0:
			mode = "inversion"
	var arpeggio := mode == "arpeggio"
	if arpeggio and kind not in [0, 1]:
		kind = 0
	var count: int = 3 if arpeggio else int(picked.get("count", Chords.definition(kind).full_tones.size()))
	if overrides.has("first") and not overrides.has("count"):
		count = mini(count, 7 - int(overrides.first))
	var first: int = clampi(int(picked.get("first", 1)), 1, 7 - count)
	config = {"url": video_url, "mode": mode, "root": int(picked.get("root", 0)), "kind": kind,
		"inversion": 0 if arpeggio else int(picked.get("inversion", 0)), "count": count, "first": first}
	var playable := Chords.playable_inversions(kind, config.root, count, first)
	var problem := ""
	if mode == "inversion" and config.inversion not in playable:
		problem = "這個弦組沒有符合的指法，請改轉位或弦組。"
		if count == 3 and config.inversion == 2 and Chords.definition(kind).full_tones.size() == 4 and Chords.supports_count(kind, 3):
			problem = "三弦配置會省略五度。要練第二轉位，請選四或五條弦。"
	start_button.disabled = mode.is_empty() or not problem.is_empty()
	for id: String in mode_keys:
		mode_keys[id].set_pressed_no_signal(mode == id)
	fields.visible = not mode.is_empty()
	var defaults := PackedStringArray()
	for field: String in FIELDS:
		var key: Button = field_keys[field]
		key.visible = not arpeggio or field not in ["inversion", "count"]
		key.text = "%s  %s" % [FIELDS[field], _value_label(field, config[field])]
		key.accessibility_name = "修改" + key.text
		key.set_pressed_no_signal(open_field == field)
		if key.visible and not picked.has(field):
			defaults.append(FIELDS[field])
	_show_choices(playable)
	reset_button.visible = not overrides.is_empty() and not suggested.is_empty()
	if not problem.is_empty():
		review_status.text = problem
	elif mode.is_empty():
		review_status.text = "可以先選練習方式，或補充段落說明。"
	else:
		var source := suggestion_source if suggested.has("mode") and overrides.is_empty() else "自訂練習"
		review_status.text = source if defaults.is_empty() else "%s　·　%s採用預設" % [source, "、".join(defaults)]
	review_status.add_theme_color_override("font_color", P.ERROR if not problem.is_empty() else P.INK)


func _value_label(field: String, value: int) -> String:
	match field:
		"root": return Theory.NOTE_NAMES[value]
		"kind": return {0: "大三", 1: "小三"}.get(value, Chords.definition(value).suffix)
		"inversion": return INVERSIONS[value]
		"count": return "%d 條" % value
		"first": return "%d–%d" % [value, value + int(config.count) - 1]
	return ""


func _show_choices(playable: Array[int]) -> void:
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	choices.visible = not open_field.is_empty() and fields.visible
	if not choices.visible:
		return
	var values: Array
	match open_field:
		"root": values = range(12)
		"kind": values = [0, 1] if config.mode == "arpeggio" else KIND_ORDER
		"count": values = [3, 4, 5]
		"first": values = range(1, 8 - int(config.count))
		"inversion": values = range(Chords.definition(config.kind).full_tones.size())
	for value: int in values:
		var key: Button
		if open_field == "first":
			var string_key := StringGroupKey.new()
			string_key.configure(value, config.count)
			key = string_key
		else:
			key = Button.new()
			key.text = _value_label(open_field, value)
		key.toggle_mode = true
		key.set_pressed_no_signal(config[open_field] == value)
		if open_field == "inversion":
			key.disabled = value not in playable
		elif open_field == "count":
			key.disabled = not Chords.supports_count(config.kind, value)
		_add_key(choices, key, choose.bind(open_field, value))


func _start() -> void:
	if start_button.disabled:
		return
	start_requested.emit(config.duplicate())
