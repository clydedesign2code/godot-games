extends Node

var party: GhostParty
var out := "/private/tmp/couch-implementation-20261130/evidence"

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func capture(label: String) -> void:
	await get_tree().process_frame
	RenderingServer.force_draw(false, 1.0 / 60.0)
	var img := get_viewport().get_texture().get_image()
	img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	assert(img.save_png(out.path_join(label + ".png")) == OK)

func run() -> void:
	party = load("res://src/modes/GhostParty.tscn").instantiate()
	add_child(party)
	await frames(5)
	await capture("party_lobby")
	party.ready_slots = [true, true, true, true]
	party.start_match()
	await frames(20)
	await capture("party_rules")
	await frames(220)
	await capture("party_play")
	var key := InputEventKey.new()
	key.keycode = KEY_F1
	key.physical_keycode = KEY_F1
	key.pressed = true
	Input.parse_input_event(key)
	await frames(3)
	await capture("party_help")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await frames(3)
	key = key.duplicate()
	key.pressed = true
	Input.parse_input_event(key)
	await frames(3)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	var ghost := party.players[2]
	ghost.become_ghost()
	var prop := party.props[3]
	ghost.position = prop.position + Vector2(4, 0)
	party.interact(ghost)
	ghost.facing = Vector2.LEFT
	party.attack(ghost)
	await frames(5)
	# Death cooldown has elapsed now; begin actual windup if first tap was protected.
	await frames(10)
	party.attack(ghost)
	await frames(10)
	await capture("party_possession")
	await frames(25)
	await capture("party_shove")
	party.finish_round(1)
	await frames(90)
	await capture("party_result")
	print("PASS couch-town PartyCapture (7 native frames)")
	get_tree().quit()
