extends Node

## 房間模式冒煙測試：英雄是道士、三條命；柵欄擋路；清空房間開門、進下一間鎖鏡頭、背後關門；
## 被 AI 殭屍咬到、咬痕發作才扣命；雙人時 P2 殭屍咬到英雄、咬痕發作就換邊（咬痕、怨氣、選怪物見 RoomBiteSmoke）；最後一間清空走到香爐前過關。
## 執行：Godot --headless --path games/couch-town --fixed-fps 60 res://tests/RoomSmoke.tscn

@onready var rooms: Node = $RoomByRoom

var _failures: Array[String] = []
var level: StreetCafe
var hero: Player


func _ready() -> void:
	process_physics_priority = 100
	call_deferred("_run")


func _run() -> void:
	level = rooms.level
	await _frames(10)
	hero = rooms.hero
	_expect(hero.form == Player.Form.TAOIST and hero.talismans == Player.TALISMANS, "You start as the Taoist hero with talismans")
	_expect(Rules.mode == Rules.Mode.ROOMS and not Rules.change_key, "Room mode: nobody can change form with the change key")
	_expect(rooms.lives == 3 and rooms.room == 0, "Three lives, room 1")
	_expect(rooms.room_monsters_left() == 1, "Room 1 has one jiangshi")
	_expect(rooms.gate_closed(363.0) and rooms.gate_closed(726.0), "Barricades block the way east")
	_expect(level.camera.bounds == rooms.ROOMS[0], "Camera is locked to room 1")
	# 柵欄擋得住
	var m: Player = rooms.monsters[0]
	m.set_physics_process(false)
	_teleport(hero, Vector2(330, 190))
	await _hold(Vector2.RIGHT, 90)
	_expect(hero.global_position.x < 363.0, "The barricade stops you (x=%.0f)" % hero.global_position.x)
	# 貼符＋砍十刀
	m.set_physics_process(true)
	m.global_position = hero.global_position + Vector2(10, 0)
	hero.facing = Vector2.RIGHT
	await _frames(2)
	await _tap("p1_interact")
	_expect(m.is_frozen(), "Talisman freezes the room's jiangshi")
	for _k in range(10):
		await _tap("p1_transform")
		await _frames(18)
	_expect(m.dead, "Ten sword hits cut it down")
	await _frames(40)
	_expect(rooms.state == "open" and not rooms.gate_closed(363.0), "Room cleared: the barricade opens")
	# 走進第二間
	await _hold(Vector2.RIGHT, 70)
	_expect(rooms.room == 1, "Walking east enters room 2")
	_expect(rooms.gate_closed(363.0), "The barricade closes behind you")
	_expect(level.camera.bounds == rooms.ROOMS[1], "Camera locks onto room 2")
	_expect(rooms.room_monsters_left() == 2, "Room 2 has two jiangshi")
	# 被 AI 殭屍抓到扣命
	var m2: Player = rooms.monsters.filter(func(x: Player) -> bool: return not x.dead)[0]
	m2.global_position = hero.global_position + Vector2(30, 0)
	_expect(await _until(func() -> bool: return rooms.lives == 2, 900), "A jiangshi bite you don't cure costs a life")
	# 雙人：P2 殭屍碰到英雄就換邊
	rooms.set_two_player(true)
	var p2 := level.player(2)
	_expect(not p2.ai_controlled and p2.form == Player.Form.JIANGSHI, "F2: P2 joins as a jiangshi")
	for x in rooms.monsters:
		(x as Player).set_physics_process(false)
	await _frames(200)
	# AI 殭屍在咬痕發作的 6 秒裡保持不動：不然它可能先咬到英雄，那一口算 AI 的（扣命、不換邊）
	p2.global_position = hero.global_position + Vector2(6, 0)
	_expect(await _until(func() -> bool: return rooms.swaps == 1, 600) and rooms.hero == p2, "P2 bites the hero and the bite takes hold: roles swap")
	for x in rooms.monsters:
		(x as Player).set_physics_process(true)
	_expect(p2.form == Player.Form.TAOIST and level.player(1).form == Player.Form.JIANGSHI, "P2 is now the Taoist, P1 the jiangshi")
	rooms.set_two_player(false)
	hero = rooms.hero
	_expect(hero == level.player(1) and hero.form == Player.Form.TAOIST, "Back to solo: P1 is the hero again")
	# 快轉：清掉第二、三間
	for x in rooms.monsters:
		if not (x as Player).dead:
			(x as Player).die()
	await _frames(10)
	_teleport(hero, Vector2(770, 190))
	await _frames(10)
	_expect(rooms.room == 2 and rooms.room_monsters_left() == 3, "Room 3 has three jiangshi")
	for x in rooms.monsters:
		if not (x as Player).dead:
			(x as Player).die()
	await _frames(10)
	_expect(rooms.state == "temple", "Last room cleared: go to the temple")
	_teleport(hero, Vector2(960, 174))
	await _frames(5)
	_expect(rooms.state == "win", "Reaching the temple incense wins")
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
		print("PASS couch-town room_smoke")
		get_tree().quit(0)
	else:
		print("FAILED couch-town room_smoke:")
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
