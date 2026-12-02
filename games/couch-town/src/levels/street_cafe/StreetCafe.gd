class_name StreetCafe
extends Node2D

## 灰盒切片 1：一條街（教堂、房子、咖啡廳、宮廟），兩人同屏。
## 驗證：兩人能一起走、一起進店坐下、再各自離開；鏡頭永遠同時框住兩人。
## 單人測試（預設）：P2 由 NpcBrain 控制，鏡頭只跟你。F2 切換單人／雙人，F3 顯示 AI 在做什麼。

signal together_changed(table_id: String, together: bool)
signal p2_ai_changed(on: bool)

## 這個關卡照哪一種玩法的規則跑（Rules 的規則表）。單獨執行＝自由小鎮；
## 夜晚回合、一間一間的場景在自己的 .tscn 裡把這一格改掉。
@export var mode: Rules.Mode = Rules.Mode.FREE_TOWN
## 開場時 P2 由 AI 控制。
@export var p2_ai := true
## F2／F3 由關卡處理；房間模式自己處理 F2，會把這個關掉。
var allow_mode_keys := true

@onready var world: Node2D = $World
@onready var camera: SharedCamera = $SharedCamera
@onready var roof: CafeRoof = $World/Cafe/Roof
@onready var brain: NpcBrain = $NpcBrain

var _together_table := ""


func _enter_tree() -> void:
	# 每次進關卡都把整張規則表套一次：上一個模式的規則不會漏過來，也沒有人需要記得還原
	Rules.use(mode)


func _ready() -> void:
	# 用玩家自己的訊號（狀態切換完成後才發出），不用椅子的 occupied_changed。
	for p in players():
		p.sat_down.connect(_on_seat_changed.unbind(1))
		p.stood_up.connect(_on_seat_changed.unbind(1))
		register(p)
	for node in get_tree().get_nodes_in_group("npc_brains"):
		var b := node as NpcBrain
		b.setup(self, player(b.npc_index), camera)
	set_p2_ai(p2_ai)
	camera.snap_now()


## 鎮民（player_index 3 以後，一定由 AI 控制）。
func townsfolk() -> Array[Player]:
	var out: Array[Player] = []
	for p in players():
		if p.player_index >= 3:
			out.append(p)
	return out


## 測試用：讓鎮民暫時離場（關掉他們的 AI、躲進屋裡）。
func set_townsfolk_enabled(on: bool) -> void:
	for node in get_tree().get_nodes_in_group("npc_brains"):
		var b := node as NpcBrain
		if b.role != "townsfolk" or b.npc == null:
			continue
		b.active = on
		if not on:
			b.release()
			b.npc.set_away(true)
		else:
			b.npc.set_away(false)


## 之後才加進來的角色（例如房間模式生出來的殭屍）也要登記，倒下時才會封進棺材。
func register(p: Player) -> void:
	if not p.died.is_connected(_on_player_died):
		p.died.connect(_on_player_died)


## AI 殭屍被砍倒：封進一口中式棺材（原地），要抬去墓園埋掉，不然會再跳出來。
func spawn_coffin(p: Player) -> Coffin:
	var c := Coffin.new()
	c.jiangshi = p
	c.position = p.global_position
	world.add_child(c)
	p.coffin = c
	return c


## AI 殭屍被砍倒：封進棺材。真人控制的殭屍被砍倒：幾秒後在家門口變回人
## （Rules.players_wake_at_home；一間一間由模式自己把殭屍玩家放回房間，這裡就不管）。
func _on_player_died(p: Player) -> void:
	if p.ai_controlled:
		if p.form == Player.Form.JIANGSHI and p.coffin == null and not p.buried:
			spawn_coffin(p)
		return
	if not Rules.players_wake_at_home:
		return
	await get_tree().create_timer(4.0).timeout
	if is_instance_valid(p) and p.dead and not p.ai_controlled:
		p.revive(Vector2(352, 150) if p.player_index == 1 else NpcBrain.HOME_DOOR)
		camera.snap_now()


func is_p2_ai() -> bool:
	var p := player(2)
	return p != null and p.ai_controlled


## 切換 P2：AI 朋友 ↔ 第二位玩家。切回雙人時把 P2 叫到 P1 旁邊，鏡頭才框得住兩人。
func set_p2_ai(on: bool) -> void:
	var p2 := player(2)
	if p2 == null:
		return
	var p1 := player(1)
	if not on and p2.ai_controlled:
		brain.release()
		if p2.is_sitting():
			p2.stand_up()
		if p2.dead:
			# AI 朋友倒下了（封在棺材裡、或已經被埋）：真人不能接手一個不存在的角色。
			# 還在棺材裡＝現在就破棺而出（照樣是殭屍）；已經埋了＝直接以人的身分回來。
			if p2.coffin != null and is_instance_valid(p2.coffin):
				p2.coffin.open_now()
			else:
				p2.revive(p2.global_position)
		if p1 != null:
			p2.global_position = p1.global_position + Vector2(18, 0)
	elif on and not p2.ai_controlled:
		# AI 不會當道士、醉拳師傅、驅魔人：交給它之前先變回普通人（不然 AI 會一直佔著「全鎮唯一的道士／驅魔人」）
		if p2.form == Player.Form.TAOIST or p2.form == Player.Form.FIGHTER or p2.form == Player.Form.EXORCIST:
			p2.stop_drag()
			p2.set_form(Player.Form.HUMAN)
		brain.take_over()
	p2.ai_controlled = on
	p2.ai_move = Vector2.ZERO
	brain.active = on
	p2_ai_changed.emit(on)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not allow_mode_keys:
		return
	if key.keycode == KEY_F2:
		set_p2_ai(not is_p2_ai())
	elif key.keycode == KEY_F3:
		brain.debug_draw = not brain.debug_draw
		brain.queue_redraw()


func players() -> Array[Player]:
	return camera.players()


func player(index: int) -> Player:
	for p in players():
		if p.player_index == index:
			return p
	return null


func tables() -> Array[CafeTable]:
	var out: Array[CafeTable] = []
	for node in find_children("*", "CafeTable", true, false):
		out.append(node as CafeTable)
	return out


## P1 與 P2 都坐在同一張桌子時回傳該桌 id，否則回傳空字串（鎮民不算）。
func shared_table() -> String:
	var id := ""
	for p in [player(1), player(2)]:
		if p == null:
			return ""
		if not p.is_sitting() or p.seat.table_id == "":
			return ""
		if id == "":
			id = p.seat.table_id
		elif id != p.seat.table_id:
			return ""
	return id


func _on_seat_changed(_player: Player) -> void:
	var id := shared_table()
	if id == _together_table:
		return
	if _together_table != "":
		together_changed.emit(_together_table, false)
	_together_table = id
	for table in tables():
		table.together = table.table_id == id and id != ""
	if id != "":
		together_changed.emit(id, true)
