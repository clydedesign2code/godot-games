extends Node

## 一間一間：參考 Crawl、改成我們自己的三條規則（2026-12-01）。
##   咬痕：英雄被咬 6 秒後才發作；對自己貼符（用掉一張）就沒事；沒符就只能等著發作。
##   怨氣：砍倒殭屍 +1、殭屍跳得更快；咬痕發作 -2。
##   選怪物：P2 殭屍等著回來時可以花 3 點怨氣改當狼人；狼人一劍打回殭屍、12 秒後也會變回去。
## 執行：Godot --headless --path games/couch-town --fixed-fps 60 res://tests/RoomBiteSmoke.tscn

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
	var m: Player = rooms.monsters[0]
	m.set_physics_process(false)   # 先讓房間裡的殭屍不要亂跑
	_teleport(hero, Vector2(120, 190))
	await _frames(3)

	# ── 咬痕：對自己貼符就沒事 ──
	_bite_hero(m)
	_expect(hero.is_bitten() and rooms.lives == 3, "A bite does not cost a life right away")
	m.global_position = hero.global_position + Vector2(12, 0)   # 咬你的殭屍就在旁邊
	await _until(func() -> bool: return not hero.is_stunned(), 120)
	await _frames(2)
	_expect(_has_prompt("TALISMAN ON YOURSELF") and not _has_prompt("SEAL IT"),
		"Bitten next to a jiangshi, E means 'talisman on yourself', not 'seal it'")
	var before := hero.talismans
	await _tap(&"p1_interact")
	_expect(not hero.is_bitten() and hero.talismans == before - 1 and not m.is_frozen(),
		"Pressing E cures the bite and uses one talisman")
	await _frames(int(Player.BITE_TURN * 60) + 30)
	_expect(rooms.lives == 3, "...and no life is lost")

	# ── 咬痕：不理它就扣命，怨氣 -2 ──
	rooms.rage = 3
	_bite_hero(m)
	_expect(await _until(func() -> bool: return rooms.lives == 2, int(Player.BITE_TURN * 60) + 90),
		"An uncured bite takes hold after %ds and costs a life" % int(Player.BITE_TURN))
	_expect(rooms.rage == 1, "...and the jiangshi lose 2 rage (%d)" % rooms.rage)
	_expect(hero.form == Player.Form.TAOIST and hero.sick == 0.0, "...and the hero is still a healthy Taoist")

	# ── 咬痕：沒有符了就只能等 ──
	hero.talismans = 0
	_bite_hero(m)
	await _until(func() -> bool: return not hero.is_stunned(), 120)
	await _frames(2)
	_expect(_has_prompt("NO TALISMANS") and not _has_prompt("TALISMAN ON YOURSELF"), "No talismans left: the hero is told the bite can't be cured")
	await _until(func() -> bool: return rooms.lives == 1, int(Player.BITE_TURN * 60) + 90)
	hero.talismans = Player.TALISMANS
	rooms.lives = 3

	# ── 怨氣：砍倒殭屍 → 怨氣 +1，其他殭屍跳得更快 ──
	m.set_physics_process(true)
	rooms.rage = 0
	rooms._apply_rage()
	var base := m.hop_speed
	m.die()
	await _frames(20)
	_expect(rooms.rage == 1, "Cutting down a jiangshi gives the jiangshi 1 rage")
	await _hold(Vector2.RIGHT, 1)
	_teleport(hero, Vector2(420, 190))
	await _frames(10)
	_expect(rooms.room == 1, "(setup) into room 2")
	var m2: Player = rooms.monsters.filter(func(x: Player) -> bool: return not x.dead)[0]
	_expect(m2.hop_speed > base * 1.05, "With rage, new jiangshi hop faster (%.0f vs %.0f)" % [m2.hop_speed, base])
	_expect(hero.hop_speed == base, "...but the hero is not sped up")
	rooms.rage = 20
	rooms._apply_rage()
	_expect(is_equal_approx(m2.hop_speed, base * (1.0 + rooms.MAX_RAGE_BOOST)), "Rage speed has a cap")
	for x in rooms.monsters:
		(x as Player).set_physics_process(false)

	# ── 選怪物：P2 被砍倒後花 3 點怨氣當狼人 ──
	rooms.set_two_player(true)
	var p2 := level.player(2)
	await _frames(5)
	rooms.rage = 1
	p2.die()
	await _frames(3)
	_expect(rooms.ghost_waiting(), "(setup) P2 waits to come back")
	await _tap(&"p2_right")
	_expect(rooms.ghost_pick == Player.Form.JIANGSHI, "Without 3 rage P2 can't pick the werewolf")
	rooms.rage = 4
	await _tap(&"p2_right")
	_expect(rooms.ghost_pick == Player.Form.WEREWOLF, "With 3 rage P2 can pick the werewolf")
	_expect(await _until(func() -> bool: return not p2.dead, 300), "(setup) P2 comes back")
	_expect(p2.form == Player.Form.WEREWOLF and rooms.rage == 1, "P2 comes back as a werewolf and spends 3 rage")
	# 狼人咬英雄：也是咬痕
	_teleport(hero, Vector2(450, 190))
	p2.global_position = hero.global_position + Vector2(6, 0)
	_expect(await _until(func() -> bool: return hero.is_bitten(), 30), "A werewolf P2 bites the hero too")
	hero.cure_bite()
	await _until(func() -> bool: return not hero.is_stunned(), 120)
	# 一劍打回殭屍
	p2.global_position = hero.global_position + Vector2(10, 0)
	p2.set_physics_process(false)
	hero.facing = Vector2.RIGHT
	await _frames(2)
	await _tap(&"p1_transform")
	await _frames(20)
	_expect(p2.form == Player.Form.JIANGSHI and not p2.dead, "One sword hit turns the werewolf back into a jiangshi")
	p2.set_physics_process(true)
	# 狼人時間到也會變回殭屍
	p2.set_form(Player.Form.WEREWOLF)
	rooms._wolf_left = 0.5
	p2.global_position = hero.global_position + Vector2(120, 0)
	await _frames(45)
	_expect(p2.form == Player.Form.JIANGSHI, "The werewolf fades back into a jiangshi after its time")

	# ── 狼人規則只在一間一間 ──
	Rules.use(Rules.Mode.FREE_TOWN)
	_expect(not Rules.sword_breaks_wolf, "In Free Town the sword still doesn't touch werewolves")
	Rules.use(Rules.Mode.ROOMS)
	_finish()


## 讓殭屍「咬」英雄一下（跟 AI 抓到人走同一條路：stun → caught 訊號 → 模式開始咬痕）。
func _bite_hero(by: Player) -> void:
	hero.stun(by.global_position, by)


func _has_prompt(text: String) -> bool:
	for pr in hero.prompts():
		if String(pr[1]).contains(text):
			return true
	return false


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
		print("PASS couch-town room_bite_smoke")
		get_tree().quit(0)
	else:
		print("FAILED couch-town room_bite_smoke:")
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
