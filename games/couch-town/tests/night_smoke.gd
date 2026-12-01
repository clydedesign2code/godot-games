extends Node

## 夜晚回合冒煙測試：開場有人被咬、真人玩家也會被感染、變成殭屍的玩家會咬人；
## 三種結局（全部砍倒＝安全、全鎮變殭屍＝淪陷、撐到天亮）。
## 在家睡覺的乾淨的人也算人（不會因為他們剛好在屋裡就判淪陷）；結果出來後要等一下才能按下一晚。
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
	_expect(Rules.mode == Rules.Mode.NIGHT and Rules.players_get_infected, "Night rounds: players can be infected")
	_expect(not Rules.friend_secret_change, "Night rounds: the AI friend does not turn into a monster on its own")
	_expect(night.night_number == 1, "Coming in from the menu starts at night 1")
	_expect(night.state == "intro", "Night opens with an intro banner")
	var zero: Player = night.patient_zero
	_expect(zero != null and zero.ai_controlled and zero.is_infected(), "Someone in town (not you) starts the night already bitten")
	_expect(zero.form == Player.Form.HUMAN, "...and still looks human at first")
	# 夜晚回合沒有「自己變身」（用戶：老是不小心按到變身，結果全鎮淪陷）
	await _press_for(&"p1_transform", 50)
	_expect(p1.form == Player.Form.HUMAN and not p1.is_transforming(), "Night rounds: holding the change key does not turn you into a monster")
	_expect(not String(night.controls_lines()[0]).contains("CHANGE"), "The night controls bar has no CHANGE key")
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
	# 你被咬了，其他乾淨的人都在屋裡：還沒輸（之前在家的人不算人，這一刻就直接判淪陷）
	await _frames(3)
	_expect(night.state != "over", "Bitten while clean people are indoors: the night goes on (%s)" % night.result)
	_expect(night.counts()[2] >= 1, "People asleep at home still count as clean people (%d)" % night.counts()[2])
	_expect(await _until(func() -> bool: return p1.form == Player.Form.JIANGSHI, 200), "You turn into a jiangshi")
	await _until(func() -> bool: return not p1.is_transforming(), 60)
	await _press_for(&"p1_transform", 50)
	await _frames(40)
	_expect(p1.form == Player.Form.JIANGSHI, "...and you can't press the change key to turn back")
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
	# ── 結局：淪陷（沒有人還是乾淨的）：剩下乾淨的人全部被咬，這晚就結束 ──
	_expect(night.state != "over", "Still someone clean: not over yet")
	for p in level.players():
		if p.form == Player.Form.HUMAN and not p.is_infected():
			p.infect_time = Vector2(60, 60)
			p.infect()
	await _frames(3)
	_expect(night.state == "over" and night.result == "fell", "Nobody clean left: the town fell (%s)" % night.result)
	_expect(night.result_line.contains("LAST CLEAN PERSON"), "The result says why it ended (%s)" % night.result_line)
	_expect(not night.can_continue(), "The result stays up for a moment: a key you were already pressing can't skip it")
	await _frames(int(night.RESULT_LOCK * 60.0) + 10)
	_expect(night.can_continue(), "...then E / Enter starts the next night")
	# ── 結局：全部砍倒 ──
	night.state = "night"
	night.result = ""
	for p in level.players():
		if p.form == Player.Form.JIANGSHI and not p.away:
			p.die()
	# 被咬還沒發作的人也要處理掉，才算全部清乾淨；留一位、讓他以乾淨的人回到街上
	var clean: Player = null
	for p in level.players():
		if p != p1 and p.form == Player.Form.HUMAN and not p.dead:
			if clean == null and p != zero and p != t3:
				clean = p
			p.die()
	clean.revive(Vector2(700, 190))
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
	# 前段擊倒真人後會安排四秒的返家計時；驗證它完成再退出，避免把
	# 尚未完成的 SceneTreeTimer 當成資源洩漏，也覆蓋真正返場結果。
	_expect(await _until(func() -> bool: return not p1.dead, 300), "The defeated human-controlled jiangshi completes its return-home respawn")
	_expect(p1.form == Player.Form.HUMAN, "Returning home restores the player's human form")
	_finish()


func _press_for(action: StringName, frames: int) -> void:
	await get_tree().physics_frame
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)
	await _frames(3)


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
	if _failures.is_empty():
		print("PASS couch-town night_smoke")
		get_tree().quit(0)
	else:
		print("FAILED couch-town night_smoke:")
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
