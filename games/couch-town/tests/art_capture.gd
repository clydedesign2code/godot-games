extends Node

## 美術自審用的固定構圖截圖（不是功能測試）。需要真實視窗：
##   Godot --path games/couch-town res://tests/ArtCapture.tscn -- --out=<資料夾>
## 輸出原尺寸 320×180 與 4 倍放大圖。

@onready var level: StreetCafe = $StreetCafe

var _out := ""
## 只拍某一段：coffin（棺材、墓園、符咒桌）。空的＝全部。
var _only := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=")
	call_deferred("_run")


func _run() -> void:
	var p1 := level.player(1)
	var p2 := level.player(2)
	const OX := 224.0
	# 固定構圖：先關掉 AI，P2 由這支腳本擺位置
	level.set_p2_ai(false)
	if _only == "hold":
		# 自由小鎮：按住變身鍵時頭上的進度條
		for node in get_tree().get_nodes_in_group("npc_brains"):
			(node as NpcBrain).active = false
		await _pose(p1, Vector2(300 + OX, 190), Vector2.DOWN)
		await _pose(p2, Vector2(330 + OX, 190), Vector2.LEFT)
		Input.action_press(&"p1_transform")
		await _shot("z_hold_change", 16)
		Input.action_release(&"p1_transform")
		get_tree().quit(0)
		return
	if _only == "coffin" or _only == "fighter":
		for node in get_tree().get_nodes_in_group("npc_brains"):
			(node as NpcBrain).active = false
		p2.set_away(true)
		if _only == "coffin":
			await _coffin_shots(p1)
		else:
			await _fighter_shots(p1)
		get_tree().quit(0)
		return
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
	await _npc_shots(p1, p2)
	await _town_shots(p1, p2)
	await _coffin_shots(p1)
	await _fighter_shots(p1)
	get_tree().quit(0)


## 棺材、抬棺、墓園。
func _coffin_shots(p1: Player) -> void:
	var t3 := level.player(3)
	var t4 := level.player(4)
	var t5 := level.player(5)
	for t in [t3, t4, t5]:
		t.set_away(false)
		t.set_form(Player.Form.HUMAN)
	p1.set_form(Player.Form.HUMAN)
	p1._stun_left = 0.0
	# s. 街上一口剛封好的棺材＋一口在抖的；你走過去
	t3.global_position = Vector2(470, 190)
	t3.set_form(Player.Form.JIANGSHI)
	t3.die()
	t4.global_position = Vector2(540, 196)
	t4.set_form(Player.Form.JIANGSHI)
	t4.die()
	await get_tree().physics_frame
	t4.coffin.sealed_for = t4.coffin.rest_time + 20.0
	t5.global_position = Vector2(580, 160)
	await _pose(p1, Vector2(456, 190), Vector2.RIGHT)
	await _shot("s_coffins", 90)
	# t. 抬棺往墓園走
	p1.start_drag(t3.coffin)
	await _pose(p1, Vector2(1150, 160), Vector2.RIGHT)
	t3.coffin.global_position = Vector2(1135, 161)
	t5.global_position = Vector2(1138, 168)
	t5.start_drag(t3.coffin)
	await _shot("t_carry_to_graveyard", 6)
	# u. 墓園：埋好一座新墳
	var g := get_tree().get_first_node_in_group("graveyard") as Graveyard
	g.fill(0)
	t5.stop_drag()
	t3.coffin.global_position = g.plot_global(1) + Vector2(0, 10)
	await _pose(p1, g.plot_global(1) + Vector2(-14, 14), Vector2.UP)
	await _shot("u_graveyard", 6)
	# v. 道士在宮廟符咒桌前補符
	var table := level.get_node("World/TalismanTable") as TalismanTable
	p1.stop_drag()
	p1.set_form(Player.Form.TAOIST)
	p1.talismans = 1
	table.stock = 3
	await _pose(p1, table.interact_point() + Vector2(0, 4), Vector2.UP)
	await _shot("v_talisman_table", 8)


## 鎮民、異變、憋氣、道士貼符砍殭屍。
## 醉拳師傅：咖啡廳酒甕的提示、仰頭喝酒、在街上用醉拳打退／打倒殭屍。
func _fighter_shots(p1: Player) -> void:
	var t3 := level.player(3)
	var t4 := level.player(4)
	var t5 := level.player(5)
	for t in [t3, t4, t5]:
		t.set_away(true)
	p1.set_form(Player.Form.HUMAN)
	p1._stun_left = 0.0
	p1.stop_drag()
	var jar: WineJar = null
	for node in get_tree().get_nodes_in_group("interactables"):
		if node is WineJar:
			jar = node
	# w. 酒甕旁：普通人頭上出現 DRINK 提示
	await _pose(p1, jar.global_position + Vector2(-14, 8), Vector2.RIGHT)
	await _shot("w_wine_jar_prompt", 10)
	# w2. 酒喝光了：托盤空了、上面是倒酒進度條，提示要等幾秒
	jar.stock = 0
	jar._regen_left = jar.regen_time * 0.4
	await _shot("w_wine_jar_empty", 4)
	jar.stock = WineJar.MAX_STOCK
	jar._regen_left = 0.0
	# x. 仰頭灌一口
	p1.start_drinking()
	await _shot("x_drink", 20)
	for _i in range(60):
		await get_tree().physics_frame
	# y. 街上：一拳打退殭屍，另一隻已經被打倒在地
	p1.set_form(Player.Form.FIGHTER)
	p1.bites = 1
	p1._drunk_left = 30.0
	for t in [t3, t4, t5]:
		t.set_away(false)
	t3.set_form(Player.Form.JIANGSHI)
	t4.set_form(Player.Form.JIANGSHI)
	t5.set_form(Player.Form.HUMAN)
	await _pose(p1, Vector2(560, 190), Vector2.RIGHT)
	t4.global_position = Vector2(570, 190)
	t3.global_position = Vector2(530, 198)
	t3._knocked_left = 30.0
	t3._knock_side = -1.0
	t5.global_position = Vector2(620, 162)
	t5.facing = Vector2.LEFT
	t5.pose_override = "cheer"
	p1.punch()
	await _shot("y_drunken_fist", 13)
	t5.pose_override = ""
	t3._knocked_left = 0.0


