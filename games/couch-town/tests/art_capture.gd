extends Node

## 美術自審用的固定構圖截圖（不是功能測試）。需要真實視窗：
##   Godot --path games/couch-town res://tests/ArtCapture.tscn -- --out=<資料夾>
## 輸出原尺寸 320×180 與 4 倍放大圖。

@onready var level: StreetCafe = $StreetCafe

var _out := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	call_deferred("_run")


func _run() -> void:
	var p1 := level.player(1)
	var p2 := level.player(2)
	const OX := 224.0
	# 1. 咖啡廳門口（兩人在人行道上）
	await _pose(p1, Vector2(300 + OX, 160), Vector2.DOWN)
	await _pose(p2, Vector2(334 + OX, 162), Vector2.LEFT)
	await _shot("a_cafe_front")
	# 2. 房子與街道
	await _pose(p1, Vector2(96 + OX, 160), Vector2.RIGHT)
	await _pose(p2, Vector2(150 + OX, 196), Vector2.UP)
	await _shot("b_houses_street")
	# 3. 店內兩人同桌
	await _pose(p1, Vector2(280 + OX, 98), Vector2.UP)
	await _pose(p2, Vector2(312 + OX, 98), Vector2.UP)
	p1.sit_on(level.get_node("World/Cafe/SeatA1") as Seat)
	p2.sit_on(level.get_node("World/Cafe/SeatA2") as Seat)
	await _shot("c_inside_together", 40)
	# 4. 一人在店裡，一人在對面街上
	p1.stand_up()
	await _pose(p1, Vector2(420 + OX, 216), Vector2.LEFT)
	await _shot("d_split", 40)
	p2.stand_up()
	# 5. 教堂前：人類與狼人
	await _pose(p1, Vector2(96, 166), Vector2.RIGHT)
	await _pose(p2, Vector2(136, 168), Vector2.LEFT)
	p2.form = Player.Form.WEREWOLF
	await _shot("e_church", 30)
	# 6. 宮廟前：殭屍與人類
	p2.form = Player.Form.HUMAN
	p1.form = Player.Form.JIANGSHI
	await _pose(p1, Vector2(932, 172), Vector2.RIGHT)
	await _pose(p2, Vector2(992, 172), Vector2.LEFT)
	await _shot("f_temple", 30)
	# 7. 整條街總覽：把鏡頭一格格移過去，拼成 1088×240 的大圖
	p1.form = Player.Form.HUMAN
	await _pose(p1, Vector2(470, 160), Vector2.DOWN)
	await _pose(p2, Vector2(620, 160), Vector2.DOWN)
	await _overview()
	get_tree().quit(0)


func _overview() -> void:
	if _out == "":
		return
	var cam := level.camera
	cam.set_physics_process(false)
	(level.get_node("ControlsHint") as CanvasLayer).visible = false
	var size := Vector2i(cam.bounds.size)
	var view := Vector2i(cam.view_size())
	var canvas := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var xs: Array[int] = []
	for x in range(0, size.x - view.x, view.x):
		xs.append(x)
	xs.append(size.x - view.x)
	for y in [0, size.y - view.y]:
		for x in xs:
			cam.global_position = Vector2(x + view.x / 2, y + view.y / 2)
			cam.force_update_scroll()
			for _i in range(3):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			canvas.blit_rect(img, Rect2i(0, 0, view.x, view.y), Vector2i(x, y))
	canvas.save_png(_out.path_join("g_overview.png"))
	var big := canvas.duplicate() as Image
	big.resize(size.x * 2, size.y * 2, Image.INTERPOLATE_NEAREST)
	big.save_png(_out.path_join("g_overview_x2.png"))
	cam.set_physics_process(true)


func _pose(p: Player, pos: Vector2, face: Vector2) -> void:
	if p.is_sitting():
		p.stand_up()
	p.global_position = pos
	p.velocity = Vector2.ZERO
	p.facing = face
	await get_tree().physics_frame


func _shot(label: String, settle: int = 20) -> void:
	level.camera.snap_now()
	for _i in range(settle):
		await get_tree().physics_frame
	level.camera.snap_now()
	await RenderingServer.frame_post_draw
	if _out == "":
		return
	var image := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_out)
	image.save_png(_out.path_join(label + ".png"))
	var big := image.duplicate() as Image
	big.resize(image.get_width() * 4, image.get_height() * 4, Image.INTERPOLATE_NEAREST)
	big.save_png(_out.path_join(label + "_x4.png"))
