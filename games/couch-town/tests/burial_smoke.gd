extends Node

## 埋葬淨化冒煙測試（用戶 2026-12-01：埋進土裡的殭屍出來時變回正常人，鎮上的人就慢慢回來）：
##   埋了不會馬上出來；快出來前墳會抖；時間到從墳前站起來，是普通人、墓穴空出來；鎮民重新過日子、也可以再被咬；
##   AI 朋友埋了不會先在家醒來，也是從墳裡出來；一間一間不會出來。
## 執行：Godot --headless --path games/couch-town --fixed-fps 60 res://tests/BurialSmoke.tscn

@onready var level: StreetCafe = $StreetCafe

var _failures: Array[String] = []
var g: Graveyard


func _ready() -> void:
	process_physics_priority = 100
	call_deferred("_run")


func _brain(p: Player) -> NpcBrain:
	for node in get_tree().get_nodes_in_group("npc_brains"):
		if (node as NpcBrain).npc == p:
			return node
	return null


func _run() -> void:
	level.brain.active = false
	level.brain.release()
	level.player(2).set_away(true)
	for t in level.townsfolk():
		var b := _brain(t)
		b.active = false
		b.release()
		t.set_away(true)
	await _frames(5)
	g = get_tree().get_first_node_in_group("graveyard") as Graveyard
	_expect(Rules.buried_rise, "Free Town: buried jiangshi rise again")

	# ── 埋一個 AI 殭屍鎮民 ──
	var t3 := level.player(3)
	var b3 := _brain(t3)
	b3.active = true
	var plot := await _bury(t3)
	_expect(plot >= 0 and t3.dead and t3.buried, "(setup) a jiangshi townsperson is buried")
	await _frames(60)
	_expect(t3.dead and g.filled[plot], "It does not come out right away")
	_expect(g.rise_left(plot) > g.rise_time - 2.0, "The grave counts down to the rising (%.0fs left)" % g.rise_left(plot))
	g._buried_for[plot] = g.rise_time - g.STIR_TIME + 0.5
	await _frames(2)
	_expect(g._stir(plot) > 0.0, "Shortly before, the grave starts to stir")
	var risen := await _until(func() -> bool: return not t3.dead, int(g.STIR_TIME * 60) + 30)
	_expect(risen, "When the time is up, the buried one comes out")
	_expect(t3.form == Player.Form.HUMAN and t3.visible and not t3.buried and not t3.is_infected(),
		"...as a clean, normal person")
	_expect(t3.global_position.distance_to(g.plot_global(plot)) < 16.0, "...standing at their grave")
	await _frames(2)
	_expect(not g.filled[plot], "...and the plot is open to use again")
	await _frames(30)
	_expect(b3.activity != "dead" and b3.activity != "", "The risen townsperson goes back to daily life (%s)" % b3.activity)
	t3.infect_time = Vector2(30, 30)
	t3.infect()
	_expect(t3.is_infected(), "...and can be bitten again (the loop goes on)")
	b3.active = false
	b3.release()
	t3.set_away(true)

	# ── AI 朋友：埋了不先在家醒來，也從墳裡出來 ──
	var p2 := level.player(2)
	level.brain.active = true
	var fplot := await _bury(p2)
	_expect(fplot >= 0 and p2.dead and p2.buried, "(setup) the AI friend is buried as a jiangshi")
	await _frames(int(level.brain.respawn_time * 60) + 30)
	_expect(p2.dead, "The buried friend does not wake up at home early")
	g._buried_for[fplot] = g.rise_time - 0.1
	_expect(await _until(func() -> bool: return not p2.dead, 30), "The friend rises from the grave too")
	_expect(p2.form == Player.Form.HUMAN and p2.global_position.distance_to(g.plot_global(fplot)) < 16.0,
		"...as a person, at the grave")
	level.brain.active = false
	level.brain.release()

	# ── 一間一間的規則：不會出來 ──
	Rules.use(Rules.Mode.ROOMS)
	var t4 := level.player(4)
	var plot4 := await _bury(t4)
	g._buried_for[plot4] = g.rise_time + 5.0
	await _frames(10)
	_expect(t4.dead and t4.buried, "With Room rules, the buried stay buried")
	Rules.use(Rules.Mode.FREE_TOWN)
	_finish()


## 把 p 變成殭屍、砍倒、封棺，直接埋進最近的空墓穴（跟 Player.try_bury 同一套）。回傳墓穴編號。
func _bury(p: Player) -> int:
	p.set_away(false)
	p.global_position = g.global_position + Vector2(0, 10)
	p.set_form(Player.Form.JIANGSHI)
	await _frames(2)
	p.die()
	await _frames(3)
	var c := p.coffin
	if c == null:
		return -1
	var i := g.any_free_plot(c.global_position)
	g.fill(i, p)
	c.bury()
	await _frames(2)
	return i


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
		print("PASS couch-town burial_smoke")
		get_tree().quit(0)
	else:
		print("FAILED couch-town burial_smoke:")
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
