extends Node

## 醉拳師傅冒煙測試：
##   咖啡廳櫃台旁有酒甕，普通人站旁邊會看到「DRINK」提示，按互動喝一口 → 變成醉拳師傅（醉 45 秒）；
##   醉拳把殭屍打退、不扣血；連中三拳把殭屍打倒在地幾秒，之後爬起來；打再多拳都打不死；
##   醉拳師傅也能憋氣；被殭屍咬一、兩下沒事，第三下才開始感染；酒退了變回普通人；
##   酒甕最多三碗、大家共用，喝光了提示要等幾秒，冷卻後再倒滿一碗。
## 執行：Godot --headless --path games/couch-town --fixed-fps 60 res://tests/FighterSmoke.tscn

@onready var level: StreetCafe = $StreetCafe

var _failures: Array[String] = []
var p1: Player


func _ready() -> void:
	process_physics_priority = 100
	call_deferred("_run")


func _brain(p: Player) -> NpcBrain:
	for node in get_tree().get_nodes_in_group("npc_brains"):
		if (node as NpcBrain).npc == p:
			return node
	return null


func _run() -> void:
	p1 = level.player(1)
	level.brain.active = false
	level.brain.release()
	level.player(2).set_away(true)
	for t in level.townsfolk():
		var b := _brain(t)
		b.active = false
		b.release()
		t.set_away(true)
	await _frames(5)

	# ── 酒甕 ──
	var jar: WineJar = null
	for node in get_tree().get_nodes_in_group("interactables"):
		if node is WineJar:
			jar = node
	_expect(jar != null, "There is a wine jar in the café")
	_expect(jar.global_position.x > 470.0 and jar.global_position.x < 620.0 and jar.global_position.y < 80.0,
		"...by the counter at the back of the café")
	_teleport(p1, jar.interact_point() + Vector2(0, 4))
	p1.facing = Vector2.UP
	await _frames(3)
	_expect(_has_prompt(p1, "DRINK"), "Standing by the jar shows a DRINK prompt")
	await _tap("p1_interact")
	_expect(await _until(func() -> bool: return p1.form == Player.Form.FIGHTER and not p1.is_transforming(), 120), "Drinking turns you into the drunken-fist fighter")
	_expect(jar.stock == WineJar.MAX_STOCK - 1, "Drinking takes one bowl (%d of %d left)" % [jar.stock, WineJar.MAX_STOCK])
	_expect(p1.drunk_left() > Player.DRUNK_TIME - 3.0, "You stay drunk for about %d s" % int(Player.DRUNK_TIME))
	_expect(p1.is_person(), "The fighter still counts as a person")
	await _frames(5)
	_expect(not _has_prompt(p1, "DRINK"), "No DRINK prompt once you are drunk")

	# ── 醉拳：打退、不扣血 ──
	var js := level.player(3)
	js.set_away(false)
	js.set_form(Player.Form.JIANGSHI)
	_teleport(p1, Vector2(400, 190))
	p1.facing = Vector2.RIGHT
	js.global_position = Vector2(409, 190)
	await _frames(5)
	_expect(_has_prompt(p1, "DRUNKEN FIST"), "Near a jiangshi the fighter sees a DRUNKEN FIST prompt")
	var x0 := js.global_position.x
	await _tap("p1_transform")
	_expect(p1.is_punching() or p1.current_pose()[0] == "drunk_punch", "Q throws a drunken punch")
	await _frames(25)
	_expect(js.global_position.x - x0 > 6.0, "A punch knocks the jiangshi back (%.0f px)" % (js.global_position.x - x0))
	_expect(js.hp == Player.JIANGSHI_HP and not js.dead, "...but does no damage")
	_expect(p1.form == Player.Form.FIGHTER, "Q does not change your form while you are the fighter")

	# ── 第三拳打倒 ──
	for _i in range(2):
		await _punch_at(js)
	_expect(js.is_knocked(), "The third punch knocks the jiangshi down")
	_expect(js.current_pose()[0] == "knocked", "...it lies flat on the ground")
	var kx := js.global_position
	await _frames(60)
	_expect(js.global_position.distance_to(kx) < 0.5 and js.is_knocked(), "A knocked-down jiangshi stays down for a moment")
	_expect(await _until(func() -> bool: return not js.is_knocked(), int(Player.KNOCKDOWN_TIME * 60.0) + 30), "...then it gets back up")

	# ── 打不死 ──
	for _i in range(18):
		await _punch_at(js)
	_expect(not js.dead and js.form == Player.Form.JIANGSHI and js.hp == Player.JIANGSHI_HP,
		"Twenty punches still can't kill a jiangshi (only the sword can)")
	await _until(func() -> bool: return not js.is_knocked(), 300)

	# ── 憋氣 ──
	js.global_position = Vector2(300, 190)
	await _frames(3)
	Input.action_press("p1_breath")
	await _frames(10)
	_expect(p1.holding_breath, "The fighter can hold their breath too")
	Input.action_release("p1_breath")
	await _frames(5)

	# ── 酒退了 ──
	p1._drunk_left = 0.05
	_expect(await _until(func() -> bool: return p1.form == Player.Form.HUMAN and not p1.is_transforming(), 90), "When the drink wears off you are a person again")

	# ── 酒有限：喝光了要等 ──
	_teleport(p1, jar.interact_point() + Vector2(0, 4))
	jar.stock = 0
	jar._regen_left = 30.0
	await _frames(3)
	_expect(_has_prompt(p1, "WINE ALL GONE"), "An empty jar tells you how long until the next bowl")
	_expect(not _has_prompt(p1, "DRINK:"), "...and offers no DRINK")
	await _tap("p1_interact")
	await _frames(60)
	_expect(p1.form == Player.Form.HUMAN, "You can't drink from an empty jar")
	jar._regen_left = 0.05
	await _frames(5)
	_expect(jar.stock == 1 and _has_prompt(p1, "DRINK:"), "After the cooldown one new bowl is poured")

	# ── 被咬三下才感染 ──
	await _frames(3)
	await _tap("p1_interact")
	await _until(func() -> bool: return p1.form == Player.Form.FIGHTER and not p1.is_transforming(), 120)
	Rules.players_get_infected = true
	var jb := _brain(js)
	for bite in range(1, Player.FIGHTER_BITES + 1):
		js.global_position = p1.global_position + Vector2(6, 0)
		jb._catch(p1)
		await _frames(70)
		if bite < Player.FIGHTER_BITES:
			_expect(not p1.is_infected() and p1.bites == bite, "Bite %d: the fighter shrugs it off" % bite)
	_expect(p1.is_infected(), "The %drd bite infects the fighter" % Player.FIGHTER_BITES)
	Rules.players_get_infected = false
	# 對照：普通人一咬就感染
	var t4 := level.player(4)
	t4.set_away(false)
	t4.global_position = Vector2(700, 190)
	js.global_position = Vector2(706, 190)
	jb._catch(t4)
	await _frames(2)
	_expect(t4.is_infected(), "An ordinary person is infected by one bite")
	_finish()


func _punch_at(target: Player) -> void:
	target.global_position = p1.global_position + Vector2(9, 0)
	p1.facing = Vector2.RIGHT
	await _frames(2)
	await _tap("p1_transform")
	await _frames(20)


func _has_prompt(p: Player, text: String) -> bool:
	for pr in p.prompts():
		if String(pr[1]).contains(text):
			return true
	return false


func _teleport(p: Player, pos: Vector2) -> void:
	p.global_position = pos
	p.velocity = Vector2.ZERO
	level.camera.snap_now()


func _tap(action: StringName) -> void:
	await get_tree().physics_frame
	Input.action_press(action)
	await _frames(3)
	Input.action_release(action)
	await _frames(2)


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
	print("  ok   " if ok else "  FAIL ", label)
	if not ok:
		_failures.append(label)


func _finish() -> void:
	if _failures.is_empty():
		print("PASS couch-town fighter_smoke")
		get_tree().quit(0)
	else:
		print("FAILED couch-town fighter_smoke:")
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
