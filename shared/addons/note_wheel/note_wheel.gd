extends Control

## Selection is silent until a note is held. Signals carry MIDI note numbers.
signal selection_changed(midi: int)
signal note_started(midi: int)
signal note_changed(midi: int)
signal note_released

@export var automatic_input := true
@export var play_tone := true
@export var settings_path := "user://eight_note_wheel.cfg"
const NOTES := [60, 62, 64, 65, 67, 69, 71, 72]
const NAMES := ["Do", "Re", "Mi", "Fa", "Sol", "La", "Si", "高 Do"]
const COLORS := [Color("#9dbbff"), Color("#c8a9f1"), Color("#ffadba"), Color("#f1bc91"), Color("#88e4cf"), Color("#abd893"), Color("#bdd7ed"), Color("#ffe197")]
var settings := preload("wheel_settings.gd").new()
var selected := 0
var cursor := Vector2.ZERO
var held := false
var _mouse_down := false
var _trigger_down := false
var _trigger_blocked := false
var _focused := true
var _pad := -1
var _axes := Vector2.ZERO
var _pressure := 0.0
var _aim_dirty := false
var _tone: AudioStreamPlayer
var _font := SystemFont.new()

func _ready() -> void:
	_font.font_names = PackedStringArray(["PingFang TC", "Noto Sans CJK TC", "sans-serif"])
	settings.storage_path = settings_path
	settings.restore(Rect2(Vector2.ZERO, size))
	resized.connect(func(): settings.fit(Rect2(Vector2.ZERO, size)); queue_redraw())
	settings.pad_tuning_changed.connect(func(): _aim_dirty = true)
	get_window().focus_exited.connect(func():
		_focused = false
		cancel())
	get_window().focus_entered.connect(func():
		_focused = true
		if automatic_input: _resample_pad())
	Input.joy_connection_changed.connect(_joy_connection_changed)
	visibility_changed.connect(func():
		if not is_visible_in_tree(): cancel()
		elif automatic_input: _resample_pad())
	if play_tone:
		_make_tone()

func _make_tone() -> void:
	var data := PackedByteArray()
	data.resize(256)
	for i in 128:
		data.encode_s16(i * 2, roundi(4500.0 * sin(TAU * i / 128.0)))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 33488
	wave.data = data
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = 128
	_tone = AudioStreamPlayer.new()
	_tone.stream = wave
	add_child(_tone)

static func direction(index: int) -> Vector2:
	return Vector2.DOWN.rotated(index * TAU / 8.0)

func midi() -> int:
	return NOTES[selected]

func mouse_move(delta: Vector2) -> void:
	_select((cursor + delta).limit_length(settings.radius), 0.4, settings.resistance_degrees)

func pad_aim(axes: Vector2) -> void:
	_select(axes.limit_length(1.0) * settings.radius, settings.pad_deadzone_percent / 100.0, settings.pad_resistance_degrees)

func _select(offset: Vector2, deadzone: float, resistance: int) -> void:
	cursor = offset
	queue_redraw()
	if offset.is_zero_approx() or offset.length() < settings.radius * deadzone:
		return
	var angle := direction(selected).angle_to(offset)
	if absf(angle) <= PI / 8 + deg_to_rad(resistance):
		return
	var next := posmod(roundi(direction(0).angle_to(offset) / (TAU / 8)), 8)
	if selected == next:
		return
	selected = next
	selection_changed.emit(midi())
	if held:
		if _tone: _tone.pitch_scale = pow(2, (midi() - 60) / 12.0)
		note_changed.emit(midi())

func set_held(down: bool) -> void:
	if down == held:
		return
	held = down
	if down:
		if _tone:
			_tone.pitch_scale = pow(2, (midi() - 60) / 12.0)
			_tone.play()
		note_started.emit(midi())
	else:
		if _tone: _tone.stop()
		note_released.emit()

