extends Node

## 系統冒煙測試（2026-11-26 整體 review 找到的系統性問題，每一條都先在這裡重現再修）：
##   規則表：每種玩法的規則都在 Rules 裡填滿；進關卡時套用，不會從上一個模式漏過來。
##   狀態清理：被打倒／定住的殭屍倒下再回來，不會還躺著；異變到一半被嚇到，感染不會消失；被嚇到就不算在憋氣。
##   互動：提示寫什麼，按下去就做什麼（道士在椅子旁貼符，不會變成坐下）；被定住的殭屍旁邊照樣提示揮劍。
##   AI：隔著牆找你會繞路走門，不會一直頂著牆；F2 交接時不會留下 AI 道士佔著名額，也不會留一個倒下的 P2。
## 執行：Godot --headless --path games/couch-town --fixed-fps 60 res://tests/SystemSmoke.tscn

@onready var level: StreetCafe = $StreetCafe

var _failures: Array[String] = []
var p1: Player
var p2: Player


func _ready() -> void:
	process_physics_priority = 100
	call_deferred("_run")


func _brain(p: Player) -> NpcBrain:
	for node in get_tree().get_nodes_in_group("npc_brains"):
		if (node as NpcBrain).npc == p:
			return node
	return null


func _park(p: Player) -> void:
	var b := _brain(p)
	if b != null:
		b.active = false
		b.release()
	p.set_away(true)


