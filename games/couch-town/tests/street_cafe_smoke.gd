extends Node

## 切片 1 冒煙測試：用真實輸入動作（Input.action_press）驅動兩位玩家，
## 一起從街上走進咖啡廳、坐同一桌、再各自離開；再測變身鍵（人類 → 殭屍 → 狼人 → 人類）。
## 每個物理幀檢查鏡頭同時框住兩人。
##
## 執行（無頭）：
##   Godot --headless --path games/couch-town --fixed-fps 60 res://tests/StreetCafeSmoke.tscn
## 附截圖（需要真實視窗）：在最後加 `-- --capture=<資料夾>`

@onready var level: StreetCafe = $StreetCafe

var _failures: Array[String] = []
var _frame_failures := 0
var _monitor := false
var _capture_dir := ""
var _together_events: Array[String] = []
var p1: Player
var p2: Player
var camera: SharedCamera


func _ready() -> void:
	process_physics_priority = 100
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_capture_dir = arg.trim_prefix("--capture=")
	call_deferred("_run")


func _run() -> void:
	# 裝置 ID 並非玩家編號；測試明確分配兩支合成手把，不依賴機器上插了幾支。
	PlayerControls.assign_device(1, 3)
	PlayerControls.assign_device(2, 7)
	p1 = level.player(1)
	p2 = level.player(2)
	camera = level.camera
	# 這支測試是雙人模式：P2 由測試的輸入動作控制，不是 AI
	level.set_p2_ai(false)
	level.set_townsfolk_enabled(false)   # 鎮民另有測試（TownSmoke）
	level.together_changed.connect(func(id: String, on: bool) -> void: _together_events.append("%s:%s" % [id, on]))
	await _frames(10)

	_check_pixel_settings()
	_check_input_map()
	_check_landmarks()
	_expect(p1 != null and p2 != null, "Both players exist")
	_expect(not p2.ai_controlled and not level.brain.active, "F2 two-player mode: P2 is not AI")
	_expect(level.roof.opacity > 0.99, "Roof covers the café while everyone is outside")
	await _capture("01_street")

	_monitor = true

	# ── 一起走進咖啡廳 ──
	await _walk({
		p1: [_v(316, 156), _v(316, 120), _v(280, 104), _v(280, 98)],
		p2: [_v(324, 156), _v(324, 120), _v(312, 104), _v(312, 98)],
	})
	_expect(_near(p1.global_position, _v(280, 98), 2.0), "P1 reaches the chair at table A")
	_expect(_near(p2.global_position, _v(312, 98), 2.0), "P2 reaches the other chair at table A")
	await _frames(20)
	_expect(level.roof.opacity < 0.01, "Roof fades out when players are inside")
	await _capture("02_inside")

	# ── 一起坐下 ──
	await _tap(p1, "interact")
	await _tap(p2, "interact")
	_expect(p1.is_sitting() and p1.seat != null and p1.seat.table_id == "A", "P1 sits at table A")
	_expect(p2.is_sitting() and p2.seat != null and p2.seat.table_id == "A", "P2 sits at table A")
	_expect(level.shared_table() == "A", "Level sees both at the same table")
	_expect(_table_a().together, "Table A shows the together cue")
	_expect("A:true" in _together_events, "together_changed fired for table A")
	# 坐著時按方向鍵不會移動，按變身鍵也不會變身
	var seated_at := p2.global_position
	await _hold(p2, Vector2.DOWN, 20)
	_expect(_near(p2.global_position, seated_at, 0.01), "Seated player does not move with input")
	await _hold_change(p2)
	await _frames(40)
	_expect(p2.form == Player.Form.HUMAN and p2.is_sitting(), "Change key does nothing while seated")
	await _capture("03_seated_together")

	# ── P1 先站起來離開，P2 還坐著 ──
	await _tap(p1, "interact")
	_expect(not p1.is_sitting(), "P1 stands up")
	_expect(p2.is_sitting(), "P2 is still seated after P1 stands")
	_expect(not _table_a().together, "Together cue clears when one leaves")
	_expect("A:false" in _together_events, "together_changed fired off for table A")
	await _walk({p1: [_v(280, 104), _v(316, 120), _v(316, 156), _v(200, 190)]})
	_expect(_near(p1.global_position, _v(200, 190), 2.0), "P1 walks back out to the street")
	_expect(level.roof.opacity < 0.01, "Roof stays open while P2 is inside")
	await _capture("04_split_inside_outside")

	# ── 鏡頭牽制：P1 往左走，也不能離 P2 超過畫面寬 ──
	await _hold(p1, Vector2.LEFT, 240)
	var span := camera.max_span()
	var limit := OX + 312.0 - span.x
	_expect(p1.global_position.x >= limit - 1.0, "Leash stops P1 before leaving the shared frame (x=%.1f)" % p1.global_position.x)
	_expect(p1.global_position.x <= limit + 2.0, "P1 was stopped by the leash, not something else")
	await _capture("05_leash")

	# ── P2 也站起來，各自離開 ──
	await _tap(p2, "interact")
	_expect(not p2.is_sitting(), "P2 stands up")
	await _walk({
		p2: [_v(312, 104), _v(324, 120), _v(324, 156), _v(300, 196)],
		p1: [_v(150, 196)],
	})
	await _frames(20)
	_expect(level.roof.opacity > 0.99, "Roof closes again when everyone has left")
	_expect(not p1.is_sitting() and not p2.is_sitting(), "Both players are walking again")
	await _capture("06_left_separately")

	# ── 變身：人類 → 殭屍（跳著走）→ 狼人（跑更快）→ 人類；只影響按鍵的那位玩家 ──
	_expect(p1.form == Player.Form.HUMAN, "P1 starts as a human")
	var human_dx := await _measure(p1, Vector2.RIGHT, 60)
	await _tap(p1, "transform")
	await _frames(30)
	_expect(p1.form == Player.Form.HUMAN and not p1.is_transforming(), "A quick tap of the change key does nothing (you have to hold it)")
	await get_tree().physics_frame
	Input.action_press(&"p1_transform")
	await _frames(int(Player.CHANGE_HOLD * 60.0) + 2)
	_expect(p1.is_transforming(), "Holding the change key for %.1f s starts the change" % Player.CHANGE_HOLD)
	var before := p1.global_position
	await _hold(p1, Vector2.RIGHT, 12, false)
	_expect(p1.is_transforming() and p1.global_position.distance_to(before) < 0.5, "Player stands still while the change puff plays")
	await _frames(40)
	Input.action_release(&"p1_transform")
	_expect(p1.form == Player.Form.JIANGSHI and not p1.is_transforming(), "Keeping the key held does not change you a second time")
	await _frames(30)
	_expect(p1.form == Player.Form.JIANGSHI, "First change press turns P1 into a jiangshi")
	_expect(p2.form == Player.Form.HUMAN, "P2 is not affected by P1's change key")
	var hop := await _measure_hops(p1, Vector2.LEFT, 60)
	_expect(hop[0] > 20.0, "Jiangshi travels by hopping (moved %.1f px)" % hop[0])
	_expect(hop[1] > 0 and hop[2] > 0, "Jiangshi moves in the air and pauses on landing (%d air / %d ground frames)" % [hop[1], hop[2]])
	_expect(hop[3] <= -3, "Jiangshi lifts off the ground while hopping")
	await _capture("07_jiangshi")
	await _hold_change(p1)
	await _frames(40)
	_expect(p1.form == Player.Form.WEREWOLF, "Second change press turns P1 into a werewolf")
	var wolf_dx := await _measure(p1, Vector2.RIGHT, 60)
	_expect(wolf_dx > human_dx * 1.3, "Werewolf runs faster than a human (%.1f vs %.1f px)" % [wolf_dx, human_dx])
	await _capture("08_werewolf")
	await _hold_change(p1)
	await _frames(40)
	_expect(p1.form == Player.Form.HUMAN, "Third change press turns P1 back into a human")
	await _hold_change(p2)
	await _frames(40)
	_expect(p2.form == Player.Form.JIANGSHI, "P2's change key works on its own")

	_monitor = false
	_expect(_frame_failures == 0, "Camera framed both players on every frame (%d bad frames)" % _frame_failures)
	_finish()


