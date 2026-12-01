extends Node

## P2 空間環路煙霧測試：以真實輸入（Input.action_press）走完無木板環路，
## 並驗證捷徑門只能從內側開、排水溝跳不過且可爬回、木板替身就位後可抵達林緣高處。

@onready var slice: Node2D = $ExplorationSliceP2

const FLOOR_Y := 1500.0
const ROOF_Y := 1025.0
const CLIFF_Y := 1260.0
const DOOR_X := 1060.0
const DRAIN_LEFT := 2600.0
const DRAIN_RIGHT := 2960.0
const CLIFF_X := 3250.0

var _failures: Array[String] = []
var player: Player
var door: ShortcutDoor


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	player = slice.get_node("Player") as Player
	door = slice.get_node("ShortcutDoor") as ShortcutDoor
	await _frames(30)
	_expect(player.is_on_floor(), "Player settles in the back alley")
	_expect(_near(player.global_position.y, FLOOR_Y), "Spawn is on alley ground")

	# ── 起點可見目標：鏡頭畫面內應同時看得見鷹架、排水溝與遠方懸掛物 ──
	await _frames(60)
	var view := _camera_view_rect(player.get_node("Camera2D"))
	_expect(view.has_point(Vector2(2060, 1120)), "Crate stairs visible from spawn")
	_expect(view.has_point(Vector2(2780, 1500)), "Drain visible from spawn")
	var bundle := slice.get_node("HangingThing/Bundle") as Node2D
	_expect(view.has_point(bundle.global_position + Vector2(-80, -270)), "Distant hanging object visible from spawn")

	# ── 捷徑門從外側打不開 ──
	await _walk_to(DOOR_X + 80.0 + 30.0, false, 400)
	_expect(player.global_position.x > DOOR_X + 80.0, "Door blocks the alley side")
	await _tap("interact")
	await _frames(10)
	_expect(not door.is_open, "Door cannot be opened from the alley side")
	await _hold_dir(-1, 20)
	_expect(player.global_position.x > DOOR_X + 80.0, "Closed door still blocks after interacting from outside")

	# ── 排水溝：跑跳也過不去，掉下去可爬回後巷 ──
	await _walk_to(2300.0, false, 400)
	await _run_jump_off_edge(1, DRAIN_LEFT)
	await _until_floor(240)
	_expect(player.global_position.y > 1600.0, "Running jump cannot clear the drain")
	_expect(player.global_position.x < DRAIN_RIGHT, "Player lands inside the drain, not on the far bank")
	await _climb_left_out_of_drain()
	_expect(_near(player.global_position.y, FLOOR_Y) and player.global_position.x < DRAIN_LEFT, "Player climbs out of the drain back to the alley")

	# ── 無木板環路：鷹架 → 屋頂小徑 → 院子 → 下跳鐵皮屋後側 → 內側開門 → 後巷 ──
	await _walk_to(2230.0, false, 400)
	await _jump_to(2210.0) # Crate1
	_expect(_near(player.global_position.y, 1405.0), "First crate is reachable from the alley")
	await _jump_to(2090.0) # Crate2
	await _jump_to(2210.0) # Crate3
	await _jump_to(2060.0) # Crate4
	_expect(_near(player.global_position.y, 1120.0), "Crate stairs reach the top crate")
	await _jump_to(2060.0) # 穿過可下跳穿的屋頂木板
	_expect(_near(player.global_position.y, ROOF_Y), "Player reaches the roof path through the one-way planks")

	await _walk_to(120.0, false, 900, true)
	await _until_floor(240)
	_expect(_near(player.global_position.y, FLOOR_Y) and player.global_position.x < DOOR_X, "Yard drop lands behind the tin shed")

	await _walk_to(DOOR_X - 30.0, false, 600)
	_expect(door.can_open_from_player(), "Door offers interaction from the inside")
	await _tap("interact")
	await _frames(5)
	_expect(door.is_open, "Door opens from the inside")
	await _walk_to(1500.0, false, 400)
	_expect(player.global_position.x > DOOR_X + 80.0 and _near(player.global_position.y, FLOOR_Y), "Shortcut returns the player to the back alley")

	# ── 開門後從外側也能自由往返 ──
	await _walk_to(600.0, false, 400)
	_expect(player.global_position.x < DOOR_X, "Opened shortcut works from the alley side")

	# ── 木板預留位（P3 前的開發替身） ──
	var bridge := slice.get_node("PlankBridge") as PlankSlot
	var ramp := slice.get_node("PlankRamp") as PlankSlot
	await _walk_to(2450.0, true, 600)
	bridge.set_deployed(true)
	await _frames(2)
	await _walk_to(3100.0, false, 600)
	_expect(_near(player.global_position.y, FLOOR_Y) and player.global_position.x > DRAIN_RIGHT, "Bridge stand-in crosses the drain")

	await _walk_to(3200.0, false, 300)
	await _jump_to(3300.0)
	await _until_floor(120)
	_expect(_near(player.global_position.y, FLOOR_Y), "Cliff is too high to jump onto without the ramp")

	await _walk_to(2900.0, false, 300)
	ramp.set_deployed(true)
	await _frames(2)
	await _walk_to(3500.0, false, 600)
	_expect(_near(player.global_position.y, CLIFF_Y), "Ramp stand-in leads up to the forest edge")

	# ── 林緣高處觀察點：切換俯瞰鏡頭，回望地標整個入鏡 ──
	var overview := slice.get_node("OverviewPoint") as OverviewPoint
	var overview_cam := slice.get_node("OverviewCamera") as Camera2D
	await _walk_to(4700.0, true, 600)
	await _frames(5)
	_expect(overview.is_active and overview_cam.is_current(), "Observation point switches to the overview camera")
	var glyph := slice.get_node("RoofMarks") as LandmarkGlyph
	var overview_view := _camera_view_rect(overview_cam)
	var glyph_all_visible := true
	for stroke in glyph.strokes:
		for p in stroke:
			if not overview_view.has_point(glyph.to_global(p)):
				glyph_all_visible = false
	_expect(glyph_all_visible, "Landmark is fully readable from the observation point")
	var player_view := _camera_view_rect(player.get_node("Camera2D"))
	var glyph_bounds := Rect2(glyph.strokes[0][0], Vector2.ZERO)
	for stroke in glyph.strokes:
		for p in stroke:
			glyph_bounds = glyph_bounds.expand(p)
	_expect(glyph_bounds.size.x > player_view.size.x, "Landmark is wider than one close-up view")
	await _walk_to(4300.0, false, 300)
	await _frames(3)
	_expect((player.get_node("Camera2D") as Camera2D).is_current(), "Leaving the observation point restores the player camera")

	_finish()