func _town_shots(p1: Player, p2: Player) -> void:
	var brains := {}
	for node in get_tree().get_nodes_in_group("npc_brains"):
		var b := node as NpcBrain
		b.active = false
		b.release()
		brains[b.npc] = b
	var t3 := level.player(3)
	var t4 := level.player(4)
	var t5 := level.player(5)
	for t in [t3, t4, t5]:
		t.set_away(false)
		t.set_form(Player.Form.HUMAN)
		t.sick = 0.0
	p2.set_form(Player.Form.HUMAN)
	p2.set_away(true)
	# m. 鎮民在街上；中間那位已經被咬、開始發青
	await _pose(p1, Vector2(540, 196), Vector2.UP)
	await _pose(t3, Vector2(500, 160), Vector2.RIGHT)
	await _pose(t4, Vector2(582, 190), Vector2.LEFT)
	await _pose(t5, Vector2(610, 166), Vector2.DOWN)
	t4.sick = 0.9
	await _shot("m_townsfolk_infected", 20)
	# n. 殭屍在旁邊，你憋住氣
	t4.sick = 0.0
	t4.set_form(Player.Form.JIANGSHI)
	t4.global_position = Vector2(566, 196)
	t4.facing = Vector2.LEFT
	p1.breath = p1.breath_capacity * 0.45
	p1.holding_breath = true
	p1.facing = Vector2.RIGHT
	await _shot("n_hold_breath", 2)
	p1.holding_breath = false
	# o. 道士在宮廟前：貼符定住殭屍、砍了幾刀
	p1.set_form(Player.Form.TAOIST)
	p1.talismans = 2
	await _pose(p1, Vector2(930, 180), Vector2.RIGHT)
	t4.global_position = Vector2(944, 181)
	t4.stick_talisman(p1)
	p1.talismans = 2
	t4.hp = 6
	t3.global_position = Vector2(880, 186)
	t5.global_position = Vector2(1000, 196)
	p1.swing()
	await _shot("o_taoist_fight", 10)
	# p. 按鍵提示：道士在沒被定住的殭屍旁邊（貼符／揮劍）；q. 普通人看到殭屍（憋氣）；r. 香爐前
	t4.global_position = Vector2(950, 181)
	t4._frozen_left = 0.0
	p1._stun_left = 0.0     # 前面擺拍留下的「被彈開」狀態先清掉，提示才會出現
	p1._swing_left = 0.0
	p1.talismans = 2
	await _pose(p1, Vector2(930, 180), Vector2.RIGHT)
	await _shot("p_prompt_taoist", 8)
	p1.set_form(Player.Form.HUMAN)
	await _pose(p1, Vector2(890, 186), Vector2.RIGHT)
	await _shot("q_prompt_breath", 8)
	t4.set_away(true)
	t3.set_away(true)
	t5.set_away(true)
	await _pose(p1, Vector2(960, 172), Vector2.UP)
	await _shot("r_prompt_incense", 8)


## AI 朋友的幾個時刻：揮手、睡覺、小鎮提示、被抓到。
func _npc_shots(p1: Player, p2: Player) -> void:
	var brain := level.brain
	level.set_p2_ai(true)
	brain.offscreen_change_chance = 0.0
	brain.monster_after_sleep = 0.0
	# h. 來找你揮手
	await _pose(p1, Vector2(560, 160), Vector2.DOWN)
	p2.global_position = Vector2(650, 190)
	brain.force("visit")
	for _i in range(600):
		await get_tree().physics_frame
		if p2.pose_override == "wave":
			break
	await _shot("h_npc_wave", 20)
	# i. 回家睡覺（門上飄 Z）
	brain.sleep_time = Vector2(30, 30)
	p2.global_position = Vector2(736, 158)
	brain.force("home")
	for _i in range(300):
		await get_tree().physics_frame
		if p2.away:
			break
	await _pose(p1, Vector2(700, 168), Vector2.RIGHT)
	await _shot("i_npc_sleeping", 30)
	# j. 殭屍在外面：宮廟香爐的煙變暗變濃
	brain.release()
	brain.active = false
	p2.set_form(Player.Form.JIANGSHI)
	p2.global_position = Vector2(60, 200)
	await _pose(p1, Vector2(960, 178), Vector2.UP)
	await _shot("j_hint_incense", 30)
	# k. 狼人在外面：教堂的鐘在擺
	p2.set_form(Player.Form.WEREWOLF)
	p2.global_position = Vector2(1040, 200)
	await _pose(p1, Vector2(112, 170), Vector2.UP)
	await _shot("k_hint_bell", 30)
	# l. 被殭屍抓到：嚇住、彈開
	p2.set_form(Player.Form.JIANGSHI)
	await _pose(p1, Vector2(420, 190), Vector2.RIGHT)
	p2.global_position = Vector2(410, 190)
	p2.facing = Vector2.RIGHT
	p1.stun(p2.global_position, p2)
	await _shot("l_caught", 12)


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
