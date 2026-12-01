extends Node
var caught_count := 0
func _ready() -> void:
	call_deferred("run")
func frames(n: int) -> void:
	for i in range(n): await get_tree().physics_frame
func tap(action: StringName) -> void:
	Input.action_press(action)
	await frames(3)
	Input.action_release(action)
	await frames(2)
func run() -> void:
	var night: Node = load("res://src/modes/NightRounds.tscn").instantiate()
	add_child(night)
	await frames(5)
	var p: Player = night.level.player(1)
	p.global_position = Vector2(960, 174)
	night.level.camera.snap_now()
	await frames(5)
	await tap(&"p1_interact")
	await frames(90)
	print("AUDIT NIGHT ritual_form=",p.form_name()," player_actions_after_ritual=NONE")
	p.global_position = Vector2(500,190)
	p.velocity = Vector2.ZERO
	p.caught.connect(func(_a: Player, _b: Player) -> void: caught_count += 1)
	var k := 0
	for other in night.level.players():
		if other == p: continue
		other.set_away(false)
		other.set_form(Player.Form.JIANGSHI)
		other.global_position = Vector2(510+k*14,190)
		k += 1
	for b in get_tree().get_nodes_in_group("npc_brains"):
		b.active = true
		b.react = false
		b.force("prowl")
	night.level.camera.snap_now()
	var start: float = night.time_left
	for i in range(11000):
		await get_tree().physics_frame
		if night.state == "over": break
	print("AUDIT NIGHT elapsed=",start-night.time_left," caught=",caught_count," form=",p.form_name()," infected=",p.is_infected()," dead=",p.dead," counts=",night.counts()," result=",night.result)
	night.queue_free()
	await frames(5)
	var rooms: Node = load("res://src/modes/RoomByRoom.tscn").instantiate()
	add_child(rooms)
	await frames(10)
	var hero: Player = rooms.hero
	var m: Player = rooms.monsters[0]
	for b in get_tree().get_nodes_in_group("npc_brains"):
		b.active = false
		b.release()
	hero.global_position = Vector2(220,190)
	hero.velocity = Vector2.ZERO
	hero.facing = Vector2.RIGHT
	m.global_position = Vector2(230,190)
	m.velocity = Vector2.ZERO
	await frames(3)
	await tap(&"p1_interact")
	print("AUDIT SEAL frozen=",m.is_frozen()," seconds=",m._frozen_left," hp=",m.hp)
	var before := Engine.get_physics_frames()
	for i in range(10):
		await tap(&"p1_transform")
		await frames(18)
	print("AUDIT SEAL seconds_for_10_inputs=",float(Engine.get_physics_frames()-before)/60.0," dead=",m.dead," hp=",m.hp," hero_lives=",rooms.lives," room_state=",rooms.state)
	# Deliberately wait in cleared room: does the ordinary coffin timer still undo a room-clear?
	await frames(3700)
	print("AUDIT CLEARED_WAIT dead=",m.dead," room_state=",rooms.state," monsters=",rooms.room_monsters_left()," gate_closed=",rooms.gate_closed(363.0))
	print("BALANCE_AUDIT: DONE")
	get_tree().quit()
