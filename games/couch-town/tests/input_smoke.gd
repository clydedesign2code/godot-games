extends Node

## 真實鍵盤與手把事件回歸：四槽隔離、非連續裝置 ID、拔線釋放及選單導航。
var failures: Array[String] = []
var checks := 0


func _ready() -> void:
	call_deferred("run")


func frames(n: int = 3) -> void:
	for i in range(n):
		await get_tree().process_frame


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("INPUT FAIL: " + message)
	else:
		print("  ok ", message)


func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	if code == KEY_SHIFT:
		event.location = KEY_LOCATION_RIGHT
	Input.parse_input_event(event)


func button(device: int, code: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = code
	event.pressed = pressed
	Input.parse_input_event(event)


func stick(device: int, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	Input.parse_input_event(event)


func movement(slot: int) -> Vector2:
	return Input.get_vector(PlayerControls.action(slot, "left"), PlayerControls.action(slot, "right"),
		PlayerControls.action(slot, "up"), PlayerControls.action(slot, "down"))


func run() -> void:
	PlayerControls.reset_devices([1, 2, 3, 4])
	await frames()
	var move_keys: Array[Key] = [KEY_D, KEY_RIGHT, KEY_L, KEY_KP_6]
	var action_keys: Array[Key] = [KEY_E, KEY_ENTER, KEY_O, KEY_KP_1]
	for index in range(4):
		key(move_keys[index], true)
		await frames()
		for other in range(4):
			expect((movement(other + 1).x > 0.9) == (other == index),
				"P%d right key only moves P%d (observed P%d)" % [index + 1, index + 1, other + 1])
		key(move_keys[index], false)
		key(action_keys[index], true)
		await frames()
		for other in range(4):
			expect(Input.is_action_pressed(PlayerControls.action(other + 1, "interact")) == (other == index),
				"P%d interact key is isolated from P%d" % [index + 1, other + 1])
		key(action_keys[index], false)
		await frames()

	var devices: Array[int] = [3, 7, 11, 15]
	for i in range(4):
		expect(PlayerControls.assign_device(i + 1, devices[i]), "Assign actual device %d to P%d" % [devices[i], i + 1])
	for index in range(4):
		stick(devices[index], 1.0)
		button(devices[index], JOY_BUTTON_Y, true)
		await frames()
		for other in range(4):
			expect((movement(other + 1).x > 0.9) == (index == other),
				"Device %d stick is isolated from P%d" % [devices[index], other + 1])
			expect(Input.is_action_pressed(PlayerControls.action(other + 1, "transform")) == (index == other),
				"Device %d attack is isolated from P%d" % [devices[index], other + 1])
		stick(devices[index], 0.0)
		button(devices[index], JOY_BUTTON_Y, false)
		await frames()
	stick(11, 0.1)
	await frames()
	expect(movement(3).is_zero_approx(), "Stick drift inside deadzone does not move P3")
	stick(11, 0.0)
	await frames()

	# 拔線時 held action 必須清掉，其他手把不能被重新編號。
	stick(7, 1.0)
	button(7, JOY_BUTTON_Y, true)
	await frames()
	Input.joy_connection_changed.emit(7, false)
	expect(PlayerControls.assigned_device(2) == -1 and movement(2).is_zero_approx(),
		"Disconnect releases P2 movement immediately")
	expect(not Input.is_action_pressed(&"p2_transform"), "Disconnect releases P2 held attack")
	expect(PlayerControls.assigned_device(3) == 11 and PlayerControls.assigned_device(4) == 15,
		"Disconnect does not shift other player slots")
	stick(7, 0.0)
	button(7, JOY_BUTTON_Y, false)
	Input.joy_connection_changed.emit(5, true)
	expect(PlayerControls.assigned_device(2) == 5, "New actual ID fills the free slot")
	PlayerControls.assign_device(4, 3)
	expect(PlayerControls.assigned_device(1) == -1 and PlayerControls.assigned_device(4) == 3,
		"Reassignment moves ownership rather than duplicating it")

	# 兩人鍵盤＋兩支手把，不讓新接上的手把搶走鍵盤席。
	PlayerControls.reset_devices([1, 2])
	for slot in range(1, 5):
		PlayerControls.assign_device(slot, -1)
	PlayerControls.reserve_keyboard_slot(1)
	PlayerControls.reserve_keyboard_slot(2)
	expect(PlayerControls.claim_device(7) == 3 and PlayerControls.claim_device(11) == 4,
		"Two reserved keyboards plus two pads occupy four independent slots")
	expect(PlayerControls.claim_device(7) == 3, "Pressing join again retains the same pad slot")
	expect(PlayerControls.claim_device(15) == 0, "A fifth controller cannot steal an occupied or reserved slot")

	var menu: Node = load("res://src/ui/ModeMenu.tscn").instantiate()
	add_child(menu)
	await frames()
	for slot in range(1, 5):
		PlayerControls.assign_device(slot, -1)
	expect(PlayerControls.claim_device(7) == 1, "Returning to menu releases party keyboard reservations for legacy modes")
	PlayerControls.assign_device(4, 11)
	for code: Key in [KEY_S, KEY_DOWN, KEY_K, KEY_KP_5]:
		menu.selected = 0
		key(code, true)
		await frames()
		key(code, false)
		await frames()
		expect(menu.selected == 1, "One physical down key advances one menu item: %s" % OS.get_keycode_string(code))
	for code: Key in [KEY_W, KEY_UP, KEY_I, KEY_KP_8]:
		menu.selected = 0
		key(code, true)
		await frames()
		key(code, false)
		await frames()
		expect(menu.selected == 3, "One physical up key wraps one menu item: %s" % OS.get_keycode_string(code))
	menu.selected = 0
	button(11, JOY_BUTTON_DPAD_DOWN, true)
	await frames()
	button(11, JOY_BUTTON_DPAD_DOWN, false)
	await frames()
	expect(menu.selected == 1, "P4 controller navigates menu exactly once")
	for mode: Dictionary in menu.MODES:
		expect(PixelFont.text_width(mode.line) <= 180, "Menu subtitle fits its panel: " + mode.title)
	expect(menu.MODES[3].scene == "res://src/modes/GhostParty.tscn", "Fourth menu entry points to Ghost Party")
	menu.queue_free()
	await frames()
	PlayerControls.reset_devices()
	print("%s couch-town input_smoke (%d checks)" % ["PASS" if failures.is_empty() else "FAILED", checks])
	get_tree().quit(0 if failures.is_empty() else 1)
