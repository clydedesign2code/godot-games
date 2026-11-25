extends Node

## AI 朋友（NpcBrain 控制的 P2）冒煙測試：依序指定活動，確認它真的會做到。
##   喝咖啡（坐下再離開）→ 回家睡覺（消失再出來）→ 來找你打招呼 →
##   在你看得到時不變身、走出畫面才變 → 香爐提示 → 追你、抓到你（彈開＋嚇住）→
##   教堂鐘聲提示 → 回家變回人類 → F2 切回雙人。
## 也檢查：單人模式鏡頭只跟真人；整段期間 NPC 沒有在畫面裡變身。
##
## 執行（無頭）：
##   Godot --headless --path games/couch-town --fixed-fps 60 res://tests/NpcSmoke.tscn

@onready var level: StreetCafe = $StreetCafe

var _failures: Array[String] = []
var _changes: Array[String] = []
var _ignore_changes := false
var p1: Player
var npc: Player
var brain: NpcBrain
var camera: SharedCamera


func _ready() -> void:
	process_physics_priority = 100
	call_deferred("_run")


func _run() -> void:
	p1 = level.player(1)
	npc = level.player(2)
	brain = level.brain
	camera = level.camera
	# 縮短時間、關掉隨機變身，讓測試可預測
	brain.sit_time = Vector2(1, 1)
	brain.sleep_time = Vector2(1, 1)
	brain.hang_time = Vector2(1, 1)
	brain.monster_after_sleep = 0.0
	brain.offscreen_change_chance = 0.0
	brain.monster_time = Vector2(60, 60)
	npc.form_changed.connect(_on_form_changed)
	level.set_townsfolk_enabled(false)   # 鎮民另有測試（TownSmoke）
	await _frames(10)

	_expect(level.is_p2_ai() and npc.ai_controlled and brain.active, "Solo mode by default: P2 is the AI friend")
	_expect(camera.framed_players() == [p1], "Camera frames only the human player in solo mode")

	# ── 喝咖啡 ──
	brain.force("cafe")
	_expect(await _until(func() -> bool: return npc.is_sitting(), 1800), "AI walks into the café and sits down")
	_expect(npc.seat != null and npc.seat.table_id != "", "AI sits at a café table")
	_expect(await _until(func() -> bool: return not npc.is_sitting(), 300), "AI gets up again after its coffee")

	# ── 回家睡覺 ──
	brain.force("home")
	_expect(await _until(func() -> bool: return npc.away, 2400), "AI walks home and goes inside")
	_expect(not npc.visible, "AI is hidden while sleeping at home")
	_expect(await _until(func() -> bool: return not npc.away, 300), "AI comes back out after sleeping")
	_expect(npc.global_position.distance_to(NpcBrain.HOME_DOOR) < 2.0, "AI comes out at its own front door")

	# ── 來找你打招呼 ──
	brain.force("visit")
	_expect(await _until(func() -> bool: return npc.pose_override == "wave", 2400), "AI comes over and waves at you")
	_expect(npc.global_position.distance_to(p1.global_position) < 24.0, "AI waves from right next to you")

	# ── 看得到時不變身，走出畫面才變 ──
	brain.request_monster(Player.Form.JIANGSHI)
	await _frames(90)
	_expect(brain.is_on_screen() and npc.form == Player.Form.HUMAN, "AI does not change while you can see it")
	_teleport(p1, Vector2(100, 190))
	_expect(await _until(func() -> bool: return npc.form == Player.Form.JIANGSHI, 120), "AI changes into a jiangshi once it is off-screen")
	await _frames(10)
	var censer := level.get_node("World/Censer") as Landmark
	var church := level.get_node("World/Church") as Landmark
	_expect(censer.hint_active() and not church.hint_active(), "Temple incense hints that a jiangshi is out")

	# ── 追你、抓到你 ──
	_teleport(npc, Vector2(600, 190))
	_teleport(p1, Vector2(650, 190))
	var start := p1.global_position
	_expect(await _until(func() -> bool: return brain.activity == "chase", 120), "Monster starts chasing when it sees you")
	_expect(await _until(func() -> bool: return p1.is_stunned(), 600), "Monster catches you")
	_expect(p1.current_pose()[0] == "scared", "You freeze in a scared pose")
	await _frames(20)
	_expect(p1.global_position.distance_to(start) > 6.0, "You get knocked back")
	_expect(brain.activity == "retreat", "Monster backs off after catching you")
	_expect(await _until(func() -> bool: return not p1.is_stunned(), 120), "You can move again after a moment")

	# ── 狼人：教堂鐘聲 ──
	_ignore_changes = true
	npc.set_form(Player.Form.WEREWOLF)
	_ignore_changes = false
	await _frames(5)
	_expect(church.hint_active() and not censer.hint_active(), "Church bell hints that a werewolf is out")

	# ── 回家變回人類 ──
	brain.force("revert")
	_expect(await _until(func() -> bool: return npc.away, 2400), "Monster goes home")
	_expect(npc.form == Player.Form.HUMAN, "It changes back inside, out of sight")
	_expect(await _until(func() -> bool: return not npc.away, 600), "It comes back out as a human")
	_expect(not church.hint_active() and not censer.hint_active(), "Town hints stop once nobody is a monster")

	# ── F2：切回雙人 ──
	level.set_p2_ai(false)
	await _frames(5)
	_expect(not npc.ai_controlled and not brain.active, "F2 hands P2 back to a second player")
	_expect(npc.global_position.distance_to(p1.global_position) < 24.0, "P2 is brought next to P1 for two-player mode")
	_expect(camera.framed_players().size() == 2, "Camera frames both players again")
	level.set_p2_ai(true)
	await _frames(5)
	_expect(npc.ai_controlled and brain.active, "F2 again gives P2 back to the AI")

	var onscreen := _changes.filter(func(c: String) -> bool: return c.ends_with(":onscreen"))
	_expect(onscreen.is_empty(), "AI never changed form on screen (%s)" % ", ".join(_changes))
	_finish()


func _on_form_changed(_p: Player, f: Player.Form) -> void:
	if _ignore_changes:
		return
	_changes.append("%s:%s" % [npc.form_name(), "onscreen" if brain.is_on_screen() else "hidden"])


func _teleport(p: Player, pos: Vector2) -> void:
	p.global_position = pos
	p.velocity = Vector2.ZERO
	if not p.ai_controlled:
		camera.snap_now()


func _until(cond: Callable, max_frames: int) -> bool:
	for _i in range(max_frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()


func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame


func _expect(ok: bool, label: String) -> void:
	if ok:
		print("  ok   ", label)
	else:
		print("  FAIL ", label, "  [npc %s %s/%s at %s]" % [npc.form_name(), brain.activity, brain.step, npc.global_position])
		_failures.append(label)


func _finish() -> void:
	if _failures.is_empty():
		print("PASS couch-town npc_smoke")
		get_tree().quit(0)
	else:
		print("FAILED couch-town npc_smoke:")
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
