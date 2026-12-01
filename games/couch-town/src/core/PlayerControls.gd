extends Node

## 同屏四人輸入。鍵盤槽與手把裝置 ID 分開；ID 不一定連續，也不是玩家編號。
## P1：WASD／E／Q／Space。P2：方向鍵／Enter／右 Shift 或 /／句點。
## P3：IJKL／O／U／P。P4：數字鍵盤 8456／1／7／3。
## 憋氣（按住）：P1 空白鍵、P2 句點或數字鍵 0、手把 B。
## 手把：左搖桿／十字鍵移動、A 互動、Y 變身。
## 鍵盤事件用 device -1；手把事件只綁該槽目前分配的實際 device。

signal device_slots_changed
signal slot_disconnected(slot: int, device: int)

const ACTIONS := ["left", "right", "up", "down", "interact", "transform", "breath"]

const KEYS := {
	1: {
		"left": [KEY_A],
		"right": [KEY_D],
		"up": [KEY_W],
		"down": [KEY_S],
		"interact": [KEY_E],
		"transform": [KEY_Q],
		"breath": [KEY_SPACE],
	},
	2: {
		"left": [KEY_LEFT],
		"right": [KEY_RIGHT],
		"up": [KEY_UP],
		"down": [KEY_DOWN],
		"interact": [KEY_ENTER, KEY_KP_ENTER],
		"transform": [KEY_SHIFT, KEY_SLASH],
		"breath": [KEY_PERIOD, KEY_KP_0],
	},
	3: {
		"left": [KEY_J], "right": [KEY_L], "up": [KEY_I], "down": [KEY_K],
		"interact": [KEY_O], "transform": [KEY_U], "breath": [KEY_P],
	},
	4: {
		"left": [KEY_KP_4], "right": [KEY_KP_6], "up": [KEY_KP_8], "down": [KEY_KP_5],
		"interact": [KEY_KP_1], "transform": [KEY_KP_7], "breath": [KEY_KP_3],
	},
}

const STICK := {
	"left": [JOY_AXIS_LEFT_X, -1.0],
	"right": [JOY_AXIS_LEFT_X, 1.0],
	"up": [JOY_AXIS_LEFT_Y, -1.0],
	"down": [JOY_AXIS_LEFT_Y, 1.0],
}

const DPAD := {
	"left": JOY_BUTTON_DPAD_LEFT,
	"right": JOY_BUTTON_DPAD_RIGHT,
	"up": JOY_BUTTON_DPAD_UP,
	"down": JOY_BUTTON_DPAD_DOWN,
}

const PLAYER_COUNT := 4

var _devices: Array[int] = [-1, -1, -1, -1]
var _keyboard_slots: Array[int] = []


func _enter_tree() -> void:
	for index in range(1, PLAYER_COUNT + 1):
		_register_player(index)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	reset_devices()


static func action(index: int, verb: String) -> StringName:
	return StringName("p%d_%s" % [index, verb])


func _register_player(index: int) -> void:
	for verb: String in ACTIONS:
		var action_name := action(index, verb)
		if InputMap.has_action(action_name):
			continue
		InputMap.add_action(action_name, 0.25)
		for keycode: int in KEYS[index][verb]:
			var key := InputEventKey.new()
			key.device = -1
			key.keycode = keycode as Key
			key.physical_keycode = keycode as Key
			if keycode == KEY_SHIFT:
				key.location = KEY_LOCATION_RIGHT   # 只有右 Shift，左 Shift 留給 P1 那一側
			InputMap.action_add_event(action_name, key)


## 清空分配，再按連線順序分配實際裝置。鍵盤保留槽不會被自動搶走。
func reset_devices(keyboard_slots: Array[int] = []) -> void:
	_keyboard_slots.clear()
	for slot in keyboard_slots:
		if slot >= 1 and slot <= PLAYER_COUNT and slot not in _keyboard_slots:
			_keyboard_slots.append(slot)
	for slot in range(1, PLAYER_COUNT + 1):
		_devices[slot - 1] = -1
		_rebind_pad(slot)
	for device in Input.get_connected_joypads():
		claim_device(device)
	device_slots_changed.emit()


