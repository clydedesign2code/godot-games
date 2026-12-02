extends Node

## 選單與兩種新模式的截圖（美術自審用）。需要真實視窗：
##   Godot --path games/couch-town res://tests/ModeCapture.tscn -- --out=<資料夾>

const SCENES := {
	"menu": "res://src/ui/ModeMenu.tscn",
	"night": "res://src/modes/NightRounds.tscn",
	"room": "res://src/modes/RoomByRoom.tscn",
	"town": "res://src/levels/street_cafe/StreetCafe.tscn",
}

var _out := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	call_deferred("_run")


func _run() -> void:
	var menu := await _load("menu")
	await _shot("mode_menu", 10)
	menu.queue_free()
	await get_tree().process_frame
	var night := await _load("night")
	await _shot("night_intro", 60)
	await _shot("night_play", 240)
	# 墓園：埋好的墳快出來時會抖、封條發光，出來時冒金煙（2026-12-01）
	var grave := night.level.get_node("World/Graveyard") as Graveyard
	var p1: Player = night.level.player(1)
	p1.global_position = grave.global_position + Vector2(-20, 14)
	night.level.camera.snap_now()
	var t: Player = night.level.player(4)
	t.set_away(false)
	t.set_form(Player.Form.JIANGSHI)
	t.global_position = grave.global_position + Vector2(20, 14)
	t.die()
	await get_tree().physics_frame
	await get_tree().physics_frame
	if t.coffin != null:
		var i := grave.any_free_plot(t.coffin.global_position)
		grave.fill(i, t)
		t.coffin.bury()
		grave._buried_for[i] = grave.rise_time - 1.2
	await _shot("night_grave_stir", 30)
	await _shot("night_grave_rise", 80)
	night.time_left = 2.0
	await _shot("night_dawn", 240)
	night.queue_free()
	await get_tree().process_frame
	var room := await _load("room")
	await _shot("room_start", 90)
	room.hero.global_position = Vector2(330, 190)
	room.level.camera.snap_now()
	await _shot("room_gate", 30)
	# 咬痕倒數、怨氣、P2 等著回來選怪物（2026-12-01）
	room.hero.global_position = Vector2(200, 190)
	room.level.camera.snap_now()
	room.rage = 4
	room.set_two_player(true)
	await _shot("room_two_player", 10)
	var p2: Player = room.level.player(2)
	room.hero.stun(p2.global_position, p2)
	p2.die()
	room.ghost_pick = Player.Form.WEREWOLF
	await _shot("room_bitten", 80)
	room.queue_free()
	await get_tree().process_frame
	# 自由小鎮：驅魔人在教堂前潑聖水定住狼人（2026-12-02）
	var town: StreetCafe = await _load("town")
	for b in get_tree().get_nodes_in_group("npc_brains"):
		(b as NpcBrain).active = false
		(b as NpcBrain).release()
	for folk in town.townsfolk():
		folk.set_away(true)
	town.player(2).set_away(true)
	var ex := town.player(1)
	ex.set_form(Player.Form.EXORCIST)
	ex.global_position = Vector2(150, 190)
	ex.facing = Vector2.RIGHT
	var wolf := town.player(3)
	wolf.set_away(false)
	wolf.set_form(Player.Form.WEREWOLF)
	wolf.global_position = Vector2(164, 190)
	town.camera.snap_now()
	await _shot("town_exorcist", 20)
	wolf.splash_holy_water(ex)
	wolf.hp = 2
	await _shot("town_holy_water", 8)
	get_tree().quit(0)


func _load(key: String) -> Node:
	var n: Node = (load(SCENES[key]) as PackedScene).instantiate()
	add_child(n)
	await get_tree().process_frame
	return n


func _shot(label: String, frames: int) -> void:
	for _i in range(frames):
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	if _out == "":
		return
	var image := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_out)
	image.resize(image.get_width() * 4, image.get_height() * 4, Image.INTERPOLATE_NEAREST)
	image.save_png(_out.path_join(label + "_x4.png"))
