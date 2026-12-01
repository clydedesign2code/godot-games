class_name GhostParty
extends Node2D

## Independent four-seat slice. Slot identity and scores never move with a body.
## A round alternates two carriers vs two jiangshi; death gives ten seconds of possession.
const PAWN_SCRIPT = preload("res://src/party/PartyPawn.gd")
const PROP_SCRIPT = preload("res://src/party/PartyProp.gd")
const TEAMS := [[0, 0, 1, 1], [1, 1, 0, 0], [0, 1, 0, 1], [1, 0, 1, 0]]
const BOUNDS := Rect2(12, 67, 296, 87)
const ALTAR := Rect2(267, 79, 32, 65)
const ROUND_SECONDS := 90.0
const KEYS := ["WASD E/Q", "ARROWS ENTER /", "IJKL O/U", "NUM8456 1/7"]

var state := "lobby"
var ready_slots: Array[bool] = [false, false, false, false]
var bots: Array[bool] = [false, false, false, false]
var scores: Array[int] = [0, 0, 0, 0]
var players: Array[PartyPawn] = []
var props: Array[PartyProp] = []
var round_index := 0
var time_left := ROUND_SECONDS
var delivered_count := 0
var round_winner := -1
var countdown := 0.0
var result_time := 0.0
var mixed_inputs := false
var disconnected_slots: Array[int] = []
var _resume_state := "play"
var _world: Node2D
var _hud: Node2D
var _message := ""
var _message_time := 0.0
var _clock := 0.0
var _input_lock := 0.25
var help_open := false


func _ready() -> void:
	_world = Node2D.new()
	_world.y_sort_enabled = true
	add_child(_world)
	_hud = Node2D.new()
	_hud.z_index = 100
	_hud.draw.connect(_draw_hud)
	add_child(_hud)
	_build_walls()
	PlayerControls.reset_devices()
	PlayerControls.slot_disconnected.connect(_on_disconnected)
	queue_redraw()


func _build_walls() -> void:
	for rect: Rect2 in [Rect2(0, 57, 320, 5), Rect2(0, 158, 320, 5), Rect2(2, 58, 5, 105), Rect2(313, 58, 5, 105)]:
		var wall := StaticBody2D.new()
		wall.collision_layer = 2
		wall.collision_mask = 0
		wall.position = rect.get_center()
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		shape.shape = box
		wall.add_child(shape)
		add_child(wall)


func start_match() -> void:
	if state != "lobby":
		return
	_world.visible = true
	for i in range(4):
		bots[i] = not ready_slots[i]
	scores = [0, 0, 0, 0]
	round_index = 0
	start_round()


func start_round() -> void:
	# Release both sides of every ownership link before freeing a round.
	for prop in props:
		prop.release_possession()
		prop.drop_carrier()
		prop.free()
	for pawn in players:
		pawn.free()
	props.clear()
	players.clear()
	disconnected_slots.clear()
	time_left = ROUND_SECONDS
	delivered_count = 0
	round_winner = -1
	result_time = 0.0
	for i in range(4):
		var pawn: PartyPawn = PAWN_SCRIPT.new()
		pawn.slot = i + 1
		_world.add_child(pawn)
		players.append(pawn)
		pawn.reset_at(_spawn_for(i), TEAMS[round_index][i])
	for data: Array in [["coffin", Vector2(67, 88)], ["coffin", Vector2(110, 130)], ["coffin", Vector2(171, 94)],
		["crate", Vector2(167, 137)], ["chair", Vector2(211, 75)], ["chair", Vector2(45, 135)]]:
		var prop: PartyProp = PROP_SCRIPT.new()
		prop.kind = data[0]
		prop.position = data[1]
		_world.add_child(prop)
		prop.shoved.connect(_on_shoved)
		props.append(prop)
	state = "countdown"
	countdown = 2.5
	_message = ""
	_input_lock = 0.25
	queue_redraw()


func _spawn_for(i: int) -> Vector2:
	var team: int = TEAMS[round_index][i]
	var ordinal := 0
	for j in range(i):
		if TEAMS[round_index][j] == team:
			ordinal += 1
	return Vector2(28 if team == 0 else 236, 88 + ordinal * 48)


