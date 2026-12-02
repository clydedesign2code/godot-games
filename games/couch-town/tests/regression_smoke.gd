extends Node

## 2026-11-30 report regressions: real ritual/catch/attack/burial interactions,
## maximum burial capacity, full coffin timeout and fresh-mode isolation.
var failures: Array[String] = []


func _ready() -> void:
	process_physics_priority = 100
	call_deferred("run")


func run() -> void:
	await check_night_wards()
	await check_grave_capacity()
	await check_room_seal()
	if failures.is_empty():
		print("PASS couch-town regression_smoke")
	else:
		print("FAILED couch-town regression_smoke: ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)


func check_night_wards() -> void:
	var night: Node = load("res://src/modes/NightRounds.tscn").instantiate()
	add_child(night)
	await frames(5)
	var level: StreetCafe = night.level
	quiet_brains()
	for other in level.players():
		other._infected_left = -1.0
		other.set_away(true)
	level.set_p2_ai(false)
	var hero := level.player(1)
	var enemy := level.player(2)
	hero.set_away(false)
	enemy.set_form(Player.Form.JIANGSHI)
	enemy.set_away(true)
	hero.global_position = Vector2(960, 174)
	level.camera.snap_now()
	await frames(3)
	await tap(&"p1_interact")
	await frames(70)
	expect(hero.form == Player.Form.TAOIST and night.wards_left(hero) == 3, "Actual incense interaction starts a three-hit night ward")
	hero.infect_time = Vector2(30, 30)
	await catch_hero(level, hero, enemy)
	expect(night.wards_left(hero) == 2 and hero.form == Player.Form.TAOIST and not hero.is_infected(), "First actual jiangshi catch consumes one ward without infection")
	# Switching away and back through the real incense action cannot refill it.
	enemy.set_away(true)
	hero.global_position = Vector2(960, 174)
	level.camera.snap_now()
	await frames(3)
	await tap(&"p1_interact")
	await frames(70)
	expect(hero.form == Player.Form.HUMAN, "Incense can still relinquish the Taoist identity")
	await tap(&"p1_interact")
	await frames(70)
	expect(hero.form == Player.Form.TAOIST and night.wards_left(hero) == 2, "Returning to Taoist does not refill ward charges")
	await catch_hero(level, hero, enemy)
	expect(night.wards_left(hero) == 1 and not hero.is_infected(), "Second catch consumes the second ward")
	await catch_hero(level, hero, enemy)
	expect(night.wards_left(hero) == 0 and hero.form == Player.Form.HUMAN and hero.is_infected(), "Third catch breaks protection and infects the former Taoist")
	enemy.set_away(true)
	hero.global_position = Vector2(960, 174)
	level.camera.snap_now()
	await frames(3)
	await tap(&"p1_interact")
	await frames(70)
	expect(hero.form == Player.Form.HUMAN and hero.is_infected() and night.wards_left(hero) == 0, "Repeating incense cannot cleanse infection or restore an exhausted ward")
	# All remaining clean people are made infected: the formerly immortal role
	# can now participate in the ordinary zombie victory path.
	for other in level.players():
		if other.is_person() and not other.is_infected():
			other.infect()
	await frames(3)
	expect(night.state == "over" and night.result == "fell", "The zombie victory remains reachable after a Taoist has joined")
	night.queue_free()
	await frames(5)


func catch_hero(level: StreetCafe, hero: Player, enemy: Player) -> void:
	hero.global_position = Vector2(500, 190)
	hero.velocity = Vector2.ZERO
	enemy.set_away(false)
	enemy.global_position = Vector2(506, 190)
	enemy.velocity = Vector2.ZERO
	level.camera.snap_now()
	await frames(5)
	enemy.global_position = Vector2(600, 190)
	await frames(110)


func check_grave_capacity() -> void:
	var night: Node = load("res://src/modes/NightRounds.tscn").instantiate()
	add_child(night)
	await frames(5)
	var level: StreetCafe = night.level
	quiet_brains()
	var hero := level.player(1)
	hero._infected_left = -1.0
	hero.set_form(Player.Form.TAOIST)
	expect(night.wards_left(hero) == 3, "A fresh night restores the ward budget")
	var grave := hero.graveyard()
	expect(grave.free_plots() == 4, "Four slots cover the four possible AI coffin occupants")
	for i in [2, 3, 4, 5]:
		var target := level.player(i)
		target.set_away(false)
		target.set_form(Player.Form.JIANGSHI)
		target.global_position = Vector2(800 + i * 30, 190)
		# Setup for capacity probe; burial below goes through actual E input.
		target.die()
	await frames(3)
	for i in [2, 3, 4, 5]:
		var target := level.player(i)
		var coffin := target.coffin
		hero.global_position = coffin.global_position + Vector2(-14, 0)
		hero.velocity = Vector2.ZERO
		level.camera.snap_now()
		await frames(3)
		await tap(&"p1_interact")
		expect(hero.dragging == coffin, "E picks up coffin for P%d" % i)
		coffin.global_position = grave.plot_global(i - 2)
		hero.global_position = coffin.global_position + Vector2(-14, 0)
		hero.facing = Vector2.LEFT
		level.camera.snap_now()
		await frames(3)
		await tap(&"p1_interact")
		expect(target.buried and hero.dragging == null, "E buries coffin %d through a real free plot" % (i - 1))
	await frames(3)
	expect(grave.free_plots() == 0 and night.unburied_coffins() == 0, "All four coffins fit without bypassing the graveyard")
	expect(night.state == "over" and night.result == "sealed", "The all-buried night victory is reachable")
	# A buried friend must not exhaust plots forever. Since 2026-12-01 (Rules.buried_rise) it no longer
	# wakes at home: like everyone buried, it rises from its grave as a person and frees the plot.
	level.brain.active = true
	await frames(int(level.brain.respawn_time * 60) + 30)
	var friend := level.player(2)
	expect(friend.dead, "A buried AI friend does not wake at home early")
	grave._buried_for[0] = grave.rise_time - 0.2
	await frames(30)
	expect(not friend.dead and grave.free_plots() == 1, "AI friend rises from its grave and frees its occupied plot")
	level.brain.active = false
	level.brain.release()
	friend.set_form(Player.Form.JIANGSHI)
	friend.die()
	await frames(3)
	var again := friend.coffin
	hero.global_position = again.global_position + Vector2(-14, 0)
	level.camera.snap_now()
	await frames(3)
	await tap(&"p1_interact")
	var free := grave.any_free_plot(hero.global_position)
	expect(free >= 0 and hero.dragging == again, "A returning AI friend can be picked up for another burial")
	if free >= 0 and hero.dragging == again:
		again.global_position = grave.plot_global(free)
		hero.global_position = again.global_position + Vector2(-14, 0)
		hero.facing = Vector2.LEFT
		level.camera.snap_now()
		await frames(3)
		await tap(&"p1_interact")
		expect(friend.buried and grave.free_plots() == 0, "The vacated plot accepts the repeated occupant")
	night.queue_free()
	await frames(5)


func check_room_seal() -> void:
	var rooms: Node = load("res://src/modes/RoomByRoom.tscn").instantiate()
	add_child(rooms)
	await frames(10)
	quiet_brains()
	var hero: Player = rooms.hero
	var monster: Player = rooms.monsters[0]
	hero.global_position = Vector2(220, 190)
	monster.global_position = Vector2(234, 190)
	hero.facing = Vector2.RIGHT
	rooms.level.camera.snap_now()
	await frames(3)
	await tap(&"p1_interact")
	expect(monster.is_frozen(), "E seals a room monster")
	await tap(&"p1_transform")
	await frames(18)
	expect(monster.hp == 9 and not monster.is_frozen(), "The first real sword strike releases restraint and still deals one hit")
	var before := hero.talismans
	hero.global_position = monster.global_position + Vector2(-14, 0)
	await tap(&"p1_interact")
	expect(not monster.is_frozen() and hero.talismans == before, "Reseal immunity rejects immediate E without consuming a talisman")
	monster.ai_move = Vector2.RIGHT
	var start := monster.global_position
	await frames(30)
	expect(monster.global_position.distance_to(start) > 5.0, "Released monster can actually move during reseal immunity")
	monster.ai_move = Vector2.ZERO
	await frames(105)
	hero.global_position = monster.global_position + Vector2(-14, 0)
	rooms.level.camera.snap_now()
	await frames(3)
	await tap(&"p1_interact")
	expect(monster.is_frozen() and hero.talismans == before - 1, "After immunity expires, E can seal again")
	for hit in range(9):
		hero.global_position = monster.global_position + Vector2(-14, 0)
		hero.facing = Vector2.RIGHT
		await tap(&"p1_transform")
		await frames(18)
	await frames(3)
	expect(monster.dead and monster.hp == 0 and rooms.state == "open", "Exactly ten total sword hits clear the room")
	var coffin := monster.coffin
	expect(coffin != null and coffin.permanent_seal, "Room coffin records a permanent seal")
	await frames(3700)
	expect(monster.dead and rooms.room_monsters_left() == 0 and rooms.state == "open" and not rooms.gate_closed(363.0), "After the full 60-second timeout, the cleared room remains empty and open")
	expect(not coffin.open_by(hero) and monster.dead, "Ordinary opening cannot undo a permanent room seal")
	rooms.queue_free()
	await frames(5)


func quiet_brains() -> void:
	for b in get_tree().get_nodes_in_group("npc_brains"):
		b.active = false
		b.release()


func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func tap(action: StringName) -> void:
	await get_tree().physics_frame
	Input.action_press(action)
	await frames(3)
	Input.action_release(action)
	await frames(2)


func expect(ok: bool, message: String) -> void:
	print("  ok   " if ok else "  FAIL ", message)
	if not ok:
		failures.append(message)
