extends Node
func _ready() -> void: call_deferred("run")
func frame(n: int) -> void:
	for i in range(n): await get_tree().process_frame
func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
func run() -> void:
	var menu: Node = load("res://src/ui/ModeMenu.tscn").instantiate()
	add_child(menu)
	await frame(4)
	for code in [KEY_S,KEY_DOWN,KEY_W,KEY_UP]:
		menu.selected = 0
		key(code, true)
		await frame(3)
		print("MENU_INPUT key=",OS.get_keycode_string(code)," before=0 after=",menu.selected)
		key(code,false)
		await frame(3)
	print("MENU_INPUT_AUDIT: DONE")
	get_tree().quit()