func _physics_process(delta: float) -> void:
	_clock += delta
	_input_lock = maxf(0.0, _input_lock - delta)
	if help_open:
		_hud.queue_redraw()
		return
	_message_time = maxf(0.0, _message_time - delta)
	if state == "lobby":
		if _input_lock <= 0.0:
			for i in range(4):
				if Input.is_action_just_pressed(PlayerControls.action(i + 1, "interact")):
					ready_slots[i] = not ready_slots[i]
	elif state == "countdown":
		countdown -= delta
		if countdown <= 0.0:
			state = "play"
			_input_lock = 0.15
	elif state == "paused":
		for i in disconnected_slots.duplicate():
			if Input.is_action_just_pressed(PlayerControls.action(i, "interact")):
				disconnected_slots.erase(i)
		if disconnected_slots.is_empty():
			state = _resume_state
			_input_lock = 0.2
	elif state == "play":
		_tick_play(delta)
	else:
		result_time += delta
	_hud.queue_redraw()
	queue_redraw()


func _tick_play(delta: float) -> void:
	time_left = maxf(0.0, time_left - delta)
	for pawn in players:
		var i := pawn.slot - 1
		var command := _bot_command(pawn) if bots[i] else _human_command(pawn)
		var direction: Vector2 = command[0]
		if carried_by(pawn) != null:
			direction *= 0.68
		pawn.tick(delta, direction)
		_clamp_body(pawn)
		if pawn.is_ghost and pawn.ghost_left <= 0.0:
			_release_pawn(pawn)
			pawn.reset_at(_spawn_for(i), TEAMS[round_index][i])
			_notice("P%d RETURNS" % pawn.slot)
			continue
		if _input_lock <= 0.0:
			if command[1]:
				interact(pawn)
			if command[2]:
				attack(pawn)
	for prop in props:
		if prop.carrier != null:
			var carrier := prop.carrier as PartyPawn
			if not is_instance_valid(carrier) or carrier.is_ghost:
				prop.drop_carrier()
			else:
				var target := carrier.position - carrier.facing * 15.0
				prop.move_and_collide((target - prop.position).limit_length(80.0 * delta))
				if prop.position.distance_to(carrier.position) > 31.0:
					prop.drop_carrier()
		prop.tick(delta)
		_clamp_body(prop)
		if prop.possessor != null:
			prop.possessor.position = prop.position + Vector2(0, -5)
		if prop.kind == "coffin" and not prop.delivered and prop.carrier != null and ALTAR.has_point(prop.position):
			_deliver(prop)
	if delivered_count >= 3:
		finish_round(0)
	elif time_left <= 0.0:
		finish_round(1)


func _human_command(pawn: PartyPawn) -> Array:
	var n := pawn.slot
	return [Input.get_vector(PlayerControls.action(n, "left"), PlayerControls.action(n, "right"),
		PlayerControls.action(n, "up"), PlayerControls.action(n, "down")),
		Input.is_action_just_pressed(PlayerControls.action(n, "interact")),
		Input.is_action_just_pressed(PlayerControls.action(n, "transform"))]


func _bot_command(pawn: PartyPawn) -> Array:
	var target := pawn.position
	var use := false
	var hit := false
	var enemy := _nearest_enemy(pawn)
	if pawn.is_ghost:
		if pawn.possessed != null:
			target = enemy.position if enemy != null else ALTAR.get_center()
			hit = true
		else:
			var prop := _nearest_prop(pawn, true)
			if prop != null:
				target = prop.position
				use = target.distance_to(pawn.position) < 24.0
	elif pawn.faction == 0:
		if carried_by(pawn) != null:
			target = Vector2(292, 114)
		else:
			var prop := _nearest_prop(pawn, false)
			if prop != null:
				target = prop.position
				use = target.distance_to(pawn.position) < 22.0
		if enemy != null and pawn.position.distance_to(enemy.position) < 23.0:
			target = enemy.position
			hit = true
	elif enemy != null:
		target = enemy.position
		hit = target.distance_to(pawn.position) < 23.0
	var direction := (target - pawn.position).normalized() if target.distance_to(pawn.position) > 3.0 else Vector2.ZERO
	return [direction, use, hit]


func carried_by(pawn: PartyPawn) -> PartyProp:
	for prop in props:
		if prop.carrier == pawn:
			return prop
	return null