func _run() -> void:
	p1 = level.player(1)
	p2 = level.player(2)
	_park(p2)
	for t in level.townsfolk():
		_park(t)
	await _frames(5)

	# ── 規則表 ──
	_expect(Rules.mode == Rules.Mode.FREE_TOWN and Rules.change_key and not Rules.players_get_infected,
		"A level on its own runs the Free Town rules")
	var rules_script: GDScript = Rules
	for rule: String in Rules.TABLE:
		_expect((Rules.TABLE[rule] as Array).size() == Rules.Mode.size(), "Rule '%s' is filled in for every mode" % rule)
		_expect(typeof(rules_script.get(rule)) == TYPE_BOOL, "Rule '%s' is a real switch the game reads" % rule)
	Rules.use(Rules.Mode.NIGHT)
	_expect(not Rules.change_key and Rules.players_get_infected and not Rules.friend_secret_change,
		"Night rules: no change key, players get infected, the friend does not change in secret")
	Rules.use(Rules.Mode.ROOMS)
	_expect(not Rules.change_key and not Rules.incense, "Room rules: no change key, no incense")
	Rules.use(Rules.Mode.FREE_TOWN)

	# ── 狀態清理：被打倒的 AI 殭屍 → 砍倒封棺 → 破棺而出，不會還躺著 ──
	var t3 := level.player(3)
	t3.set_away(false)
	t3.global_position = Vector2(300, 190)
	t3.set_form(Player.Form.JIANGSHI)
	_teleport(p1, Vector2(280, 190))
	await _frames(3)
	for _i in range(Player.KNOCKDOWN_HITS):
		t3.hit_by_fist(p1)
	_expect(t3.is_knocked(), "(setup) three punches knock the jiangshi down")
	t3.die()
	await _frames(5)
	var c := t3.coffin
	_expect(c != null, "(setup) the felled jiangshi is in a coffin")
	c.sealed_for = c.breakout_time
	await _frames(5)
	_expect(not t3.dead and not t3.is_knocked(), "A jiangshi that breaks out of its coffin stands up (not still knocked down)")
	_expect(t3.current_pose()[0] != "knocked", "...and is not drawn lying down")
	# 再砍倒、埋掉，清場
	t3.die()
	await _frames(3)
	if t3.coffin != null:
		t3.coffin.bury()
	await _frames(3)

	# ── 狀態清理：真人控制的殭屍被打倒 → 砍倒 → 變回人，不會躺在地上 ──
	level.set_p2_ai(false)
	p2.set_away(false)
	p2.set_form(Player.Form.JIANGSHI)
	_teleport(p2, p1.global_position + Vector2(16, 0))
	await _frames(3)
	for _i in range(Player.KNOCKDOWN_HITS):
		p2.hit_by_fist(p1)
	p2.die()
	await _frames(3)
	p2.revive(p1.global_position + Vector2(16, 0))
	await _frames(3)
	_expect(p2.form == Player.Form.HUMAN and not p2.is_knocked(),
		"A player who comes back as a person is on their feet (not still knocked down)")
	var x0 := p2.global_position.x
	Input.action_press(&"p2_right")
	await _frames(20)
	Input.action_release(&"p2_right")
	_expect(p2.global_position.x - x0 > 8.0, "...and can walk right away (%.0f px)" % (p2.global_position.x - x0))
	level.set_p2_ai(true)
	_park(p2)

	# ── 狀態清理：異變到一半被嚇到，感染不會消失 ──
	var t4 := level.player(4)
	t4.set_away(false)
	t4.global_position = Vector2(200, 190)
	t4.infect_time = Vector2(0.2, 0.2)
	t4.infect()
	_expect(await _until(func() -> bool: return t4.is_transforming(), 120), "(setup) the bitten townsperson starts to turn")
	t4.stun(t4.global_position + Vector2(10, 0))
	_expect(await _until(func() -> bool: return t4.form == Player.Form.JIANGSHI, 300),
		"Being startled halfway through turning does not cure you: you still turn")
	_park(t4)

	# ── 狀態清理：被嚇到就不算在憋氣 ──
	_teleport(p1, Vector2(280, 190))
	Input.action_press(&"p1_breath")
	await _frames(10)
	_expect(p1.holding_breath, "(setup) holding breath")
	p1.stun(p1.global_position + Vector2(10, 0))
	await _frames(2)
	_expect(not p1.holding_breath, "A startled player is no longer holding their breath")
	Input.action_release(&"p1_breath")
	await _until(func() -> bool: return not p1.is_stunned(), 120)

	# ── 互動：提示寫什麼，按下去就做什麼 ──
	var seat := level.get_node("World/Cafe/SeatA1") as Seat
	p1.set_form(Player.Form.TAOIST)
	_teleport(p1, Vector2(seat.global_position.x, 98))
	var t5 := level.player(5)
	t5.set_away(false)
	t5.set_form(Player.Form.JIANGSHI)
	t5.global_position = p1.global_position + Vector2(0, 12)
	await _frames(4)
	_expect(p1.nearest_free_seat() != null, "(setup) the Taoist stands next to a free chair")
	_expect(_has_prompt(p1, "SEAL IT") and not _has_prompt(p1, "SIT"), "Next to a chair and a jiangshi the Taoist is told SEAL IT, not SIT")
	await _tap(&"p1_interact")
	_expect(t5.is_frozen() and not p1.is_sitting(), "...and pressing the key seals it (does not sit down)")
	await _frames(4)
	_expect(_has_prompt(p1, "SWORD"), "Next to a frozen jiangshi the Taoist still gets the SWORD prompt")
	_expect(not _has_prompt(p1, "HOLD BREATH"), "...but no HOLD BREATH: a frozen jiangshi is no threat")
	_park(t5)
	t5.set_form(Player.Form.HUMAN)
	p1.set_form(Player.Form.HUMAN)

	# ── AI：隔著牆找你會繞路走門 ──
	var brain := level.brain
	level.set_p2_ai(true)
	p2.set_away(false)
	brain.active = true
	brain.react = false
	_teleport(p1, Vector2(500, 122))   # 咖啡廳裡，貼著正面的牆
	p2.global_position = Vector2(500, 158)   # 牆外的人行道，直線距離很近
	await _frames(3)
	brain.force("visit")
	var reached := await _until(func() -> bool: return p2.global_position.distance_to(p1.global_position) < 26.0, 60 * 14)
	_expect(reached, "The friend walks round through the door to reach you (ends %.0f px away, %s/%s)"
		% [p2.global_position.distance_to(p1.global_position), brain.activity, brain.step])
	brain.active = false
	brain.release()

	# ── AI：F2 交接 ──
	level.set_p2_ai(false)
	p2.set_form(Player.Form.TAOIST)
	level.set_p2_ai(true)
	var censer := level.get_node("World/Censer") as Landmark
	_teleport(p1, censer.interact_point() + Vector2(0, 2))
	await _frames(3)
	_expect(p2.form != Player.Form.TAOIST and censer.can_interact(p1),
		"Handing a Taoist P2 back to the AI frees the Taoist slot for you")
	brain.active = false
	brain.release()
	p2.set_form(Player.Form.JIANGSHI)
	p2.set_away(false)
	p2.global_position = Vector2(700, 190)
	p2.die()
	await _frames(5)
	_expect(p2.dead and p2.coffin != null, "(setup) the AI friend lies in a coffin")
	level.set_p2_ai(false)
	await _frames(5)
	_expect(not p2.dead and p2.visible and p2.form == Player.Form.JIANGSHI,
		"Taking over P2 while it lies in a coffin lets it out: you get a character you can move")
	_expect(get_tree().get_nodes_in_group("coffins").filter(func(n: Node) -> bool: return (n as Coffin).jiangshi == p2).is_empty(),
		"...and its coffin is gone")
	_finish()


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
		print("PASS couch-town system_smoke")
		get_tree().quit(0)
	else:
		print("FAILED couch-town system_smoke:")
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
