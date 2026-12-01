extends Node

## 選單與兩種新模式的截圖（美術自審用）。需要真實視窗：
##   Godot --path games/couch-town res://tests/ModeCapture.tscn -- --out=<資料夾>

const SCENES := {
	"menu": "res://src/ui/ModeMenu.tscn",
	"night": "res://src/modes/NightRounds.tscn",
	"room": "res://src/modes/RoomByRoom.tscn",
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
	night.time_left = 2.0
	await _shot("night_dawn", 240)
	night.queue_free()
	await get_tree().process_frame
	var room := await _load("room")
	await _shot("room_start", 90)
	room.hero.global_position = Vector2(330, 190)
	room.level.camera.snap_now()
	await _shot("room_gate", 30)
	get_tree().quit(0)


func _load(key: String) -> Node:
	var n: Node = (load(SCENES[key]) as PackedScene).instantiate()
	add_child(n)
	await get_tree().process_frame
	return n


func _shot(label: String, frames: int) -> void:
	for _i in range(frames):
		await get_tree().physics_frame
	RenderingServer.force_draw(false, 1.0 / 60.0)
	if _out == "":
		return
	var image := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_out)
	image.resize(image.get_width() * 4, image.get_height() * 4, Image.INTERPOLATE_NEAREST)
	image.save_png(_out.path_join(label + "_x4.png"))