func _nearest_prop(pawn: PartyPawn, for_ghost: bool) -> PartyProp:
	var closest: PartyProp = null
	var distance := INF
	for prop in props:
		if prop.delivered or prop.carrier != null or prop.possessor != null:
			continue
		if for_ghost and prop.cooldown > 0.0:
			continue
		if not for_ghost and prop.kind != "coffin":
			continue
		var d := pawn.position.distance_to(prop.position)
		if d < distance:
			distance = d
			closest = prop
	return closest


func _nearest_enemy(pawn: PartyPawn) -> PartyPawn:
	var closest: PartyPawn = null
	var distance := INF
	for other in players:
		if other == pawn or other.is_ghost or other.faction == pawn.faction:
			continue
		var d := pawn.position.distance_to(other.position)
		if d < distance:
			distance = d
			closest = other
	return closest


func interact(pawn: PartyPawn) -> void:
	if state != "play":
		return
	if pawn.is_ghost:
		if pawn.possessed != null:
			pawn.possessed.release_possession()
			return
		var prop := _nearest_prop(pawn, true)
		if prop != null and pawn.position.distance_to(prop.position) <= 24.0:
			if prop.begin_possession(pawn):
				_notice("P%d POSSESSED! AIM + ATTACK TO SHOVE" % pawn.slot)
		return
	if pawn.faction != 0:
		return
	var carried := carried_by(pawn)
	if carried != null:
		carried.drop_carrier()
		return
	var prop := _nearest_prop(pawn, false)
	if prop != null and pawn.position.distance_to(prop.position) <= 23.0:
		prop.carrier = pawn
		# PartyProp owns the carrier collision exception and its release lifecycle.


func attack(pawn: PartyPawn) -> void:
	if state != "play" or pawn.action_cooldown > 0.0:
		return
	if pawn.is_ghost:
		if pawn.possessed != null:
			pawn.possessed.start_shove(pawn.facing)
		return
	pawn.action_cooldown = 0.42 if pawn.faction == 0 else 0.85
	pawn.attack_flash = 0.18
	var target: PartyPawn = null
	var best := 25.0
	for other in players:
		var offset := other.position - pawn.position
		if other == pawn or other.is_ghost or other.faction == pawn.faction:
			continue
		if offset.length() <= best and offset.normalized().dot(pawn.facing) > 0.1:
			best = offset.length()
			target = other
	if target != null:
		_damage(target, 1, pawn.position)
		return
	# A living player can interrupt a telegraphed possessed prop with the same attack.
	for prop in props:
		var offset := prop.position - pawn.position
		if prop.possessor != null and offset.length() < 26.0 and offset.normalized().dot(pawn.facing) > 0.0:
			prop.release_possession()
			prop.cooldown = 3.0
			_notice("SPIRIT EXPELLED")
			return


func _damage(pawn: PartyPawn, amount: int, origin: Vector2) -> void:
	if pawn.hurt(amount, origin):
		var load := carried_by(pawn)
		if load != null:
			load.drop_carrier()
		if pawn.is_ghost:
			_notice("P%d IS A SPIRIT - USE TO POSSESS" % pawn.slot)


func _on_shoved(prop: PartyProp, direction: Vector2) -> void:
	if state != "play":
		return
	var owner := prop.last_shover as PartyPawn
	for pawn in players:
		var offset := pawn.position - prop.position
		if pawn.is_ghost or offset.length() > 29.0 or offset.normalized().dot(direction) < 0.05:
			continue
		pawn.push_velocity += direction * 80.0
		if owner != null and owner.faction != pawn.faction:
			_damage(pawn, 1, prop.position)
	_notice("HAUNTED SHOVE!")


func _deliver(prop: PartyProp) -> void:
	prop.release_possession()
	prop.drop_carrier()
	prop.delivered = true
	prop.collision_layer = 0
	prop.collision_mask = 0
	prop.push_velocity = Vector2.ZERO
	prop.position = Vector2(283, 87 + delivered_count * 21)
	delivered_count += 1
	_notice("COFFIN SEALED %d/3" % delivered_count)


func _release_pawn(pawn: PartyPawn) -> void:
	if pawn.possessed != null:
		pawn.possessed.release_possession()
	var prop := carried_by(pawn)
	if prop != null:
		prop.drop_carrier()


func _clamp_body(body: Node2D) -> void:
	body.position.x = clampf(body.position.x, BOUNDS.position.x, BOUNDS.end.x)
	body.position.y = clampf(body.position.y, BOUNDS.position.y, BOUNDS.end.y)


