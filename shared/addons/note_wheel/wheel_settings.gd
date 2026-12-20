extends RefCounted

signal pad_tuning_changed

const MAX_PAD_DEADZONE_PERCENT := 85
const MIN_RADIUS := 30.0
const MAX_RADIUS := 110.0
const MAX_RESISTANCE_DEGREES := 15
const LABEL_SPACE := 32.0
var storage_path := "user://eight_note_wheel.cfg"
var center := Vector2.ZERO
var radius := 42.0
# The previous dot-product margin of 0.080 held the note about 6° beyond the seam.
var resistance_degrees := 6
var pad_resistance_degrees := 6
var pad_deadzone_percent := 40
var editing := false
var resizing := false
var dragging := false
var offset := Vector2.ZERO

func restore(bounds: Rect2) -> void:
	center = bounds.position + Vector2(bounds.size.x - 88, 86)
	var config := ConfigFile.new()
	if not storage_path.is_empty() and config.load(storage_path) == OK:
		var xy = config.get_value("wheel", "center", center)
		var r = config.get_value("wheel", "radius", radius)
		if xy is Vector2 and xy.is_finite():
			center = xy
		if (r is float or r is int) and is_finite(r):
			radius = clampf(r, MIN_RADIUS, MAX_RADIUS)
		var degrees = config.get_value("wheel", "resistance_degrees", resistance_degrees)
		if (degrees is int or degrees is float) and is_finite(degrees):
			resistance_degrees = clampi(roundi(degrees), 0, MAX_RESISTANCE_DEGREES)
		var pad_degrees = config.get_value("wheel", "pad_resistance_degrees", resistance_degrees)
		if pad_degrees is int:
			pad_resistance_degrees = clampi(pad_degrees, 0, MAX_RESISTANCE_DEGREES)
		var percent = config.get_value("wheel", "pad_deadzone_percent", pad_deadzone_percent)
		if percent is int:
			pad_deadzone_percent = clampi(percent, 0, MAX_PAD_DEADZONE_PERCENT)
	fit(bounds)

func set_pad_deadzone(percent: int) -> void:
	var next := clampi(percent, 0, MAX_PAD_DEADZONE_PERCENT)
	if next != pad_deadzone_percent:
		pad_deadzone_percent = next
		_save({"pad_deadzone_percent": next})
		pad_tuning_changed.emit()

func set_pad_resistance(degrees: int) -> void:
	var next := clampi(degrees, 0, MAX_RESISTANCE_DEGREES)
	if next != pad_resistance_degrees:
		pad_resistance_degrees = next
		_save({"pad_resistance_degrees": next})
		pad_tuning_changed.emit()

func adjust_resistance(step: int) -> void:
	var next := clampi(resistance_degrees + step, 0, MAX_RESISTANCE_DEGREES)
	if next != resistance_degrees:
		resistance_degrees = next
		_save({"resistance_degrees": next})

func fit(bounds: Rect2) -> void:
	var pad := Vector2.ONE * (radius + LABEL_SPACE)
	pad = pad.min(bounds.size * 0.5)
	center = center.clamp(bounds.position + pad, bounds.end - pad)

func handle(event: InputEvent, bounds: Rect2) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var distance := center.distance_to(event.position)
			resizing = absf(distance - radius) <= 10.0
			dragging = not resizing and distance < radius
			offset = center - event.position
		else:
			finish_drag()
	elif event is InputEventMouseMotion:
		if resizing:
			radius = clampf(center.distance_to(event.position), MIN_RADIUS, MAX_RADIUS)
		elif dragging:
			center = event.position + offset
		fit(bounds)

func finish_drag() -> void:
	if dragging or resizing:
		_save({"center": center, "radius": radius})
	dragging = false
	resizing = false

func _save(values: Dictionary) -> void:
	if storage_path.is_empty():
		return
	var config := ConfigFile.new()
	if FileAccess.file_exists(storage_path) and config.load(storage_path) != OK:
		push_warning("八音輪設定無法讀取，本次變更僅在遊戲內生效。")
		return
	# Freeze the previous shared value when an older profile is first edited.
	if not config.has_section_key("wheel", "pad_resistance_degrees"):
		config.set_value("wheel", "pad_resistance_degrees", pad_resistance_degrees)
	for key in values:
		config.set_value("wheel", key, values[key])
	if config.save(storage_path) != OK:
		push_warning("八音輪設定本次生效，下次開啟時需重新調整。")

func set_radius(value: float, bounds: Rect2) -> void:
	radius = clampf(value, MIN_RADIUS, MAX_RADIUS)
	fit(bounds)
	_save({"center": center, "radius": radius})