func assigned_device(slot: int) -> int:
	return _devices[slot - 1] if slot >= 1 and slot <= PLAYER_COUNT else -1


func slot_for_device(device: int) -> int:
	if device < 0:
		return 0
	var index := _devices.find(device)
	return index + 1 if index >= 0 else 0


## 明確換槽時解除舊所有者；同一手把永遠只控制一人。-1 表示只留鍵盤。
func assign_device(slot: int, device: int) -> bool:
	if slot < 1 or slot > PLAYER_COUNT or device < -1:
		return false
	var previous_slot := slot_for_device(device)
	if previous_slot > 0 and previous_slot != slot:
		_devices[previous_slot - 1] = -1
		_rebind_pad(previous_slot)
	_devices[slot - 1] = device
	if device >= 0:
		_keyboard_slots.erase(slot)
	_rebind_pad(slot)
	device_slots_changed.emit()
	return true


## 大廳 A 鍵加入：已綁定的手把保留原槽，否則找第一個未保留的空槽。
func claim_device(device: int, preferred_slot: int = 0) -> int:
	if device < 0:
		return 0
	if preferred_slot >= 1 and preferred_slot <= PLAYER_COUNT:
		assign_device(preferred_slot, device)
		return preferred_slot
	var current := slot_for_device(device)
	if current > 0:
		return current
	for slot in range(1, PLAYER_COUNT + 1):
		if assigned_device(slot) < 0 and slot not in _keyboard_slots:
			assign_device(slot, device)
			return slot
	return 0


func reserve_keyboard_slot(slot: int, reserve: bool = true) -> void:
	if slot < 1 or slot > PLAYER_COUNT:
		return
	if reserve:
		assign_device(slot, -1)
		if slot not in _keyboard_slots:
			_keyboard_slots.append(slot)
	else:
		_keyboard_slots.erase(slot)
	device_slots_changed.emit()


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		claim_device(device)
		return
	var slot := slot_for_device(device)
	if slot > 0:
		assign_device(slot, -1)
		slot_disconnected.emit(slot, device)


func _rebind_pad(index: int) -> void:
	var pad_device := assigned_device(index)
	for verb: String in ACTIONS:
		var action_name := action(index, verb)
		# 先放開舊裝置的 held 狀態，避免拔線後角色繼續走／攻擊。
		Input.action_release(action_name)
		for event in InputMap.action_get_events(action_name):
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				InputMap.action_erase_event(action_name, event)
		if pad_device < 0:
			continue
		if verb in ["interact", "transform", "breath"]:
			var button := InputEventJoypadButton.new()
			button.device = pad_device
			button.button_index = {"interact": JOY_BUTTON_A, "transform": JOY_BUTTON_Y, "breath": JOY_BUTTON_B}[verb]
			InputMap.action_add_event(action_name, button)
		else:
			var motion := InputEventJoypadMotion.new()
			motion.device = pad_device
			motion.axis = STICK[verb][0] as JoyAxis
			motion.axis_value = STICK[verb][1]
			InputMap.action_add_event(action_name, motion)
			var dpad := InputEventJoypadButton.new()
			dpad.device = pad_device
			dpad.button_index = DPAD[verb] as JoyButton
			InputMap.action_add_event(action_name, dpad)


const MENU_SCENE := "res://src/ui/ModeMenu.tscn"


## Esc：回到模式選單（在選單裡按 Esc 不做事）。
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_ESCAPE:
		return
	var current := get_tree().current_scene
	if current != null and current.scene_file_path != MENU_SCENE:
		get_tree().change_scene_to_file(MENU_SCENE)