func finish_round(winner: int) -> void:
	if state != "play":
		return
	round_winner = winner
	for i in range(4):
		if TEAMS[round_index][i] == winner:
			scores[i] += 1
	for prop in props:
		prop.release_possession()
		prop.drop_carrier()
	state = "result" if round_index < TEAMS.size() - 1 else "match_over"
	result_time = 0.0


func advance() -> void:
	if result_time < 1.2:
		return
	if state == "result":
		round_index += 1
		start_round()
	elif state == "match_over":
		state = "lobby"
		_input_lock = 0.2
		_world.visible = false


func _notice(message: String) -> void:
	_message = message
	_message_time = 2.0


func _on_disconnected(slot: int, _device: int) -> void:
	if state not in ["play", "countdown", "paused"] or bots[slot - 1]:
		return
	if state != "paused":
		_resume_state = state
	state = "paused"
	if slot not in disconnected_slots:
		disconnected_slots.append(slot)


func _unhandled_input(event: InputEvent) -> void:
	var start_pressed := false
	var help_pressed: bool = (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1) \
		or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK)
	if help_pressed and state != "lobby":
		help_open = not help_open
		_input_lock = 0.2
		get_viewport().set_input_as_handled()
		return
	if help_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F4 and state == "lobby":
			mixed_inputs = not mixed_inputs
			PlayerControls.reset_devices([1, 2] if mixed_inputs else [])
			ready_slots = [false, false, false, false]
			_input_lock = 0.2
		start_pressed = event.keycode == KEY_F5
	elif event is InputEventJoypadButton and event.pressed:
		start_pressed = event.button_index == JOY_BUTTON_START
	if not start_pressed:
		return
	get_viewport().set_input_as_handled()
	if state == "lobby":
		start_match()
	elif state == "paused":
		for slot in disconnected_slots:
			bots[slot - 1] = true
		disconnected_slots.clear()
		state = _resume_state
		_input_lock = 0.2
	else:
		advance()


func _draw() -> void:
	# A small temple courtyard using the town's existing palette and pixel vocabulary.
	draw_rect(Rect2(0, 0, 320, 180), Palette.INK)
	draw_rect(Rect2(0, 27, 320, 38), Palette.SAGE_DARK)
	draw_rect(Rect2(8, 36, 178, 27), Palette.CREAM_DARK)
	draw_rect(Rect2(6, 30, 182, 10), Palette.TERRACOTTA_DARK)
	draw_rect(Rect2(9, 30, 176, 6), Palette.TERRACOTTA)
	for x in [22, 74, 126]:
		draw_rect(Rect2(x, 44, 36, 15), Palette.WOOD_DARK)
		draw_rect(Rect2(x + 2, 46, 32, 11), Palette.TEAL_DARK)
		draw_rect(Rect2(x + 17, 46, 2, 11), Palette.WOOD_LIGHT)
	draw_rect(Rect2(229, 33, 78, 31), Palette.VERMILION_DARK)
	draw_rect(Rect2(222, 29, 92, 7), Palette.TILE)
	draw_rect(Rect2(219, 27, 5, 7), Palette.TILE_LIGHT)
	draw_rect(Rect2(312, 27, 5, 7), Palette.TILE_LIGHT)
	for x in [240, 283]:
		PixelArt.ellipse(self, Rect2(x, 40, 7, 10), Palette.LANTERN)
		draw_rect(Rect2(x + 3, 37, 1, 3), Palette.BRONZE)
	draw_rect(Rect2(263, 43, 12, 20), Palette.INK_SOFT)
	draw_rect(Rect2(7, 62, 307, 96), Palette.STONE)
	for y in range(65, 158, 12):
		draw_line(Vector2(7, y), Vector2(313, y), Palette.STONE_DARK)
		for x in range(9 + (y % 24), 314, 25):
			draw_line(Vector2(x, y), Vector2(x, y + 11), Color(Palette.STONE_DARK, 0.45))
	draw_rect(Rect2(8, 65, 305, 3), Palette.SHADOW)
	draw_rect(ALTAR, Palette.JADE_DARK)
	draw_rect(ALTAR.grow(-2), Palette.JADE)
	PixelFont.draw_text(self, Vector2(269, 69), "SEAL", Palette.INK)
	for n in range(3):
		draw_rect(Rect2(274, 81 + n * 21, 19, 16), Color(Palette.PAPER, 0.22))
	draw_rect(Rect2(0, 158, 320, 22), Palette.INK)


