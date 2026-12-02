extends Node2D

## 角色姿勢表：檢查四肢在 320×180 下讀不讀得出來。
## 直接執行會動（F6 或 `Godot --path games/couch-town res://tests/PoseSheet.tscn`）；
## `-- --sheet=forms` 換成型態表（人類／殭屍／狼人／道士）；`--sheet=west` 驅魔人表（P1、P2 驅魔人、狼人、道士）；`--sheet=fighter` 醉拳師傅表；加 `--out=<資料夾>` 會以固定時間點拍一張圖後結束。
## 姿勢表：第 1 列 P1 側面、第 2 列 P2 正面、第 3 列 P2 側面走路 8 格。
## 型態表：每列一種型態，欄位依序是 正面、側面、背面、移動 ×2、正面移動、坐、變身。

const PLAYER := preload("res://src/entities/player/Player.tscn")
const POSES := ["idle", "walk", "wave", "cheer", "scared", "run", "point", "crouch"]
const FORM_COLUMNS := ["FRONT", "SIDE", "BACK", "MOVE", "MOVE", "MOVE", "SIT", "CHANGE"]
const FIGHTER_COLUMNS := ["FRONT", "SIDE", "BACK", "STAGGER", "STAGGER", "WIND UP", "PUNCH", "DRINK"]
const FIGHTER_ROWS := [46, 90, 144]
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
	elif _sheet == "west":
		_build_forms([Player.Form.EXORCIST, Player.Form.EXORCIST, Player.Form.WEREWOLF, Player.Form.TAOIST],
			["idle", "idle", "prowl", "idle"], ["walk", "swing", "run", "swing"])
	elif _sheet == "fighter":
		_build_fighter()
	else:
		_build_poses()
	if _out != "":
		call_deferred("_capture")


func _build_poses() -> void:
	for i in range(POSES.size()):
		_spawn(1, Player.Form.HUMAN, Vector2(20 + i * COL_W, ROW_FEET[0]), Vector2.RIGHT, POSES[i], -1.0)
		_spawn(2, Player.Form.HUMAN, Vector2(20 + i * COL_W, ROW_FEET[1]), Vector2.DOWN, POSES[i], -1.0)
		_spawn(2, Player.Form.HUMAN, Vector2(20 + i * COL_W, ROW_FEET[2]), Vector2.LEFT, "walk", float(i) / 8.0)


func _build_forms(forms: Array = [Player.Form.HUMAN, Player.Form.JIANGSHI, Player.Form.WEREWOLF, Player.Form.TAOIST],
		stands: Array = ["idle", "js_stand", "prowl", "idle"], moves: Array = ["walk", "hop", "run", "swing"]) -> void:
	for row in range(4):
		var f: Player.Form = forms[row]
		var stand: String = stands[row]
		var move: String = moves[row]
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


## 醉拳師傅表：第 1、2 列是 P1／P2（正、側、背站姿，醉步，出拳蓄力／打出去，喝酒），
## 第 3 列是被打倒的殭屍（頭朝右／左）與咖啡廳的酒甕。
func _build_fighter() -> void:
	for row in range(2):
		var index := row + 1
		var y: int = FORM_ROWS[row] + 6
		_spawn(index, Player.Form.FIGHTER, Vector2(20, y), Vector2.DOWN, "drunk_idle", 0.0)
		_spawn(index, Player.Form.FIGHTER, Vector2(60, y), Vector2.RIGHT, "drunk_idle", 0.0)
		_spawn(index, Player.Form.FIGHTER, Vector2(100, y), Vector2.UP, "drunk_idle", 0.0)
		_spawn(index, Player.Form.FIGHTER, Vector2(140, y), Vector2.RIGHT, "drunk_walk", 0.25)
		_spawn(index, Player.Form.FIGHTER, Vector2(180, y), Vector2.DOWN, "drunk_walk", 0.75)
		_spawn(index, Player.Form.FIGHTER, Vector2(220, y), Vector2.RIGHT if row == 0 else Vector2.DOWN, "drunk_punch", 0.15)
		_spawn(index, Player.Form.FIGHTER, Vector2(260, y), Vector2.RIGHT if row == 0 else Vector2.DOWN, "drunk_punch", 0.5)
		_spawn(index, Player.Form.FIGHTER, Vector2(300, y), Vector2.RIGHT if row == 0 else Vector2.DOWN, "drink", 0.0)
	var y2: int = FORM_ROWS[2] + 16
	for k in range(2):
		var js := _spawn(3 + k, Player.Form.JIANGSHI, Vector2(40 + k * 70, y2), Vector2.RIGHT, "js_stand", 0.0)
		js._knocked_left = 3.0
		js._knock_side = 1.0 if k == 0 else -1.0
	var jar := WineJar.new()
	jar.position = Vector2(200, y2)
	add_child(jar)
	_spawn(1, Player.Form.HUMAN, Vector2(216, y2 + 2), Vector2.LEFT, "drink", 0.0)


func _spawn(index: int, f: Player.Form, pos: Vector2, face: Vector2, pose: String, t: float) -> Player:
	var p := PLAYER.instantiate() as Player
	p.player_index = index
	p.position = pos
	add_child(p)
	p.set_physics_process(false)
	p.form = f
	p.facing = face
	p.pose_override = pose
	if f == Player.Form.FIGHTER and p.has_method("drunk_left"):
		p._drunk_left = Player.DRUNK_TIME
	if t >= 0.0:
		p.pose_time = t
	elif _out != "":
		p.pose_time = SNAP_TIME.get(pose, 0.0)
	else:
		_animated.append(p)
	return p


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
	var rows: Array = {"forms": FORM_ROWS, "west": FORM_ROWS, "fighter": FIGHTER_ROWS}.get(_sheet, ROW_FEET)
	for y: int in rows:
		draw_rect(Rect2(0, y, 320, 1), Palette.STONE_DARK)
		draw_rect(Rect2(0, y + 1, 320, 1), Palette.STONE)
	var labels: Array = {"forms": FORM_COLUMNS, "west": FORM_COLUMNS, "fighter": FIGHTER_COLUMNS}.get(_sheet, POSES)
	for i in range(labels.size()):
		var label: String = String(labels[i]).to_upper()
		var x := 20 + i * COL_W - PixelFont.text_width(label) / 2.0
		PixelFont.draw_text(self, Vector2(floorf(x), 2), label, Palette.INK_SOFT)
	if _sheet == "fighter":
		PixelFont.draw_text(self, Vector2(2, FIGHTER_ROWS[2] + 4), "KNOCKED DOWN (3 PUNCHES)", Palette.STONE_DARK)
		PixelFont.draw_text(self, Vector2(180, FIGHTER_ROWS[2] + 4), "CAFE WINE JAR", Palette.STONE_DARK)
	elif _sheet == "forms" or _sheet == "west":
		for row in range(4):
			var row_name: String = (["EXORCIST", "EXORCIST", "WEREWOLF", "TAOIST"] if _sheet == "west" else ["HUMAN", "JIANGSHI", "WEREWOLF", "TAOIST"])[row]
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
	var file := {"forms": "form_sheet", "west": "west_sheet", "fighter": "fighter_sheet"}.get(_sheet, "pose_sheet") as String
	image.save_png(_out.path_join(file + ".png"))
	var big := image.duplicate() as Image
	big.resize(image.get_width() * 4, image.get_height() * 4, Image.INTERPOLATE_NEAREST)
	big.save_png(_out.path_join(file + "_x4.png"))
	get_tree().quit(0)
