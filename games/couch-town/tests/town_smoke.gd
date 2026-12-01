extends Node

## 鎮民、感染、憋氣、道士的冒煙測試。
##   殭屍碰到鎮民 → 感染、臉色發青 → 當眾異變成殭屍；
##   你憋氣時殭屍感覺不到你；憋氣會用完、要喘一下；
##   在香爐上香變道士（拿到 3 張符），全鎮只能一位；道士揮劍；
##   貼符把殭屍定住；砍 9 刀還活著、第 10 刀倒下；殭屍倒下後香爐提示消失；再上香變回人。
## 執行：Godot --headless --path games/couch-town --fixed-fps 60 res://tests/TownSmoke.tscn

@onready var level: StreetCafe = $StreetCafe

var _failures: Array[String] = []
var p1: Player
var p2: Player
var t3: Player
var t4: Player
var t5: Player
var b3: NpcBrain
var b4: NpcBrain
var b5: NpcBrain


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
	p2 = level.player(2)
	t3 = level.player(3)
	t4 = level.player(4)
	t5 = level.player(5)
	b3 = _brain(t3)
	b4 = _brain(t4)
	b5 = _brain(t5)
	await _frames(5)
	_expect(level.townsfolk().size() == 3, "Three townsfolk live in town")
	_expect(t3.ai_controlled and t4.ai_controlled and t5.ai_controlled, "Townsfolk are AI-controlled")
	_expect(b3.role == "townsfolk" and b3.npc == t3, "Each townsperson has its own brain")
	_expect(t3.body_color != t4.body_color and t4.body_color != t5.body_color, "Townsfolk look different from each other")
	# AI 朋友與 t4 先離場，只留 t3（受害者）和 t5（殭屍）
	level.brain.active = false
	level.brain.release()
	p2.set_away(true)
	b4.active = false
	b4.release()
	t4.set_away(true)
	_teleport(p1, Vector2(100, 190))
	await _frames(60)
	_expect(b3.activity != "" and b5.activity != "", "Townsfolk go about their day")

	# ── 感染：殭屍碰到普通人 ──
	t3.infect_time = Vector2(2, 2)
	b3.react = false
	t3.global_position = Vector2(640, 190)
	b3.force_wait(60.0)
	t5.global_position = Vector2(600, 190)
	t5.set_form(Player.Form.JIANGSHI)
	b5._monster_left = INF
	b5.force("prowl")
	_expect(await _until(func() -> bool: return b3.is_infected(), 400), "Jiangshi pokes a townsperson and infects them")
	_expect(t3.form == Player.Form.HUMAN, "Infected townsperson still looks human at first")
	var max_sick := 0.0
	for _i in range(200):
		await get_tree().physics_frame
		max_sick = maxf(max_sick, t3.sick)
		if t3.form == Player.Form.JIANGSHI:
			break
	_expect(max_sick > 0.5, "Infected townsperson turns pale green before changing (%.2f)" % max_sick)
	_expect(await _until(func() -> bool: return t3.form == Player.Form.JIANGSHI, 120), "Infected townsperson mutates into a jiangshi")
	_expect(not t3.away, "The mutation happens out in the open")
	_expect(t3.hp == Player.JIANGSHI_HP, "New jiangshi starts with %d hit points" % Player.JIANGSHI_HP)
	await _frames(40)
	_expect(b3.is_monster() and b3.activity in ["prowl", "chase", "retreat", "lost"], "The new jiangshi roams like a monster")

	# ── 憋氣 ──
	b5.active = false
	b5.release()
	t5.set_away(true)
	b3.react = true
	p1.breath_capacity = 30.0
	p1.breath = 30.0
	# 先憋住氣，再讓殭屍靠近
	await get_tree().physics_frame
	Input.action_press(&"p1_breath")
	await _frames(3)
	t3.global_position = Vector2(660, 190)
	b3.force("prowl")
	_teleport(p1, Vector2(700, 190))
	var caught := false
	var chased := false
	for _i in range(180):
		await get_tree().physics_frame
		caught = caught or p1.is_stunned()
		chased = chased or (b3.activity == "chase" and b3._target == p1)
	_expect(p1.holding_breath, "Holding the breath key holds your breath")
	_expect(not caught and not chased, "Jiangshi cannot sense someone holding their breath")
	_expect(p1.breath < 30.0, "Holding your breath uses it up")
	Input.action_release(&"p1_breath")
	await _frames(2)
	_expect(not p1.holding_breath, "Letting go breathes again")
	p1.breath_capacity = 1.0
	p1.breath = 1.0
	b3.active = false
	b3.release()
	t3.set_away(true)
	Input.action_press(&"p1_breath")
	await _frames(75)
	_expect(not p1.holding_breath and p1.is_gasping(), "Breath runs out and you have to gasp")
	Input.action_release(&"p1_breath")
	await _frames(90)
	_expect(t4.breath_capacity != t3.breath_capacity, "Everyone can hold their breath for a different time")

	# ── 道士 ──
	_teleport(p1, Vector2(960, 172))
	p1.facing = Vector2.UP
	var censer := level.get_node("World/Censer") as Landmark
	_expect(censer.can_interact(p1), "You can light incense at the temple burner")
	await _tap("p1_interact")
	await _frames(70)
	_expect(p1.form == Player.Form.TAOIST, "Lighting incense makes you the Taoist")
	_expect(p1.talismans == Player.TALISMANS, "The Taoist gets %d talismans" % Player.TALISMANS)
	t4.set_away(false)
	t4.global_position = Vector2(962, 172)
	_expect(not censer.can_interact(t4), "Only one person in town can be the Taoist")
	await _tap("p1_transform")
	_expect(p1.is_swinging() and p1.form == Player.Form.TAOIST, "As the Taoist, the change key swings the peach-wood sword")
	await _frames(30)

	# ── 貼符定身 + 砍十刀 ──
	t4.set_away(true)
	t3.set_away(false)
	t3.global_position = Vector2(972, 174)
	p1.facing = Vector2.RIGHT
	await _frames(3)
	_expect(censer.hint_active(), "Incense smoke warns that a jiangshi is out")
	await _tap("p1_interact")
	_expect(t3.is_frozen(), "Talisman on the forehead freezes the jiangshi")
	_expect(p1.talismans == Player.TALISMANS - 1, "Using a talisman spends one")
	# 劍擊會撕破符並擊退，測十刀門檻時每刀重新靠近；AI 不另行追逐干擾。
	b3.active = false
	b3.release()
	for k in range(9):
		_teleport(p1, t3.global_position + Vector2(-14, 0))
		p1.facing = Vector2.RIGHT
		await _tap("p1_transform")
		await _frames(18)
		if k == 0:
			_expect(not t3.is_frozen(), "The first sword hit breaks the talisman restraint")
	_expect(t3.hp == 1 and not t3.dead, "Nine sword hits are not enough (hp %d)" % t3.hp)
	_teleport(p1, t3.global_position + Vector2(-14, 0))
	p1.facing = Vector2.RIGHT
	await _tap("p1_transform")
	await _frames(18)
	_expect(t3.dead, "The tenth sword hit fells the jiangshi")
	await _frames(90)
	_expect(not t3.visible, "The fallen jiangshi fades away")
	_expect(not censer.hint_active(), "Incense smoke goes back to normal once no jiangshi is out")

	# ── 符咒用完去宮廟的符咒桌補，桌子補貨有冷卻 ──
	var table := level.get_node("World/TalismanTable") as TalismanTable
	_expect(table.stock == TalismanTable.MAX_STOCK, "The temple talisman table starts full (%d)" % table.stock)
	var before := p1.talismans
	_teleport(p1, table.interact_point() + Vector2(0, 2))
	await _frames(3)
	await _tap("p1_interact")
	_expect(p1.talismans == Player.TALISMANS and table.stock == TalismanTable.MAX_STOCK - (Player.TALISMANS - before), "E at the table refills you to %d (table now %d)" % [Player.TALISMANS, table.stock])
	table.stock = 0
	p1.talismans = 2
	await _tap("p1_interact")
	_expect(p1.talismans == 2, "An empty table gives nothing")
	_expect(p1.prompts().any(func(it: Array) -> bool: return String(it[1]).begins_with("NEW TALISMAN IN")), "The prompt says when the next talisman appears")
	table._regen_left = 0.05
	await _frames(10)
	_expect(table.stock == 1, "After the cooldown a new talisman appears")
	await _tap("p1_interact")
	_expect(p1.talismans == 3 and table.stock == 0, "You can take it")
	_teleport(p1, Vector2(960, 172))
	await _frames(3)

	# ── 再上香變回人，道士位子空出來 ──
	p1.facing = Vector2.UP
	await _tap("p1_interact")
	await _frames(70)
	_expect(p1.form == Player.Form.HUMAN, "Lighting incense again turns the Taoist back into a person")
	t4.set_away(false)
	_expect(censer.can_interact(t4), "Then someone else can become the Taoist")
	_finish()


func _teleport(p: Player, pos: Vector2) -> void:
	p.global_position = pos
	p.velocity = Vector2.ZERO
	if not p.ai_controlled:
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
	if ok:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		_failures.append(label)


func _finish() -> void:
	if _failures.is_empty():
		print("PASS couch-town town_smoke")
		get_tree().quit(0)
	else:
		print("FAILED couch-town town_smoke:")
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