func _text(pos: Vector2, text: String, color: Color = Palette.PAPER, size: int = 1) -> void:
	PixelFont.draw_text(_hud, pos, text, color, Palette.INK, size)


func _center(y: float, text: String, color: Color = Palette.PAPER, size: int = 1) -> void:
	_text(Vector2(floorf((320 - PixelFont.text_width_scaled(text, size)) / 2.0), y), text, color, size)


func _draw_hud() -> void:
	if help_open:
		_draw_help()
		return
	if state == "lobby":
		_draw_lobby()
		return
	if state == "play":
		_draw_prompts()
	_hud.draw_rect(Rect2(0, 0, 320, 27), Palette.INK)
	_text(Vector2(6, 3), "ROUND %d/4" % (round_index + 1), Palette.MUSTARD)
	_text(Vector2(111, 3), "COFFINS %d/3" % delivered_count)
	_text(Vector2(271, 3), "%02d:%02d" % [int(time_left) / 60, int(time_left) % 60], Palette.CORAL if time_left < 20 else Palette.PAPER)
	for i in range(4):
		var pawn := players[i]
		var status := "G%d" % int(ceil(pawn.ghost_left)) if pawn.is_ghost else ("H" if pawn.faction == 0 else "Z")
		_text(Vector2(6 + i * 79, 14), "P%d %s %d%s" % [i + 1, status, scores[i], " AI" if bots[i] else ""], pawn.player_color())
	if _message_time > 0.0:
		_center(160, _message, Palette.MUSTARD)
	else:
		_center(160, "H: CARRY 3 COFFINS EAST   Z: STOP DELIVERY", Palette.PAPER)
	_center(170, "USE: CARRY/POSSESS  ATTACK: HIT  F1 HELP  ESC MENU", Palette.STONE)
	if state == "countdown":
		_panel(58, 62)
		_center(65, "ROUND %d" % (round_index + 1), Palette.MUSTARD, 2)
		_center(82, "HUMANS: DELIVER 3 COFFINS TO THE GREEN SHRINE")
		_center(92, "JIANGSHI: KEEP ONE COFFIN OUT UNTIL TIME ENDS")
		_center(104, "DEAD? POSSESS A PROP. RETURN IN 10 SECONDS", Palette.STONE_LIGHT)
	elif state in ["result", "match_over"]:
		_panel(50, 90)
		_center(57, "HUMANS WIN" if round_winner == 0 else "JIANGSHI WIN", Palette.MUSTARD, 2)
		_center(75, "THREE COFFINS SEALED" if round_winner == 0 else "TIME UP - A COFFIN IS STILL OUT")
		for i in range(4):
			_text(Vector2(31 + 74 * i, 88), "P%d: %d" % [i + 1, scores[i]], players[i].player_color())
		if state == "match_over":
			var winners: Array[String] = []
			for i in range(4):
				if scores[i] == scores.max():
					winners.append("P%d" % (i + 1))
			_center(103, "MATCH: " + " + ".join(winners), Palette.MUSTARD)
		else:
			_center(103, "NEXT ROUND: NEW TEAMS", Palette.STONE_LIGHT)
		if result_time >= 1.2:
			_center(124, "F5 / PAD START: " + ("LOBBY" if state == "match_over" else "NEXT ROUND"))
	elif state == "paused":
		_panel(61, 59)
		_center(67, "CONTROLLER DISCONNECTED", Palette.CORAL)
		_center(82, "RECONNECT + USE, OR USE THAT SLOT'S KEYBOARD")
		_center(99, "F5 / START: LET AI TAKE OVER", Palette.MUSTARD)


func _panel(y: float, height: float) -> void:
	_hud.draw_rect(Rect2(0, y, 320, height), Color(Palette.INK, 0.96))
	_hud.draw_line(Vector2(0, y), Vector2(320, y), Palette.MUSTARD_DARK)
	_hud.draw_line(Vector2(0, y + height), Vector2(320, y + height), Palette.MUSTARD_DARK)


