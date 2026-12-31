extends RefCounted

const PATH := "user://game_menu.cfg"
var file := ConfigFile.new()
var defaults := {}
var labels := {}
var volume := 100
var muted := false

func restore() -> void:
	if FileAccess.file_exists(PATH) and file.load(PATH) != OK:
		push_warning("無法讀取選單設定。")
	var bus := AudioServer.get_bus_index("Master")
	volume = clampi(int(file.get_value("audio", "volume", roundi(db_to_linear(AudioServer.get_bus_volume_db(bus)) * 100))), 0, 100)
	muted = file.get_value("audio", "muted", AudioServer.is_bus_mute(bus)) == true
	_apply_audio()
	for setting in ProjectSettings.get_property_list():
		var path: String = setting.name
		if not path.begins_with("input/"):
			continue
		var action := path.trim_prefix("input/")
		if action.begins_with("ui_") or not InputMap.has_action(action):
			continue
		defaults[action] = ProjectSettings.get_setting(path).events.duplicate()
		_apply(action)

func action_names() -> Array:
	return defaults.keys()

func action_label(action: String) -> String:
	return labels.get(action, action.capitalize())

func set_audio(level: int, silent: bool) -> void:
	volume = clampi(level, 0, 100)
	muted = silent
	_apply_audio()
	file.set_value("audio", "volume", volume)
	file.set_value("audio", "muted", muted)
	_save()

func _apply_audio() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume / 100.0, 0.0001)))
	AudioServer.set_bus_mute(bus, muted or volume == 0)

func describe(action: String) -> String:
	var names := PackedStringArray()
	for event in InputMap.action_get_events(action):
		names.append(event.as_text().get_slice(" (", 0))
	return "未設定" if names.is_empty() else " / ".join(names)

# Replace the first binding of the chosen device type and retain all alternatives.
func _apply(action: String) -> void:
	var events: Array = defaults[action].duplicate()
	for kind in ["key", "mouse", "pad"]:
		var code = file.get_value("binding_" + kind, action, -1)
		if not code is int or code < 0:
			continue
		var replacement: InputEvent
		match kind:
			"key":
				if code == 0 or code >= KEY_UNKNOWN or code == KEY_ESCAPE: continue
				replacement = InputEventKey.new()
				replacement.physical_keycode = code
			"mouse":
				if code < 1 or code > MOUSE_BUTTON_XBUTTON2: continue
				replacement = InputEventMouseButton.new()
				replacement.button_index = code
			"pad":
				if code >= JOY_BUTTON_MAX or code == JOY_BUTTON_START: continue
				replacement = InputEventJoypadButton.new()
				replacement.button_index = code
		replacement.device = -1
		for i in events.size():
			if events[i] != null and events[i].get_class() == replacement.get_class():
				events[i] = replacement
				replacement = null
				break
		if replacement != null:
			events.append(replacement)
	InputMap.action_erase_events(action)
	for event in events:
		if event is InputEvent:
			InputMap.action_add_event(action, event)

func rebind(action: String, event: InputEvent) -> String:
	var kind: String
	var code: int
	if event is InputEventKey:
		kind = "key"
		code = event.physical_keycode
		if code in [0, KEY_UNKNOWN, KEY_ESCAPE, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META] or event.get_modifiers_mask() != 0:
			return "請按一個單鍵。Esc 取消。"
	elif event is InputEventMouseButton:
		kind = "mouse"
		code = event.button_index
	elif event is InputEventJoypadButton:
		kind = "pad"
		code = event.button_index
	else:
		return "請按鍵盤、滑鼠或手把按鈕。"
	for other in defaults:
		if other != action and InputMap.event_is_action(event, other, true):
			return "已用於「%s」，請換一個按鍵。" % action_label(other)
	file.set_value("binding_" + kind, action, code)
	_apply(action)
	_save()
	return ""

func reset_keys() -> void:
	for section in ["binding_key", "binding_mouse", "binding_pad"]:
		if file.has_section(section):
			file.erase_section(section)
	for action in defaults:
		_apply(action)
	_save()

func _save() -> void:
	if file.save(PATH) != OK:
		push_warning("這次設定已生效，但無法寫入檔案。")
