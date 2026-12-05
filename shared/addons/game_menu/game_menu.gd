extends CanvasLayer

## Instance once per scene, or add game_menu.tscn to Project Settings > Autoload.
signal opened
signal resumed
@export var action_labels: Dictionary[String, String] = {}
@export var preview_sound: AudioStream

const INK := Color("#252b3d")
const PANEL := Color("#30394b")
const PAPER := Color("#f8eedc")
const MINT := Color("#a0e2cf")

var prefs
var shade := ColorRect.new()
var panel := Panel.new()
var left := VBoxContainer.new()
var pages := VBoxContainer.new()
var content_scroll := ScrollContainer.new()
var preview := AudioStreamPlayer.new()
var waiting := ""
var feedback: Label
var pending := Callable()
var nav_buttons := {}
var bind_buttons := {}
var _was_paused := false
var _mouse_mode := Input.MOUSE_MODE_VISIBLE
var _owns_pause := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color("#141a29bf")
	shade.add_child(panel)
	panel.size = Vector2(730, 406)
	panel.add_theme_stylebox_override("panel", _box(INK))
	shade.resized.connect(_fit)
	_fit()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang TC", "Noto Sans CJK TC", "sans-serif"])
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_color", "Button", PAPER)
	theme.set_stylebox("normal", "Button", _box(PANEL))
	theme.set_stylebox("hover", "Button", _box(Color("#46566a")))
	theme.set_stylebox("pressed", "Button", _box(Color("#566e72")))
	var focus_outline := _box(Color.TRANSPARENT)
	focus_outline.set_border_width_all(2)
	focus_outline.border_color = MINT
	theme.set_stylebox("focus", "Button", focus_outline)
	panel.theme = theme
	var navigation := ScrollContainer.new()
	panel.add_child(navigation)
	navigation.position = Vector2(18, 18)
	navigation.size = Vector2(182, 370)
	navigation.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	navigation.follow_focus = true
	navigation.add_child(left)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	panel.add_child(content_scroll)
	content_scroll.position = Vector2(210, 18)
	content_scroll.size = Vector2(504, 370)
	content_scroll.follow_focus = true
	content_scroll.add_child(pages)
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_theme_constant_override("separation", 9)
	add_child(preview)
	_title(left, "系統選單", 24)
	_nav("繼續遊戲", resume)
	_nav("聲音", _sound)
	_nav("操作與改鍵", _controls)
	_configure_menu()
	if prefs == null:
		prefs = preload("preferences.gd").new()
		prefs.labels = action_labels
		prefs.restore()
	add_menu_action("重試本場", _retry, "重新開始目前場景？這一場的進度會重設。")
	add_menu_action("離開遊戲", _quit, "結束遊戲？未儲存的進度會遺失。")

## Override to register game pages or supply an existing preferences model.
func _configure_menu() -> void:
	pass

func _fit() -> void:
	var factor := clampf(minf(shade.size.x / 750.0, shade.size.y / 426.0), 0.01, 1.0)
	panel.scale = Vector2.ONE * factor
	panel.position = ((shade.size - panel.size * factor) * 0.5).round()

func _nav(caption: String, action: Callable) -> void:
	nav_buttons[caption] = _button(left, caption, action)

## The builder receives a fresh VBoxContainer each time its page opens.
func add_settings_page(caption: String, build: Callable) -> void:
	_nav(caption, func():
		_page(caption)
		build.call(pages))

func add_menu_action(caption: String, run: Callable, confirmation := "", accept_caption := "") -> void:
	if confirmation.is_empty():
		_nav(caption, run)
	else:
		var accept := caption if accept_caption.is_empty() else accept_caption
		_nav(caption, _confirm.bind(accept, confirmation, run))

## Callbacks return true on success. Games own save data and scene reconstruction.
func add_progress_actions(save_game: Callable, load_game: Callable) -> void:
	if save_game.is_valid():
		add_menu_action("儲存進度", _save_progress.bind(save_game))
	if load_game.is_valid():
		add_menu_action("讀取進度", _load_progress.bind(load_game),
			"讀取上次儲存的進度？目前未儲存的進度會遺失。")

func _save_progress(save_game: Callable) -> void:
	_page("儲存進度")
	var saved: bool = save_game.call()
	_title(pages, "已儲存進度。" if saved else "儲存失敗，請重試。")

func _load_progress(load_game: Callable) -> void:
	if load_game.call():
		resume()
	else:
		_page("讀取進度")
		_title(pages, "無法讀取存檔，請確認已有儲存進度。")
		nav_buttons["讀取進度"].grab_focus()

