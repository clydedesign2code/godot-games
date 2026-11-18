extends Node

@onready var slice: Node2D = $ExplorationSlice

var _failures: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	for _frame in range(45):
		await get_tree().physics_frame

	var player := slice.get_node("Player") as Player
	_expect(player != null, "Player scene instantiates")
	if player == null:
		_finish()
		return

	_expect(player.is_on_floor(), "Player settles on the ground")
	_expect(InputMap.has_action("move_left"), "move_left action exists")
	_expect(InputMap.has_action("move_right"), "move_right action exists")
	_expect(InputMap.has_action("run"), "run action exists")
	_expect(InputMap.has_action("jump"), "jump action exists")
	_expect(_action_has_joypad_event("move_left"), "move_left has a joypad binding")
	_expect(_action_has_joypad_event("move_right"), "move_right has a joypad binding")
	_expect(_action_has_joypad_event("run"), "run has a joypad binding")
	_expect(_action_has_joypad_event("jump"), "jump has a joypad binding")

	var walk_start := player.global_position.x
	Input.action_press("move_right")
	for _frame in range(30):
		await get_tree().physics_frame
	var walk_distance := player.global_position.x - walk_start
	_expect(walk_distance > 35.0, "Walking moves the player to the right")

	var run_start := player.global_position.x
	Input.action_press("run")
	for _frame in range(30):
		await get_tree().physics_frame
	var run_distance := player.global_position.x - run_start
	_expect(run_distance > walk_distance, "Running covers more distance than walking")
	Input.action_release("run")
	Input.action_release("move_right")

	Input.action_press("jump")
	await get_tree().physics_frame
	Input.action_release("jump")
	await get_tree().physics_frame
	_expect(player.velocity.y < 0.0, "Jump produces upward velocity")

	# Coyote time: run off PlatformA, then jump on the first airborne frame.
	player.global_position = Vector2(730.0, 760.0)
	player.velocity = Vector2.ZERO
	for _frame in range(20):
		await get_tree().physics_frame
	_expect(player.is_on_floor(), "Player settles on the coyote-time test platform")
	Input.action_press("move_right")
	Input.action_press("run")
	var edge_frames := 0
	while player.is_on_floor() and edge_frames < 45:
		await get_tree().physics_frame
		edge_frames += 1
	Input.action_release("move_right")
	Input.action_release("run")
	_expect(not player.is_on_floor(), "Player leaves the platform edge")
	Input.action_press("jump")
	await get_tree().physics_frame
	Input.action_release("jump")
	await get_tree().physics_frame
	_expect(player.velocity.y < 0.0, "Coyote time allows a jump just after leaving an edge")

	# Jump buffering: press jump shortly before touching the ground.
	player.global_position = Vector2(300.0, 885.0)
	player.velocity = Vector2(0.0, 600.0)
	player._coyote_time_left = 0.0
	player._jump_buffer_time_left = 0.0
	await get_tree().physics_frame
	Input.action_press("jump")
	await get_tree().physics_frame
	Input.action_release("jump")
	var buffered_jump_triggered := false
	for _frame in range(15):
		await get_tree().physics_frame
		if player.velocity.y < 0.0:
			buffered_jump_triggered = true
			break
	_expect(buffered_jump_triggered, "Jump buffering triggers after landing")

	# Dialogue and cutscenes must not allow horizontal player movement.
	player.global_position = Vector2(300.0, 900.0)
	player.velocity = Vector2.ZERO
	for _frame in range(10):
		await get_tree().physics_frame
	GameManager.current_state = GameManager.GameState.DIALOGUE
	var locked_x := player.global_position.x
	Input.action_press("move_right")
	for _frame in range(10):
		await get_tree().physics_frame
	Input.action_release("move_right")
	_expect(is_equal_approx(player.global_position.x, locked_x), "Dialogue state locks horizontal movement")
	GameManager.current_state = GameManager.GameState.PLAYING

	_finish()

func _action_has_joypad_event(action: StringName) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion or event is InputEventJoypadButton:
			return true
	return false

func _expect(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures.append(message)
		push_error("FAIL: " + message)

func _finish() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("run")
	Input.action_release("jump")

	if _failures.is_empty():
		print("EXPLORATION_MOVEMENT_SMOKE: PASS")
		get_tree().quit(0)
	else:
		print("EXPLORATION_MOVEMENT_SMOKE: FAIL (", _failures.size(), ")")
		get_tree().quit(1)