# ─── 每幀檢查：兩人都在畫面內（含身體、手臂與跳起的高度） ───
func _physics_process(_delta: float) -> void:
	if not _monitor:
		return
	var view := camera.view_rect()
	_expect(camera.zoom == Vector2.ONE, "Camera never zooms (pixel scale stays integer)", false)
	for p in [p1, p2]:
		var body: Rect2 = p.visual_rect()
		if not view.encloses(body):
			_frame_failures += 1
			if _frame_failures <= 3:
				_failures.append("frame %d: P%d body %s outside view %s" % [Engine.get_physics_frames(), p.player_index, body, view])


## 舊座標（街道加長前）換成現在的座標：整條街往右移了 OX。
const OX := 224.0


func _v(x: float, y: float) -> Vector2:
	return Vector2(x + OX, y)


func _check_landmarks() -> void:
	var church := level.get_node_or_null("World/Church") as Landmark
	var temple := level.get_node_or_null("World/Temple") as Landmark
	_expect(church != null and church.kind == Landmark.Kind.CHURCH, "Church stands at the west end")
	_expect(temple != null and temple.kind == Landmark.Kind.TEMPLE, "Temple stands at the east end")
	if church != null and temple != null:
		_expect(church.global_position.x < p1.global_position.x and temple.global_position.x > p2.global_position.x, "Church is west of the players and the temple east")
		_expect(camera.bounds.size.x >= 1000.0, "Street is long enough for both buildings")


