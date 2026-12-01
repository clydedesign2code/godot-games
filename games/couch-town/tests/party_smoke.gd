extends Node

## Input-driven integration, with explicit positioning only for focused combat/ownership cases.
## Three coffin routes use original prop positions and real movement, pickup and delivery.
var failures: Array[String] = []
var checks := 0
var game: GhostParty

const USE_KEYS: Array[Key] = [KEY_E, KEY_ENTER, KEY_O, KEY_KP_1]
const HIT_KEYS: Array[Key] = [KEY_Q, KEY_SLASH, KEY_U, KEY_KP_7]


func _ready() -> void:
	call_deferred("run")


func frames(n: int = 3) -> void:
	for i in range(n):
		await get_tree().physics_frame


func expect(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("  ok ", message)
	else:
		failures.append(message)
		push_error("PARTY FAIL: " + message)


func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func tap(code: Key) -> void:
	key(code, true)
	await frames(3)
	key(code, false)
	await frames(3)


func direction(slot: int, dir: Vector2) -> void:
	for data: Array in [["left", -dir.x], ["right", dir.x], ["up", -dir.y], ["down", dir.y]]:
		var name := PlayerControls.action(slot, data[0])
		var strength: float = maxf(0.0, data[1])
		if strength > 0.05:
			Input.action_press(name, strength)
		elif Input.is_action_pressed(name):
			Input.action_release(name)


func place(pawn: PartyPawn, pos: Vector2) -> void:
	direction(pawn.slot, Vector2.ZERO)
	pawn.position = pos
	pawn.velocity = Vector2.ZERO
	pawn.push_velocity = Vector2.ZERO
	pawn.force_update_transform()


func wait_for(test: Callable, max_frames: int) -> bool:
	for i in range(max_frames):
		if test.call():
			return true
		await frames(1)
	return test.call()


func walk_to(pawn: PartyPawn, target: Vector2, limit: int = 1200) -> bool:
	for i in range(limit):
		if game.state != "play":
			break
		var offset := target - pawn.position
		if offset.length() < 1.8:
			direction(pawn.slot, Vector2.ZERO)
			await frames(3)
			return true
		direction(pawn.slot, offset.normalized())
		await frames(1)
	direction(pawn.slot, Vector2.ZERO)
	if game.state == "result" and game.delivered_count >= 3:
		return true # Delivery can finish the round before the carrier reaches the final waypoint.
	print("ROUTE STOP slot=", pawn.slot, " at=", pawn.position, " target=", target, " state=", game.state)
	return false


func enter_play() -> void:
	expect(await wait_for(func() -> bool: return game.state == "play", 200), "Countdown reaches play")
	await frames(90) # Let normal spawn protection expire before input probes.


func next_round() -> void:
	await frames(80)
	await tap(KEY_F5)
	await enter_play()


func deliver_all() -> void:
	var human: PartyPawn = null
	for pawn in game.players:
		if pawn.faction == 0 and human == null:
			human = pawn
		else:
			# Isolate transport from enemy attacks; no props or carrier are teleported.
			place(pawn, Vector2(20, 133 + pawn.slot * 4))
	# First approach is from the original spawn, then a continuous route across the courtyard.
	expect(await walk_to(human, Vector2(48, 88)), "Walk from spawn to first coffin")
	await tap(USE_KEYS[human.slot - 1])
	expect(game.carried_by(human) == game.props[0], "Actual USE picks up first coffin")
	expect(await walk_to(human, Vector2(48, 110)), "Carry first coffin down to open route")
	expect(await walk_to(human, Vector2(292, 110)), "Carry first coffin across props to shrine")
	expect(game.delivered_count == 1, "First coffin enters shrine through actual carrying")
	# Return along the same open lane. Other original props remain as collision obstacles.
	for data: Array in [[Vector2(110, 110), 1], [Vector2(171, 110), 2]]:
		expect(await walk_to(human, data[0]), "Return to coffin %d without teleporting" % (int(data[1]) + 1))
		await tap(USE_KEYS[human.slot - 1])
		expect(game.carried_by(human) == game.props[data[1]], "USE picks up intended remaining coffin")
		# The last delivery ends play just before the carrier reaches the waypoint.
		await walk_to(human, Vector2(292, 110))
		expect(game.delivered_count == int(data[1]) + 1, "Coffin %d reaches shrine" % (int(data[1]) + 1))
	expect(game.state == "result" and game.round_winner == 0, "Three carried coffins award the human round")
	for prop in game.props:
		expect(prop.carrier == null and prop.possessor == null, "Round result clears prop ownership")


func run() -> void:
	game = load("res://src/modes/GhostParty.tscn").instantiate() as GhostParty
	add_child(game)
	await frames(25)
	for code in USE_KEYS:
		await tap(code)
	expect(game.ready_slots == [true, true, true, true], "Four real join keys ready all four seats")
	await tap(KEY_F5)
	expect(game.players.size() == 4 and not game.bots.has(true), "Four ready humans start with no AI substitution")
	await enter_play()
	await tap(KEY_F1)
	var help_time := game.time_left
	await frames(60)
	expect(game.help_open and is_equal_approx(game.time_left, help_time), "Help modal pauses the live round")
	await tap(KEY_F1)
	await frames(20)
	expect(not game.help_open and game.time_left < help_time, "Closing help resumes the round")

	# Independent action axes, then simultaneous movement for all four slots.
	var starts := [Vector2(45, 110), Vector2(90, 110), Vector2(190, 110), Vector2(230, 110)]
	for i in range(4):
		place(game.players[i], starts[i])
	await frames(3)
	for index in range(4):
		var before: Array[Vector2] = []
		for pawn in game.players:
			before.append(pawn.position)
		direction(index + 1, Vector2.RIGHT)
		await frames(12)
		direction(index + 1, Vector2.ZERO)
		await frames(3)
		for other in range(4):
			var distance := game.players[other].position.distance_to(before[other])
			expect(distance > 5.0 if other == index else distance < 0.1,
				"P%d move changes only its own pawn (P%d delta %.2f)" % [index + 1, other + 1, distance])
	for i in range(4):
		place(game.players[i], starts[i])
		direction(i + 1, Vector2.RIGHT)
	await frames(12)
	for i in range(4):
		direction(i + 1, Vector2.ZERO)
		expect(game.players[i].position.x > starts[i].x + 5.0, "Four simultaneous inputs move P%d" % (i + 1))
	# Restore carrier to its original spawn for the full route; no intermediate transport teleport.
	place(game.players[0], game._spawn_for(0))
	await deliver_all()
	expect(game.scores == [1, 1, 0, 0], "Human round scores belong to P1 and P2 slots")
	var first_round_prop := game.props[0]
	await next_round()
	expect(game.round_index == 1 and game.players[2].faction == 0 and game.players[0].faction == 1,
		"Second round rotates humans to P3/P4")
	expect(not is_instance_valid(first_round_prop), "Round restart frees previous props")

	# Actual three-hit death; reposition between hits to isolate damage from knockback.
	var victim := game.players[2]
	var zombie := game.players[0]
	place(game.players[1], Vector2(20, 146))
	place(game.players[3], Vector2(20, 153))
	place(victim, Vector2(90, 130))
	await tap(KEY_O)
	expect(game.carried_by(victim) != null, "Human picks up a coffin before being attacked")
	for hit in range(3):
		place(victim, Vector2(100, 110))
		place(zombie, Vector2(80, 110))
		direction(1, Vector2.RIGHT)
		await frames(2)
		direction(1, Vector2.ZERO)
		await tap(KEY_Q)
		expect(victim.hp == 2 - hit, "Zombie attack %d deals one real damage" % (hit + 1))
		if hit == 0:
			expect(game.carried_by(victim) == null and victim.carried_prop == null, "Hit drops carried coffin and clears both links")
		if hit < 2:
			await frames(55)
	expect(victim.is_ghost and victim.ghost_left > 9.5, "Death immediately gives a controllable ten-second spirit")
	var death_frame := Engine.get_physics_frames()

	var crate := game.props[3]
	# Keep other props out of interaction reach: cooldown may correctly let USE select another item.
	for i in range(game.props.size()):
		if game.props[i] != crate:
			game.props[i].position = Vector2(40 + i * 25, 70)
			game.props[i].force_update_transform()
	crate.position = Vector2(150, 110)
	crate.force_update_transform()
	place(victim, Vector2(144, 110))
	place(zombie, Vector2(171, 110))
	await tap(KEY_O)
	expect(crate.possessor == victim and victim.possessed == crate, "Ghost USE establishes mutual possession")
	# Stage a second ghost only to test simultaneous ownership contention.
	var contender := game.players[3]
	contender.become_ghost()
	place(contender, Vector2(144, 110))
	await tap(KEY_KP_1)
	expect(crate.possessor == victim and contender.possessed == null, "Second ghost cannot steal occupied prop")
	direction(3, Vector2.RIGHT)
	await frames(2)
	direction(3, Vector2.ZERO)
	var hp_before := zombie.hp
	await tap(KEY_U)
	expect(crate.windup > 0.2 and zombie.hp == hp_before, "Shove telegraph leaves a reaction window before damage")
	await frames(32)
	expect(zombie.hp == hp_before - 1 and zombie.position.x > 171, "Ghost shove damages and displaces an opponent")
	expect(crate.possessor == null and victim.possessed == null and crate.cooldown > 2.0,
		"Shove releases ownership and applies shared cooldown")
	place(victim, crate.position + Vector2(-5, 0))
	await tap(KEY_O)
	expect(crate.possessor == null, "Cooldown blocks immediate reuse")
	await frames(185)
	place(victim, crate.position + Vector2(-5, 0))
	await tap(KEY_O)
	expect(crate.possessor == victim, "Ghost can re-enter once shared cooldown ends")
	await tap(KEY_U)
	expect(crate.windup > 0.0, "Ghost begins a second telegraphed shove")
	place(zombie, crate.position - Vector2(20, 0))
	direction(1, Vector2.RIGHT)
	await frames(2)
	direction(1, Vector2.ZERO)
	await tap(KEY_Q)
	expect(crate.possessor == null and victim.possessed == null and crate.cooldown > 2.0,
		"Living attack expels ghost and starts cooldown")
	var after_expel := zombie.hp
	await frames(35)
	expect(crate.windup == 0.0 and zombie.hp == after_expel, "Expulsion cancels pending shove damage")
	expect(await wait_for(func() -> bool: return not victim.is_ghost, 700), "Spirit naturally returns to a living body")
	var ghost_seconds := float(Engine.get_physics_frames() - death_frame) / 60.0
	expect(ghost_seconds >= 9.7 and ghost_seconds <= 10.2, "Real death-to-return duration is ten seconds (%.2f)" % ghost_seconds)
	expect(victim.hp == 3 and victim.possessed == null, "Return restores health without a stale possessed prop")

	# Run the actual remaining clock, then finish while a staged ghost owns a chair.
	expect(await wait_for(func() -> bool: return game.time_left < 0.7, 5500), "Ninety-second round reaches its final second naturally")
	var chair := game.props[4]
	var final_ghost := game.players[1]
	final_ghost.become_ghost()
	place(final_ghost, chair.position + Vector2(-5, 0))
	await tap(KEY_ENTER)
	expect(chair.possessor == final_ghost, "A ghost can still act just before timeout")
	expect(await wait_for(func() -> bool: return game.state == "result", 80), "Timer ends the round")
	expect(game.round_winner == 1 and game.scores == [2, 2, 0, 0], "Timeout awards only current zombie slots once")
	expect(chair.possessor == null and final_ghost.possessed == null, "Timeout cleans active possession")
	await frames(90)
	expect(game.scores == [2, 2, 0, 0], "Result frames cannot repeatedly award points")
	await tap(KEY_F5)
	await enter_play()
	expect(game.round_index == 2 and game.players[0].faction == 0 and game.players[2].faction == 0,
		"Third round pairs P1/P3 as humans")
	await deliver_all()
	expect(game.scores == [3, 2, 1, 0], "Third-round points remain bound to contributing slots")
	await next_round()
	expect(game.round_index == 3 and game.players[1].faction == 0 and game.players[3].faction == 0,
		"Fourth round pairs P2/P4 as humans")
	expect(await wait_for(func() -> bool: return game.state == "match_over", 5500), "Fourth timed round reaches final match result")
	expect(game.scores == [4, 2, 2, 0] and game.scores.find(game.scores.max()) == 0,
		"Four-round match identifies the unique highest-scoring player")

	# Fresh match: isolate equal-score settlement with short final timer segments.
	await frames(80)
	await tap(KEY_F5)
	expect(game.state == "lobby", "Final result returns to lobby")
	await tap(KEY_F5)
	for round_no in range(4):
		await enter_play()
		game.time_left = 0.05
		await frames(8)
		if round_no < 3:
			await frames(80)
			await tap(KEY_F5)
	expect(game.state == "match_over" and game.scores == [2, 2, 2, 2], "Balanced team rotation can end in an explicit four-way tie")
	await frames(80)
	await tap(KEY_F5)
	await tap(KEY_F5)

	# Actual connection signal pauses countdown, then keyboard USE resumes the missing slot.
	for i in range(4):
		PlayerControls.assign_device(i + 1, [3, 7, 11, 15][i])
	Input.joy_connection_changed.emit(11, false)
	var countdown_before := game.countdown
	await frames(60)
	expect(game.state == "paused" and is_equal_approx(game.countdown, countdown_before), "Pad disconnect freezes countdown")
	expect(game.time_left == GhostParty.ROUND_SECONDS, "Paused countdown does not consume round time")
	await tap(KEY_O)
	expect(game.state == "countdown" and not game.bots[2], "Missing player's keyboard USE resumes without AI replacement")
	Input.joy_connection_changed.emit(11, true)
	await enter_play()
	game.players[0].become_ghost()
	await frames(15)
	Input.joy_connection_changed.emit(15, false)
	var time_before := game.time_left
	var ghost_before := game.players[0].ghost_left
	await frames(90)
	expect(game.state == "paused" and is_equal_approx(game.time_left, time_before), "Disconnect during play freezes round timer")
	expect(is_equal_approx(game.players[0].ghost_left, ghost_before), "Disconnect pause also freezes ghost return timer")
	await tap(KEY_F5)
	expect(game.state == "play" and game.bots == [false, false, false, true], "F5 explicitly replaces only disconnected seat with AI")
	for slot in range(1, 5):
		direction(slot, Vector2.ZERO)
	game.queue_free()
	await frames(5)
	PlayerControls.reset_devices()
	print("%s couch-town party_smoke (%d checks)" % ["PASS" if failures.is_empty() else "FAILED", checks])
	get_tree().quit(0 if failures.is_empty() else 1)