func cancel() -> void:
	settings.finish_drag()
	_mouse_down = false
	_trigger_down = false
	_trigger_blocked = _pressure > 0.3
	set_held(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_node_ready():
		cancel()
	if what == NOTIFICATION_UNPAUSED and automatic_input and is_node_ready():
		_resample_pad()

func _resample_pad() -> void:
	var devices := Input.get_connected_joypads()
	if _pad == -1 and not devices.is_empty():
		_pad = devices[0]
	if _pad in devices:
		_axes = Vector2(Input.get_joy_axis(_pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(_pad, JOY_AXIS_RIGHT_Y))
		_pressure = Input.get_joy_axis(_pad, JOY_AXIS_TRIGGER_RIGHT)
		_trigger_blocked = _pressure > 0.3
		_aim_dirty = true

func _joy_connection_changed(device: int, connected: bool) -> void:
	if automatic_input and device == _pad and not connected:
		_pressure = 0.0
		_axes = Vector2.ZERO
		_pad = -1
		_trigger_down = false
		set_held(_mouse_down)

func _input(event: InputEvent) -> void:
	# A release can land over another Control after the press started in the world.
	if automatic_input and settings.editing and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			settings.finish_drag()
	if automatic_input and _mouse_down and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_mouse_down = false
			set_held(_trigger_down)

func _unhandled_input(event: InputEvent) -> void:
	if not automatic_input or not _focused or not is_visible_in_tree(): return
	if settings.editing:
		if event is InputEventMouse:
			settings.handle(make_input_local(event), Rect2(Vector2.ZERO, size))
			queue_redraw()
		return
	if event is InputEventMouseMotion:
		mouse_move(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_down = event.pressed
		set_held(_mouse_down or _trigger_down)
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_RIGHT]:
		if _pad != -1 and event.device != _pad: return
		_pad = event.device
		match event.axis:
			JOY_AXIS_RIGHT_X: _axes.x = event.axis_value; _aim_dirty = true
			JOY_AXIS_RIGHT_Y: _axes.y = event.axis_value; _aim_dirty = true
			JOY_AXIS_TRIGGER_RIGHT: _pressure = event.axis_value

func _physics_process(_delta: float) -> void:
	if not automatic_input or not _focused or not is_visible_in_tree() or settings.editing: return
	if _pressure <= 0.3:
		_trigger_blocked = false
		_trigger_down = false
		set_held(_mouse_down)
	if _aim_dirty:
		pad_aim(_axes)
		_aim_dirty = false
	if not _trigger_blocked and _pressure >= 0.5:
		_trigger_down = true
		set_held(true)

func set_editing(enabled: bool) -> void:
	cancel()
	settings.editing = enabled
	queue_redraw()

func _draw() -> void:
	var center := settings.center
	var radius := settings.radius
	var mint := Color("#98f1d5")
	draw_circle(center, radius, Color("#2c2b42", 0.9), true, -1, true)
	draw_arc(center, radius, 0, TAU, 80, mint if settings.editing else Color("#8e879a"), 2, true)
	for i in 8:
		var d := direction(i)
		var edge := d.rotated(-PI / 8)
		draw_line(center + edge * radius * 0.42, center + edge * radius, Color("#5c586a"), 1, true)
		draw_circle(center + d * radius * 0.78, 4 if i == selected else 2, COLORS[i], true, -1, true)
		var at := center + d * (radius + 16) + Vector2(-25, 5)
		draw_string_outline(_font, at, NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, 50, 14, 3, Color("#292942"))
		draw_string(_font, at, NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, 50, 14, COLORS[i])
	if settings.editing:
		draw_line(center - Vector2(6,0), center + Vector2(6,0), mint, 2)
		draw_line(center - Vector2(0,6), center + Vector2(0,6), mint, 2)
		draw_circle(center + Vector2.RIGHT.rotated(PI / 8) * radius, 6, mint, true, -1, true)
	else:
		draw_circle(center + cursor, 3.5, Color("#f6eee0"), true, -1, true)

## Embed these controls in any settings container, including a paused menu.
func add_wheel_controls(body: VBoxContainer) -> void:
	_slider(body, "半徑", settings.radius, settings.MIN_RADIUS, settings.MAX_RADIUS, " px",
		func(v): settings.set_radius(v, Rect2(Vector2.ZERO, size)); queue_redraw())
	_slider(body, "滑鼠阻力", settings.resistance_degrees, 0, settings.MAX_RESISTANCE_DEGREES, "°",
		func(v): settings.adjust_resistance(roundi(v) - settings.resistance_degrees))
	_hint(body, "阻力越高，越過分界後要再多轉一些才會換音。")

func add_pad_controls(body: VBoxContainer) -> HSlider:
	var first := _slider(body, "八音輪死區", settings.pad_deadzone_percent, 0, settings.MAX_PAD_DEADZONE_PERCENT, "%", settings.set_pad_deadzone)
	_hint(body, "推過這個距離才選音；回到中心會保留上一個音。")
	_slider(body, "換音阻力", settings.pad_resistance_degrees, 0, settings.MAX_RESISTANCE_DEGREES, "°", settings.set_pad_resistance)
	_hint(body, "越過兩音分界後，再多轉這個角度才換音。")
	return first

func _hint(body: VBoxContainer, caption: String) -> void:
	var label := Label.new()
	label.text = caption
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 14)
	body.add_child(label)

func _slider(body: VBoxContainer, caption: String, value: float, minimum: int, maximum: int, suffix: String, change: Callable) -> HSlider:
	var row := HBoxContainer.new()
	body.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 86
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 1
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var readout := Label.new()
	readout.custom_minimum_size.x = 56
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	readout.text = str(roundi(value)) + suffix
	row.add_child(readout)
	slider.value_changed.connect(func(v):
		readout.text = str(roundi(v)) + suffix
		change.call(roundi(v)))
	slider.gui_input.connect(_slider_input.bind(slider))
	return slider

func _slider_input(event: InputEvent, slider: HSlider) -> void:
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT: slider.value -= slider.step
			JOY_BUTTON_DPAD_RIGHT: slider.value += slider.step
			_: return
		slider.accept_event()
