extends Node

## 驅魔人冒煙測試（用戶 2026-12-01／02：教堂的驅魔人對付西方怪物，照電影慣例；對口才能收服，不對口只能擋）：
##   教堂拿起十字架變驅魔人、全鎮一次一位；聖水定住狼人；銀匕首五下讓狼人變回人（AI 不再追人）；
##   驅魔人打殭屍、道士打狼人都只會彈開；回教堂補聖水、盆要等；放回十字架變回人；F2 交給 AI 前先變回人。
## 執行：Godot --headless --path games/couch-town --fixed-fps 60 res://tests/ExorcistSmoke.tscn

@onready var level: StreetCafe = $StreetCafe

var _failures: Array[String] = []
var p1: Player
var church: Landmark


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
	_park(level.player(2))
	for t in level.townsfolk():
		_park(t)
	church = level.get_node("World/Church") as Landmark
	await _frames(5)

	# ── 規則 ──
	_expect(Rules.church, "Free Town: the church gives out the cross")
	Rules.use(Rules.Mode.NIGHT)
	var night_off := not Rules.church
	Rules.use(Rules.Mode.ROOMS)
	_expect(night_off and not Rules.church, "Night Rounds and Room by Room: no exorcist (no werewolves there)")
	Rules.use(Rules.Mode.FREE_TOWN)

	# ── 教堂：拿起十字架 ──
	_teleport(p1, church.interact_point())
	await _frames(3)
	_expect(_has_prompt(p1, "TAKE THE CROSS"), "At the church door you are offered the cross")
	await _tap(&"p1_interact")
	_expect(await _until(func() -> bool: return p1.form == Player.Form.EXORCIST, 90), "Taking the cross makes you the exorcist")
	_expect(p1.holy_water == Player.HOLY_WATER, "...with %d holy water" % Player.HOLY_WATER)
	_expect(church._church_state() & 2 != 0, "The cross is gone from the church door while someone has it")
	await _until(func() -> bool: return not p1.is_transforming(), 60)
	# 一次一位
	level.set_p2_ai(false)
	var p2 := level.player(2)
	p2.set_away(false)
	p2.set_form(Player.Form.HUMAN)
	_teleport(p2, church.interact_point() + Vector2(6, 0))
	await _frames(3)
	_expect(not church.can_interact(p2) and _has_prompt(p2, "P1 IS THE EXORCIST"), "Only one exorcist at a time (P2 is told why)")
	p2.set_away(true)

	# ── 聖水定住狼人，銀匕首五下變回人 ──
	var t3 := level.player(3)
	var b3 := _brain(t3)
	t3.set_away(false)
	t3.set_form(Player.Form.WEREWOLF)
	_teleport(p1, Vector2(300, 190))
	t3.global_position = p1.global_position + Vector2(12, 0)
	b3.force("prowl")   # 當成正在獵人的狼人，但 AI 先不動（不然它會先撲過來）
	p1.facing = Vector2.RIGHT
	await _frames(2)
	_expect(_has_prompt(p1, "HOLY WATER") and _has_prompt(p1, "SILVER DAGGER"), "Next to a werewolf: HOLY WATER and SILVER DAGGER prompts")
	await _tap(&"p1_interact")
	_expect(t3.is_frozen() and p1.holy_water == Player.HOLY_WATER - 1, "Holy water freezes the werewolf and uses one bottle")
	for k in range(Player.WEREWOLF_HP - 1):
		await _tap(&"p1_transform")
		await _frames(16)
	_expect(t3.form == Player.Form.WEREWOLF and t3.hp == 1 and t3.is_frozen(), "Each dagger hit costs it one HP; it stays frozen (hp %d)" % t3.hp)
	b3.active = true
	await _tap(&"p1_transform")
	_expect(await _until(func() -> bool: return t3.form == Player.Form.HUMAN, 60), "The fifth hit lifts the curse: the werewolf turns back into a person")
	_expect(not t3.dead and not t3.is_frozen(), "...alive and free to move")
	await _frames(10)
	_expect(b3.activity not in ["prowl", "chase", "retreat", "lost"], "...and the AI stops hunting people (%s)" % b3.activity)
	_park(t3)

	# ── 驅魔人打殭屍：只能擋 ──
	var t4 := level.player(4)
	t4.set_away(false)
	t4.set_form(Player.Form.JIANGSHI)
	_teleport(p1, Vector2(300, 190))
	t4.global_position = p1.global_position + Vector2(12, 0)
	p1.facing = Vector2.RIGHT
	await _frames(3)
	_expect(_has_prompt(p1, "DAGGER: ONLY PUSHES IT BACK"), "Next to a jiangshi the exorcist is told the dagger only pushes it back")
	var x0 := t4.global_position.x
	await _tap(&"p1_transform")
	await _frames(14)
	_expect(t4.hp == Player.JIANGSHI_HP and t4.global_position.x > x0 + 4.0, "The dagger pushes the jiangshi back but does no damage")
	t4.global_position = p1.global_position + Vector2(12, 0)
	await _frames(3)
	var water := p1.holy_water
	await _tap(&"p1_interact")
	_expect(not t4.is_frozen() and p1.holy_water == water - 1, "Holy water does not freeze a jiangshi (it only pushes it back)")
	_park(t4)

	# ── 回教堂補聖水；盆要等 ──
	_teleport(p1, church.interact_point())
	await _frames(3)
	_expect(_has_prompt(p1, "REFILL HOLY WATER"), "Back at the church: REFILL HOLY WATER")
	await _tap(&"p1_interact")
	_expect(p1.holy_water == Player.HOLY_WATER and church.basin_wait() > 0.0, "Holy water is full again; the basin needs time")
	_expect(church._church_state() & 4 != 0, "...and the basin by the door is drawn dry until it refills")
	p1.holy_water -= 1
	await _frames(3)
	_expect(not church.can_interact(p1) and _has_prompt(p1, "BASIN REFILLS"), "Right after, the empty basin can't refill you (you're told when)")
	church._basin_wait = 0.0
	await _tap(&"p1_interact")
	await _frames(3)
	_expect(p1.holy_water == Player.HOLY_WATER and _has_prompt(p1, "PUT THE CROSS BACK"), "Full: you can put the cross back")

	# ── 香爐：驅魔人不能同時當道士 ──
	var censer := level.get_node("World/Censer") as Landmark
	_teleport(p1, censer.interact_point())
	await _frames(3)
	_expect(not censer.can_interact(p1) and _has_prompt(p1, "PUT THE CROSS BACK FIRST"), "The exorcist can't also become the Taoist")

	# ── 放回十字架 ──
	_teleport(p1, church.interact_point())
	await _frames(3)
	await _tap(&"p1_interact")
	_expect(await _until(func() -> bool: return p1.form == Player.Form.HUMAN, 90), "Putting the cross back makes you a normal person")
	await _until(func() -> bool: return not p1.is_transforming(), 60)

	# ── 道士打狼人：只能擋，符貼不上 ──
	p1.set_form(Player.Form.TAOIST)
	var t5 := level.player(5)
	t5.set_away(false)
	t5.set_form(Player.Form.WEREWOLF)
	_teleport(p1, Vector2(300, 190))
	t5.global_position = p1.global_position + Vector2(12, 0)
	p1.facing = Vector2.RIGHT
	await _frames(3)
	_expect(_has_prompt(p1, "SWORD: ONLY PUSHES IT BACK") and not _has_prompt(p1, "SEAL IT"),
		"Next to a werewolf the Taoist can't seal it; the sword only pushes it back")
	var wx := t5.global_position.x
	await _tap(&"p1_transform")
	await _frames(14)
	_expect(t5.form == Player.Form.WEREWOLF and t5.hp == Player.WEREWOLF_HP and t5.global_position.x > wx + 4.0,
		"The peach-wood sword pushes the werewolf back but can't hurt it")
	_park(t5)
	p1.set_form(Player.Form.HUMAN)

	# ── F2：把驅魔人 P2 交給 AI，先變回人 ──
	level.set_p2_ai(false)
	p2.set_away(false)
	p2.set_form(Player.Form.EXORCIST)
	level.set_p2_ai(true)
	await _frames(2)
	_expect(p2.form != Player.Form.EXORCIST and church.current_exorcist() == null, "Handing an exorcist P2 to the AI frees the exorcist slot")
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
		print("PASS couch-town exorcist_smoke")
		get_tree().quit(0)
	else:
		print("FAILED couch-town exorcist_smoke:")
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
