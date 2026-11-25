extends Node

## 同屏雙人輸入：啟動時註冊 p1_* / p2_* 動作。
## P1：WASD 移動、E 互動、Q 變身；第 1 支手把（device 0）。
## P2：方向鍵移動、Enter 互動、右 Shift（或 /）變身；第 2 支手把（device 1）。
## 憋氣（按住）：P1 空白鍵、P2 句點或數字鍵 0、手把 B。
## 手把：左搖桿／十字鍵移動、A 互動、Y 變身。
## 鍵盤事件用 device -1（所有裝置），手把事件綁定固定 device，兩人互不干擾。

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

const PLAYER_COUNT := 2


func _enter_tree() -> void:
	for index in range(1, PLAYER_COUNT + 1):
		_register_player(index)


static func action(index: int, verb: String) -> StringName:
	return StringName("p%d_%s" % [index, verb])


func _register_player(index: int) -> void:
	var pad_device := index - 1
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
		Player.infect_players = false
		get_tree().change_scene_to_file(MENU_SCENE)
