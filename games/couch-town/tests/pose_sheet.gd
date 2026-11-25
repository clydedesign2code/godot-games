extends Node2D

## 角色姿勢表：檢查四肢在 320×180 下讀不讀得出來。
## 直接執行會動（F6 或 `Godot --path games/couch-town res://tests/PoseSheet.tscn`）；
## `-- --sheet=forms` 換成型態表（人類／殭屍／狼人）；加 `--out=<資料夾>` 會以固定時間點拍一張圖後結束。
## 姿勢表：第 1 列 P1 側面、第 2 列 P2 正面、第 3 列 P2 側面走路 8 格。
## 型態表：每列一種型態，欄位依序是 正面、側面、背面、移動 ×2、正面移動、坐、變身。

const PLAYER := preload("res://src/entities/player/Player.tscn")
const POSES := ["idle", "walk", "wave", "cheer", "scared", "run", "point", "crouch"]
const FORM_COLUMNS := ["FRONT", "SIDE", "BACK", "MOVE", "MOVE", "MOVE", "SIT", "CHANGE"]
const COL_W := 40
const ROW_FEET := [52, 108, 164]
const FORM_ROWS := [40, 84, 128, 172]
## 截圖用的固定時間（讓揮手、跑步停在最好讀的那一格）
const SNAP_TIME := {"walk": 0.25, "run": 0.25, "wave": 0.1, "hop": 0.32}

var _out := ""
var _sheet := "poses"
var _animated: Array[Player] = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--sheet="):
			_sheet = arg.trim_prefix("--sheet=")
	if _sheet == "forms":
		_build_forms()
	else:
		_build_poses()
	if _out != "":
		call_deferred("_capture")


func _build_poses() -> void:
	for i in range(POSES.size()):
		_spawn(1, Player.Form.HUMAN, Vector2(20 + i * COL_W, ROW_FEET[0]), Vector2.RIGHT, POSES[i], -1.0)
		_spawn(2, Player.Form.HUMAN, Vector2(20 + i * COL_W, ROW_FEET[1]), Vector2.DOWN, POSES[i], -1.0)
		_spawn(2, Player.Form.HUMAN, Vector2(20 + i * COL_W, ROW_FEET[2]), Vector2.LEFT, "walk", float(i) / 8.0)


func _build_forms() -> void:
	var forms := [Player.Form.HUMAN, Player.Form.JIANGSHI, Player.Form.WEREWOLF, Player.Form.TAOIST]
	for row in range(4):
		var f: Player.Form = forms[row]
		var stand: String = ["idle", "js_stand", "prowl", "idle"][row]
		var move: String = ["walk", "hop", "run", "swing"][row]
		var index := 1 if row % 2 == 0 else 2
		var y: int = FORM_ROWS[row]
		_spawn(index, f, Vector2(20, y), Vector2.DOWN, stand, 0.0)
		_spawn(index, f, Vector2(60, y), Vector2.RIGHT, stand, 0.0)
		_spawn(index, f, Vector2(100, y), Vector2.UP, stand, 0.0)
		var t1 := {"hop": 0.32, "swing": 0.15}.get(move, 0.25) as float
		var t2 := {"hop": 0.8, "swing": 0.6}.get(move, 0.75) as float
		_spawn(index, f, Vector2(140, y), Vector2.RIGHT, move, t1)
		_spawn(index, f, Vector2(180, y), Vector2.LEFT, move, t2)
		_spawn(index, f, Vector2(220, y), Vector2.DOWN, move, t2)
		_spawn(index, f, Vector2(260, y), Vector2.RIGHT, "sit", 0.0)
		_spawn(index, f, Vector2(300, y), Vector2.DOWN, "transform" if row < 3 else "bow", 0.0)


func _spawn(index: int, f: Player.Form, pos: Vector2, face: Vector2, pose: String, t: float) -> void:
	var p := PLAYER.instantiate() as Player
	p.player_index = index
	p.position = pos
	add_child(p)
	p.set_physics_process(false)
	p.form = f
	p.facing = face
	p.pose_override = pose
	if t >= 0.0:
		p.pose_time = t
	elif _out != "":
		p.pose_time = SNAP_TIME.get(pose, 0.0)
	else:
		_animated.append(p)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for p in _animated:
		if p.pose_override == "walk" or p.pose_override == "run":
			# 跟遊戲一樣量化成 8 格
			p.pose_time = floorf(fmod(now / 0.6, 1.0) * 8.0) / 8.0
		else:
			p.pose_time = now


func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 180), Palette.STONE_LIGHT)
	var rows: Array = FORM_ROWS if _sheet == "forms" else ROW_FEET
	for y: int in rows:
		draw_rect(Rect2(0, y, 320, 1), Palette.STONE_DARK)
		draw_rect(Rect2(0, y + 1, 320, 1), Palette.STONE)
	var labels: Array = POSES if _sheet != "forms" else FORM_COLUMNS
	for i in range(labels.size()):
		var label: String = String(labels[i]).to_upper()
		var x := 20 + i * COL_W - PixelFont.text_width(label) / 2.0
		PixelFont.draw_text(self, Vector2(floorf(x), 2), label, Palette.INK_SOFT)
	if _sheet == "forms":
		for row in range(4):
			var row_name: String = ["HUMAN", "JIANGSHI", "WEREWOLF", "TAOIST"][row]
			PixelFont.draw_text(self, Vector2(2, FORM_ROWS[row] + 3), row_name, Palette.STONE_DARK)
	else:
		for i in range(POSES.size()):
			PixelFont.draw_text(self, Vector2(19 + i * COL_W, ROW_FEET[2] + 3), str(i + 1), Palette.STONE_DARK)
		PixelFont.draw_text(self, Vector2(2, ROW_FEET[2] + 10), "WALK CYCLE", Palette.STONE_DARK)


func _capture() -> void:
	for _i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_out)
	var file := "form_sheet" if _sheet == "forms" else "pose_sheet"
	image.save_png(_out.path_join(file + ".png"))
	var big := image.duplicate() as Image
	big.resize(image.get_width() * 4, image.get_height() * 4, Image.INTERPOLATE_NEAREST)
	big.save_png(_out.path_join(file + "_x4.png"))
	get_tree().quit(0)
