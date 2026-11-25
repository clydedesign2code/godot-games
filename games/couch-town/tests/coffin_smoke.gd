extends Node

## 棺材與墓園冒煙測試：
##   AI 殭屍砍倒 → 原地出現棺材（殭屍不見）；剛封好時打開只是看一眼；封久了會抖、打開就跳出來（滿血）；
##   放太久沒埋會自己破棺而出；你可以抬（變慢），最多 4 人一起抬、人越多越快；抬到墓園空墓穴旁按互動就埋掉；
##   鎮民會自己去抬去埋，好奇的會去掀開。
## 執行：Godot --headless --path games/couch-town --fixed-fps 60 res://tests/CoffinSmoke.tscn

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
	var g := get_tree().get_first_node_in_group("graveyard") as Graveyard
	_expect(g != null and g.free_plots() == 3, "A graveyard with three open plots lies east of the temple")
	_expect(g.global_position.x > 1100.0, "Graveyard is past the temple")

	# ── 砍倒 → 棺材 ──
	var t3 := level.player(3)
	t3.set_away(false)
	t3.global_position = Vector2(500, 190)
	t3.set_form(Player.Form.JIANGSHI)
	t3.die()
	await _frames(5)
	var c := t3.coffin
	_expect(c != null and is_instance_valid(c), "A felled AI jiangshi is sealed in a coffin")
	_expect(c.global_position.distance_to(Vector2(500, 190)) < 1.0, "The coffin lies where it fell")
	await _frames(90)
	_expect(not t3.visible, "The jiangshi itself is gone into the coffin")
	# ── 剛封好時打開：沒事 ──
	_expect(not c.is_restless() and not c.open_by(level.player(4)), "Opening a fresh coffin only peeks; nothing comes out")
	_expect(t3.dead and t3.coffin == c, "...the jiangshi stays sealed")
	# ── 封久了：會抖，打開就跳出來 ──
	c.sealed_for = c.rest_time + 1.0
	await _frames(2)
	_expect(c.is_restless(), "After a while the coffin starts shaking")
	var out := c.open_by(level.player(4))
	await _frames(5)
	_expect(out and not t3.dead and t3.visible and t3.form == Player.Form.JIANGSHI, "Opening a restless coffin lets the jiangshi jump out")
	_expect(t3.hp == Player.JIANGSHI_HP, "...back at full strength")
	# ── 放太久沒埋：自己破棺而出 ──
	t3.die()
	await _frames(5)
	c = t3.coffin
	c.sealed_for = c.breakout_time - 0.05
	await _frames(10)
	_expect(not t3.dead and t3.visible, "Left unburied too long, it breaks out on its own")

	# ── 抬棺 ──
	t3.die()
	await _frames(5)
	c = t3.coffin
	_teleport(p1, c.global_position + Vector2(-14, 0))
	p1.facing = Vector2.RIGHT
	await _frames(3)
	await _tap("p1_interact")
	_expect(p1.dragging == c and c.carriers.size() == 1, "E next to a coffin picks it up")
	var x0 := p1.global_position.x
	await _hold(Vector2.LEFT, 60)
	var solo_dx := absf(p1.global_position.x - x0)
	_expect(solo_dx < 45.0 and solo_dx > 15.0, "Carrying alone is slow (%.0f px in 1 s)" % solo_dx)
	_expect(c.global_position.distance_to(p1.global_position) < 20.0, "The coffin follows behind you")
	# 加人一起抬
	var helpers: Array[Player] = []
	for idx in [4, 5]:
		var h := level.player(idx)
		h.set_away(false)
		h.global_position = c.global_position + Vector2(0, 6)
		helpers.append(h)
	var p2 := level.player(2)
	p2.set_away(false)
	p2.global_position = c.global_position + Vector2(2, -6)
	helpers.append(p2)
	for h in helpers:
		h.start_drag(c)
	_expect(c.carriers.size() == 4, "Four people can carry one coffin")
	var extra := level.player(1)
	_expect(not c.can_join(), "No fifth carrier: at most four")
	_expect(c.carry_speed() > Coffin.CARRY_SPEED[0], "More carriers make it faster (%.2f vs %.2f)" % [c.carry_speed(), Coffin.CARRY_SPEED[0]])
	for h in helpers:
		h.stop_drag()
		h.set_away(true)
	_expect(c.carriers.size() == 1 and extra.dragging == c, "Helpers can let go; you keep carrying")
	# 抬到墓園埋掉
	_teleport(p1, g.plot_global(1) + Vector2(-14, 12))
	c.global_position = g.plot_global(1) + Vector2(0, 8)
	await _frames(3)
	_expect(p1.prompts().size() > 0 and p1.prompts()[0][1] == "BURY IT", "Next to an open plot the prompt says BURY IT")
	await _tap("p1_interact")
	await _frames(3)
	_expect(not is_instance_valid(c) and t3.buried, "E buries the coffin: the jiangshi is gone for good")
	_expect(g.free_plots() == 2, "That plot is now a new grave")

	# ── 鎮民自己去抬去埋 ──
	var t4 := level.player(4)
	t4.set_away(false)
	t4.global_position = Vector2(1100, 190)
	t4.set_form(Player.Form.JIANGSHI)
	t4.die()
	await _frames(5)
	var c2 := t4.coffin
	c2.rest_time = 999.0
	c2.breakout_time = 999.0
	var t5 := level.player(5)
	var b5 := _brain(t5)
	t5.set_away(false)
	t5.global_position = Vector2(1060, 190)
	b5.active = true
	b5.curiosity = 0.0
	b5.force("bury")
	_expect(await _until(func() -> bool: return t5.dragging == c2, 900), "A townsperson walks over and picks up the coffin")
	_expect(await _until(func() -> bool: return g.free_plots() == 1, 2400), "...and carries it to the graveyard to bury it")
	_expect(g.free_plots() == 1, "Another new grave")

	# ── 好奇的鎮民去掀開 ──
	var t3b := level.player(3)
	t3b.release_from_coffin(Vector2(700, 190))
	t3b.die()
	await _frames(5)
	var c3 := t3b.coffin
	c3.sealed_for = c3.rest_time + 1.0
	c3.breakout_time = 999.0
	b5.curiosity = 1.0
	t5.global_position = Vector2(660, 190)
	b5.force("peek")
	_expect(await _until(func() -> bool: return not t3b.dead, 900), "A curious townsperson opens a restless coffin and lets it out")
	_expect(b5.activity == "flee" or b5.activity == "", "...then runs")
	_finish()


func _teleport(p: Player, pos: Vector2) -> void:
	p.global_position = pos
	p.velocity = Vector2.ZERO
	level.camera.snap_now()


func _hold(dir: Vector2, frames: int) -> void:
	var names := {"right": dir.x > 0, "left": dir.x < 0, "down": dir.y > 0, "up": dir.y < 0}
	for _i in range(frames):
		await get_tree().physics_frame
		for v in names:
			if names[v]:
				Input.action_press(StringName("p1_" + v))
	for v in names:
		Input.action_release(StringName("p1_" + v))
	await _frames(5)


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
		print("PASS couch-town coffin_smoke")
		get_tree().quit(0)
	else:
		print("FAILED couch-town coffin_smoke:")
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