## 按住方向 frames 幀，回傳水平位移。
func _measure(p: Player, dir: Vector2, frames: int) -> float:
	var x0 := p.global_position.x
	await _hold(p, dir, frames)
	return absf(p.global_position.x - x0)


## 殭屍跳躍：回傳 [位移, 在空中移動的幀數, 落地停住的幀數, 最低 drop（負 = 離地）]
func _measure_hops(p: Player, dir: Vector2, frames: int) -> Array:
	var x0 := p.global_position.x
	var air := 0
	var ground := 0
	var min_drop := 0
	for _i in range(frames):
		await get_tree().physics_frame
		_press_dir(p, dir)
		if p.velocity.length() > 1.0:
			air += 1
		else:
			ground += 1
		var info := p.current_pose()
		var pose := PlayerPuppet.pose(info[0], "side", info[1])
		min_drop = mini(min_drop, int(pose["drop"]))
	_release_dir(p)
	await _frames(20)
	return [absf(p.global_position.x - x0), air, ground, min_drop]


func _table_a() -> CafeTable:
	return level.get_node("World/Cafe/TableA") as CafeTable


func _check_pixel_settings() -> void:
	_expect(ProjectSettings.get_setting("display/window/size/viewport_width") == 320, "Viewport width 320")
	_expect(ProjectSettings.get_setting("display/window/size/viewport_height") == 180, "Viewport height 180")
	_expect(ProjectSettings.get_setting("display/window/stretch/mode") == "viewport", "Stretch mode viewport")
	_expect(ProjectSettings.get_setting("display/window/stretch/aspect") == "keep", "Stretch aspect keep")
	_expect(ProjectSettings.get_setting("display/window/stretch/scale_mode") == "integer", "Integer scaling")
	_expect(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter") == 0, "Nearest texture filter")
	_expect(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel") == true, "Snap 2D transforms to pixel")
	_expect(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_vertices_to_pixel") == true, "Snap 2D vertices to pixel")
	_expect(get_viewport().get_visible_rect().size == Vector2(320, 180), "Game renders at 320x180 (got %s)" % get_viewport().get_visible_rect().size)


func _check_input_map() -> void:
	for i in [1, 2]:
		for verb in ["left", "right", "up", "down", "interact", "transform"]:
			_expect(InputMap.has_action("p%d_%s" % [i, verb]), "Action p%d_%s exists" % [i, verb])
	var p2_left := InputMap.action_get_events("p2_left")
	var has_arrow := p2_left.any(func(e: InputEvent) -> bool: return e is InputEventKey and (e as InputEventKey).keycode == KEY_LEFT)
	var has_pad := p2_left.any(func(e: InputEvent) -> bool: return e is InputEventJoypadMotion and e.device == 7)
	_expect(has_arrow and has_pad, "P2 uses arrow keys and its assigned gamepad (actual device 7)")
	var p1_left := InputMap.action_get_events("p1_left")
	_expect(not p1_left.any(func(e: InputEvent) -> bool: return e is InputEventKey and (e as InputEventKey).keycode == KEY_LEFT), "P1 does not share P2's keys")


# ─── 輸入輔助 ───
func _action(p: Player, verb: String) -> StringName:
	return StringName("p%d_%s" % [p.player_index, verb])


func _press_dir(p: Player, dir: Vector2) -> void:
	var parts := {"right": maxf(dir.x, 0.0), "left": maxf(-dir.x, 0.0), "down": maxf(dir.y, 0.0), "up": maxf(-dir.y, 0.0)}
	for verb: String in parts:
		var strength: float = parts[verb]
		if strength > 0.01:
			Input.action_press(_action(p, verb), strength)
		else:
			Input.action_release(_action(p, verb))


func _release_dir(p: Player) -> void:
	for verb in ["left", "right", "up", "down"]:
		Input.action_release(_action(p, verb))


func _hold(p: Player, dir: Vector2, frames: int, settle: bool = true) -> void:
	for _i in range(frames):
		await get_tree().physics_frame
		_press_dir(p, dir)
	_release_dir(p)
	if settle:
		await _frames(10)


## 按住變身鍵到會變身為止（自由小鎮要按住 Player.CHANGE_HOLD 秒）。
func _hold_change(p: Player) -> void:
	await get_tree().physics_frame
	Input.action_press(_action(p, "transform"))
	await _frames(int(Player.CHANGE_HOLD * 60.0) + 4)
	Input.action_release(_action(p, "transform"))
	await _frames(3)


func _tap(p: Player, verb: String) -> void:
	await get_tree().physics_frame
	Input.action_press(_action(p, verb))
	await _frames(3)
	Input.action_release(_action(p, verb))
	await _frames(3)


## 讓多位玩家同時沿各自路徑走（每幀真實輸入，非傳送）。
func _walk(paths: Dictionary, max_frames: int = 900) -> void:
	var index := {}
	for p in paths:
		index[p] = 0
	for _i in range(max_frames):
		await get_tree().physics_frame
		var busy := false
		for p: Player in paths:
			var path: Array = paths[p]
			if index[p] >= path.size():
				_release_dir(p)
				continue
			var target: Vector2 = path[index[p]]
			var to := target - p.global_position
			if to.length() < 1.5:
				index[p] += 1
				if index[p] >= path.size():
					_release_dir(p)
					continue
				target = path[index[p]]
				to = target - p.global_position
			busy = true
			_press_dir(p, to.normalized() if to.length() > 6.0 else to.normalized() * 0.6)
		if not busy:
			break
	for p in paths:
		_release_dir(p)
		if index[p] < (paths[p] as Array).size():
			_failures.append("P%d did not finish its path (stuck at %s)" % [p.player_index, p.global_position])
	await _frames(10)


func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame


func _capture(label: String) -> void:
	if _capture_dir == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.resize(image.get_width() * 4, image.get_height() * 4, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	image.save_png(_capture_dir.path_join(label + ".png"))


func _near(a: Vector2, b: Vector2, tolerance: float) -> bool:
	return a.distance_to(b) <= tolerance


func _expect(ok: bool, label: String, log_pass: bool = true) -> void:
	if ok:
		if log_pass:
			print("  ok   ", label)
	else:
		print("  FAIL ", label)
		_failures.append(label)


func _finish() -> void:
	if _failures.is_empty():
		print("PASS couch-town street_cafe_smoke")
		get_tree().quit(0)
	else:
		print("FAILED couch-town street_cafe_smoke:")
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
