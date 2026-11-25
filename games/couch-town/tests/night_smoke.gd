extends Node

## 夜晚回合冒煙測試：開場有人被咬、真人玩家也會被感染、變成殭屍的玩家會咬人；
## 三種結局（全部砍倒＝安全、全鎮變殭屍＝淪陷、撐到天亮）。
## 執行：Godot --headless --path games/couch-town --fixed-fps 60 res://tests/NightSmoke.tscn

@onready var night: Node = $NightRounds

var _failures: Array[String] = []
var level: StreetCafe
var p1: Player


func _ready() -> void:
	process_physics_priority = 100
	call_deferred("_run")


func _run() -> void:
	level = night.level
	p1 = level.player(1)
	await _frames(10)
	_expect(Player.infect_players, "Night rounds: players can be infected")
	_expect(night.state == "intro", "Night opens with an intro banner")
	var zero: Player = night.patient_zero
	_expect(zero != null and zero.ai_controlled and zero.is_infected(), "Someone in town (not you) starts the night already bitten")
	_expect(zero.form == Player.Form.HUMAN, "...and still looks human at first")
	# 其他人先離場，只留第一個殭屍和你（你站得遠遠的）
	for b in get_tree().get_nodes_in_group("npc_brains"):
		var brain := b as NpcBrain
		if brain.npc != zero:
			brain.active = false
			brain.release()
			brain.npc.set_away(true)
	_teleport(p1, Vector2(60, 160) if zero.global_position.x > 400 else Vector2(1030, 160))
	_expect(await _until(func() -> bool: return zero.form == Player.Form.JIANGSHI, 900), "The bitten one turns into a jiangshi")
	_expect(night.ever_turned, "Director notices the first jiangshi")
	# ── 你被咬：會感染、然後換你當殭屍 ──
	p1.infect_time = Vector2(1, 1)
	# 放到空曠的馬路上，中間沒有牆
	zero.global_position = Vector2(500, 190)
	zero.velocity = Vector2.ZERO
	_teleport(p1, Vector2(540, 190))
	_expect(await _until(func() -> bool: return p1.is_infected(), 600), "Jiangshi bite infects you in night rounds")
	_expect(await _until(func() -> bool: return p1.form == Player.Form.JIANGSHI, 200), "You turn into a jiangshi")
	# ── 你咬鎮民 ──
	var t3: Player = null
	for p in level.townsfolk():
		if p != zero and p.form == Player.Form.HUMAN:
			t3 = p
			break
	var b3: NpcBrain = null
	for b in get_tree().get_nodes_in_group("npc_brains"):
		if (b as NpcBrain).npc == t3:
			b3 = b
	t3.set_away(false)
	b3.active = true
	b3.react = false
	b3.force_wait(30.0)
	await _frames(40)
	t3.global_position = p1.global_position + Vector2(6, 0)
	await _frames(5)
	_expect(t3.is_infected(), "As a jiangshi, touching a townsperson infects them (P%d, p1 %s stunned=%s)" % [t3.player_index, p1.form_name(), p1.is_stunned()])
	# ── 結局：淪陷（沒有人還是乾淨的）：其他人都離場了，你又變成殭屍，這晚應該已經結束 ──
	for p in level.players():
		if p.form == Player.Form.HUMAN and not p.away:
			p.set_away(true)
	await _frames(3)
	_expect(night.state == "over" and night.result == "fell", "Nobody clean left: the town fell (%s)" % night.result)
	# ── 結局：全部砍倒 ──
	night.state = "night"
	night.result = ""
	for p in level.players():
		if p.form == Player.Form.JIANGSHI and not p.away:
			p.die()
	# 被咬還沒發作的人也要處理掉，才算全部清乾淨
	t3.die()
	# 找一位還乾淨的人回到街上（不能是第一個殭屍）
	var clean: Player = null
	for p in level.players():
		if p != p1 and p.form == Player.Form.HUMAN and not p.dead and not p.is_infected():
			clean = p
			break
	clean.set_away(false)
	await _frames(3)
	var coffins := get_tree().get_nodes_in_group("coffins")
	_expect(night.state == "night" and coffins.size() > 0, "Felled jiangshi lie in coffins; the night is not won until they are buried")
	for c in coffins:
		(c as Coffin).bury()
	await _frames(3)
	_expect(night.state == "over" and night.result == "sealed", "Every jiangshi buried: the town is safe (%s)" % night.result)
	# ── 結局：天亮 ──
	night.state = "night"
	night.result = ""
	night.ever_turned = false
	night.time_left = 0.2
	await _frames(20)
	_expect(night.state == "over" and night.result == "dawn", "Lasting until dawn ends the night (%s)" % night.result)
	_finish()


func _teleport(p: Player, pos: Vector2) -> void:
	p.global_position = pos
	p.velocity = Vector2.ZERO
	level.camera.snap_now()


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
	Player.infect_players = false
	if _failures.is_empty():
		print("PASS couch-town night_smoke")
		get_tree().quit(0)
	else:
		print("FAILED couch-town night_smoke:")
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