func _draw_lobby() -> void:
	_hud.draw_rect(Rect2(0, 0, 320, 180), Color(Palette.INK, 0.97))
	_center(9, "GHOST PARTY", Palette.MUSTARD, 2)
	_center(25, "2 HUMANS vs 2 JIANGSHI - FOUR SHORT ROUNDS")
	_center(35, "USE TO JOIN. EMPTY SEATS GET AI WHEN STARTING", Palette.STONE_LIGHT)
	for i in range(4):
		var y := 49 + i * 20
		var color: Color = Color("b3a2ef") if i == 3 else Palette.player_colors(i + 1)[0]
		_hud.draw_rect(Rect2(10, y - 3, 300, 18), Color(color, 0.12))
		_text(Vector2(15, y), "P%d" % (i + 1), color)
		_text(Vector2(32, y), KEYS[i], Palette.PAPER)
		var device := PlayerControls.assigned_device(i + 1)
		_text(Vector2(165, y), "PAD %d" % device if device >= 0 else "KEYBOARD", Palette.STONE_LIGHT)
		_text(Vector2(262, y), "READY" if ready_slots[i] else "JOIN", color)
		_text(Vector2(32, y + 8), "MOVE  USE/ATTACK", Palette.STONE_DARK)
	_center(131, "F4: " + ("P1/P2 KEYBOARD + P3/P4 PADS" if mixed_inputs else "FOUR PADS / KEYBOARD FALLBACK"), Palette.STONE_LIGHT)
	_center(143, "F5 / PAD START: BEGIN", Palette.MUSTARD)
	_center(156, "DEAD: USE TO POSSESS. AIM + ATTACK TO SHOVE")
	_center(167, "LIVE: ATTACK A SHAKING PROP TO EXPEL ITS GHOST", Palette.STONE_LIGHT)


func _draw_help() -> void:
	_hud.draw_rect(Rect2(0, 0, 320, 180), Color(Palette.INK, 0.97))
	_center(9, "PAUSED - HOW TO PLAY", Palette.MUSTARD, 2)
	_center(31, "HUMANS: USE TO CARRY. WALK COFFINS INTO GREEN SEAL")
	_center(43, "JIANGSHI: ATTACK HUMANS. STOP THREE DELIVERIES")
	_center(59, "DEAD: USE NEAR A PROP TO POSSESS IT", Palette.MUSTARD)
	_center(71, "AIM WITH MOVEMENT. ATTACK TO SHOVE. USE TO EXIT")
	_center(83, "GHOSTS RETURN AFTER 10S. LIVE ATTACKS EXPEL THEM")
	for i in range(4):
		_text(Vector2(28 + (i % 2) * 150, 102 + (i / 2) * 13), "P%d %s" % [i + 1, KEYS[i]], players[i].player_color())
	_center(132, "PAD: LEFT STICK MOVE  A USE  Y ATTACK")
	_center(145, "4 ROUNDS: MOST POINTS WINS. TIES SHARE THE WIN")
	_center(165, "F1 / PAD BACK: RESUME", Palette.MUSTARD)


func _draw_prompts() -> void:
	for pawn in players:
		if bots[pawn.slot - 1]:
			continue
		var verb := ""
		var attack_key := false
		if pawn.is_ghost:
			if pawn.possessed != null:
				verb = "SHOVE"
				attack_key = true
			else:
				var prop := _nearest_prop(pawn, true)
				if prop != null and prop.position.distance_to(pawn.position) <= 24:
					verb = "POSSESS"
		elif pawn.faction == 0:
			if carried_by(pawn) != null:
				verb = "DROP"
			else:
				var prop := _nearest_prop(pawn, false)
				if prop != null and prop.position.distance_to(pawn.position) <= 23:
					verb = "CARRY"
		if verb.is_empty():
			continue
		var key: String = (["Q", "/", "U", "N7"] if attack_key else ["E", "ENT", "O", "N1"])[pawn.slot - 1]
		if PlayerControls.assigned_device(pawn.slot) >= 0:
			key = "Y" if attack_key else "A"
		var label := key + " " + verb
		var width := PixelFont.text_width(label)
		var pos := Vector2(clampf(pawn.position.x - width / 2.0, 3, 317 - width), clampf(pawn.position.y + 7, 32, 150))
		_hud.draw_rect(Rect2(pos - Vector2(2, 2), Vector2(width + 4, 9)), Color(Palette.INK, 0.9))
		_text(pos, label, pawn.player_color())