# ─── 輸入輔助 ───────────────────────────────────────────

func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame


func _tap(action: StringName, hold: int = 1) -> void:
	Input.action_press(action)
	await _frames(hold)
	Input.action_release(action)
	await _frames(1)


func _hold_dir(dir: int, frames: int) -> void:
	var action := "move_right" if dir > 0 else "move_left"
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)
	await _frames(20)


## 走到目標 x（± 6px）。allow_fall = true 時允許途中掉落。
func _walk_to(target_x: float, run: bool, max_frames: int, allow_fall: bool = false) -> void:
	if run:
		Input.action_press("run")
	for _i in range(max_frames):
		var dx := target_x - player.global_position.x
		Input.action_release("move_left")
		Input.action_release("move_right")
		if absf(dx) <= 6.0:
			break
		Input.action_press("move_right" if dx > 0.0 else "move_left")
		await get_tree().physics_frame
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("run")
	await _until_floor(60 if not allow_fall else 240)
	await _frames(15)


## 原地起跳，空中朝 target_x 修正，直到落地。
func _jump_to(target_x: float) -> void:
	Input.action_press("jump")
	await get_tree().physics_frame
	var airborne := false
	for _i in range(120):
		var dx := target_x - player.global_position.x
		Input.action_release("move_left")
		Input.action_release("move_right")
		if absf(dx) > 8.0:
			Input.action_press("move_right" if dx > 0.0 else "move_left")
		await get_tree().physics_frame
		if not player.is_on_floor():
			airborne = true
		elif airborne:
			break
	Input.action_release("jump")
	Input.action_release("move_left")
	Input.action_release("move_right")
	await _frames(15)


func _run_jump_off_edge(dir: int, edge_x: float) -> void:
	var action := "move_right" if dir > 0 else "move_left"
	Input.action_press("run")
	Input.action_press(action)
	for _i in range(300):
		await get_tree().physics_frame
		if (dir > 0 and player.global_position.x >= edge_x - 4.0) or (dir < 0 and player.global_position.x <= edge_x + 4.0):
			break
	Input.action_press("jump")
	var airborne := false
	for _i in range(120):
		await get_tree().physics_frame
		if not player.is_on_floor():
			airborne = true
		elif airborne:
			break
	Input.action_release("jump")
	Input.action_release(action)
	Input.action_release("run")
	await _frames(15)


func _climb_left_out_of_drain() -> void:
	await _walk_to(2740.0, false, 200)
	await _jump_to(2650.0) # 台階
	await _jump_to(2540.0) # 後巷


func _until_floor(max_frames: int) -> void:
	for _i in range(max_frames):
		if player.is_on_floor():
			return
		await get_tree().physics_frame


func _camera_view_rect(cam: Camera2D) -> Rect2:
	var size := cam.get_viewport_rect().size / cam.zoom
	var center := cam.get_screen_center_position()
	return Rect2(center - size * 0.5, size)


func _near(a: float, b: float, tolerance: float = 4.0) -> bool:
	return absf(a - b) <= tolerance


func _expect(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures.append(message)
		push_error("FAIL: %s  (player=%s)" % [message, player.global_position if player else "?"])


func _finish() -> void:
	for a in ["move_left", "move_right", "run", "jump", "interact"]:
		Input.action_release(a)
	if _failures.is_empty():
		print("P2_LOOP_SMOKE: PASS")
		get_tree().quit(0)
	else:
		print("P2_LOOP_SMOKE: FAIL (", _failures.size(), ")")
		get_tree().quit(1)