func _box(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style

func _title(parent: Control, caption: String, size_px := 16) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", size_px)
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _page(title: String) -> void:
	waiting = ""
	pending = Callable()
	content_scroll.scroll_vertical = 0
	bind_buttons.clear()
	for child in pages.get_children():
		pages.remove_child(child)
		child.queue_free()
	_title(pages, title, 23)

func open() -> void:
	if visible:
		return
	_was_paused = get_tree().paused
	_mouse_mode = Input.mouse_mode
	_owns_pause = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	opened.emit()
	show()
	_sound()
	nav_buttons["繼續遊戲"].grab_focus()

func _release_pause() -> void:
	if _owns_pause:
		_owns_pause = false
		get_tree().paused = _was_paused
		Input.mouse_mode = _mouse_mode

func _exit_tree() -> void:
	_release_pause()

func resume() -> void:
	if not visible:
		return
	waiting = ""
	pending = Callable()
	preview.stop()
	hide()
	_release_pause()
	resumed.emit()

func _input(event: InputEvent) -> void:
	var toggle: bool = (event is InputEventKey and event.keycode == KEY_ESCAPE) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START)
	if toggle and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		if not waiting.is_empty():
			var action := waiting
			_controls()
			bind_buttons[action].grab_focus()
		elif visible:
			resume()
		else:
			open()
		return
	if not visible or waiting.is_empty() or not event.is_pressed() or event.is_echo():
		return
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	var error: String = prefs.rebind(waiting, event)
	if error.is_empty():
		var action := waiting
		_controls()
		bind_buttons[action].grab_focus()
	else:
		feedback.text = error

func add_slider(body: VBoxContainer, title: String, value: float, minimum: float, maximum: float, suffix: String, change: Callable) -> HSlider:
	var row := HBoxContainer.new()
	body.add_child(row)
	var label := _title(row, title)
	label.custom_minimum_size.x = 86
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 1
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var readout := _title(row, str(roundi(value)) + suffix)
	readout.custom_minimum_size.x = 56
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(v: float):
		readout.text = str(roundi(v)) + suffix
		change.call(v))
	return slider

func _sound() -> void:
	_page("聲音")
	add_slider(pages, "總音量", prefs.volume, 0, 100, "%",
		func(v): prefs.set_audio(roundi(v), prefs.muted))
	var mute := CheckBox.new()
	mute.text = "靜音"
	mute.button_pressed = prefs.muted
	pages.add_child(mute)
	mute.toggled.connect(func(on: bool): prefs.set_audio(prefs.volume, on))
	_sound_extras()
	_title(pages, "音量與操作設定會自動保存。", 14)

func _sound_extras() -> void:
	if preview_sound != null:
		_button(pages, "試聽", func():
			preview.stream = preview_sound
			preview.play())

func _actions() -> Array:
	return prefs.action_names()

func _controls() -> void:
	_page("操作與改鍵")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	pages.add_child(grid)
	for action: String in _actions():
		var b := _button(grid, prefs.action_label(action) + "　" + prefs.describe(action), _listen.bind(action))
		b.custom_minimum_size.x = 228
		b.clip_text = true
		b.tooltip_text = b.text
		bind_buttons[action] = b
	if bind_buttons.is_empty():
		_title(pages, "目前沒有可重新綁定的遊戲動作。")
		return
	feedback = _title(pages, "選一個動作後按新鍵。Esc 取消改鍵。", 14)
	_button(pages, "還原預設按鍵", _reset_keys)

func _reset_keys() -> void:
	prefs.reset_keys()
	_controls()
	nav_buttons["操作與改鍵"].grab_focus()

func _listen(action: String) -> void:
	waiting = action
	feedback.text = "「%s」的新按鍵？　Esc 取消" % prefs.action_label(action)

func _confirm(caption: String, message: String, run: Callable) -> void:
	_page(caption)
	pending = run
	_title(pages, message)
	var cancel := _button(pages, "取消", func():
		_sound()
		nav_buttons["繼續遊戲"].grab_focus())
	_button(pages, caption, _accept)
	cancel.grab_focus()

func _accept() -> void:
	var run := pending
	pending = Callable()
	if run.is_valid():
		run.call()

func _retry() -> void:
	var tree := get_tree()
	if tree.current_scene != null and not tree.current_scene.scene_file_path.is_empty():
		resume()
		tree.reload_current_scene.call_deferred()
	else:
		_page("重試本場")
		_title(pages, "無法重新載入目前場景。")

func _quit() -> void:
	get_tree().quit()
