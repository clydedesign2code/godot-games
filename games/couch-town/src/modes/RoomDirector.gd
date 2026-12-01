extends Node

## 房間模式（參考 Crawl 一間一間推進）：同一條街切成三個房間，由西（教堂）往東（宮廟）。
## 你一開始就是道士英雄（三條命、三張符、桃木劍）。每個房間都有殭屍，全部砍倒後木柵欄打開；
## 走進下一間時背後的柵欄會關上、鏡頭鎖在新房間。最後一間清空後走到宮廟香爐前就過關。
## 單人時殭屍都由 AI 控制，被抓到扣一條命，命用完重來。
## 雙人（F2）：P2 是殭屍；P2 碰到英雄就換邊——P2 變成道士英雄、你變成殭屍（Crawl 的「打倒英雄的人變成英雄」）。

const PLAYER := preload("res://src/entities/player/Player.tscn")
const ROOMS := [Rect2(0, 0, 363, 240), Rect2(363, 0, 363, 240), Rect2(726, 0, 362, 240)]
const JIANGSHI_PER_ROOM := [1, 2, 3]
const GATE_TOP := 146.0
const GATE_BOTTOM := 224.0

@export var lives := 3

@onready var level: StreetCafe = $StreetCafe
@onready var hud: Control = $Hud/Panel

var room := 0
## fight＝還有殭屍；open＝柵欄開了、往右走；temple＝最後一間清空、去香爐；win／lost
var state := "fight"
var hero: Player
var ghost: Player = null
var two_player := false
var monsters: Array[Player] = []
var swaps := 0
var _gates := {}
var _message := ""
var _message_t := 0.0
var _ghost_respawn := -1.0
var _over_t := 0.0

## 過關／失敗後要等這麼久才能按「再玩一次」（免得手上正在按的鍵把結果跳掉）。
const RESULT_LOCK := 1.2


## 這個模式的規則（不能自己變身、不能上香變回人…）不寫在這裡：
## RoomByRoom.tscn 把關卡的 mode 設成 ROOMS，關卡進場時照 Rules 的規則表套用。
func _ready() -> void:
	level.allow_mode_keys = false
	hud.draw.connect(_draw_hud)
	call_deferred("_begin")


func _begin() -> void:
	level.set_townsfolk_enabled(false)
	var p2 := level.player(2)
	level.brain.active = false
	level.brain.release()
	p2.ai_controlled = true
	p2.set_away(true)
	hero = level.player(1)
	hero.set_form(Player.Form.TAOIST)
	hero.global_position = Vector2(60, 190)
	hero.facing = Vector2.RIGHT
	for p in [hero, p2]:
		(p as Player).caught.connect(_on_caught)
		(p as Player).died.connect(_on_player_died)
	level.camera.bounds = ROOMS[0]
	level.camera.snap_now()
	_close_gate(ROOMS[0].end.x)
	_close_gate(ROOMS[1].end.x)
	_close_gate(ROOMS[2].end.x)   # 地圖東邊多了墓園；房間模式不開放
	_spawn_room(0)
	_say("ROOM 1: CUT DOWN JIANGSHI. SWORD BREAKS SEALS", 3.0)


# ─── 房間與柵欄 ───

func _close_gate(x: float) -> void:
	if _gates.has(x):
		return
	var segs: Array = []
	var y := GATE_TOP + Barricade.SEG
	while y <= GATE_BOTTOM + 0.1:
		var b := Barricade.new()
		b.position = Vector2(x, y)
		level.world.add_child(b)
		segs.append(b)
		y += Barricade.SEG
	_gates[x] = segs


func _open_gate(x: float) -> void:
	if not _gates.has(x):
		return
	for b in _gates[x]:
		if is_instance_valid(b):
			(b as Barricade).open()
	_gates.erase(x)


func gate_closed(x: float) -> bool:
	return _gates.has(x)


func _spawn_room(i: int) -> void:
	var r: Rect2 = ROOMS[i]
	var ys := [178.0, 198.0, 188.0]
	for k in range(JIANGSHI_PER_ROOM[i]):
		var p := PLAYER.instantiate() as Player
		p.player_index = 3 + (k + i) % 3
		p.position = Vector2(r.position.x + r.size.x * 0.6 + k * 34.0, ys[k])
		level.world.add_child(p)
		level.register(p)
		p.ai_controlled = true
		p.set_form(Player.Form.JIANGSHI)
		p.facing = Vector2.LEFT
		var brain := NpcBrain.new()
		brain.role = "townsfolk"
		brain.npc_index = p.player_index
		brain.react = false
		brain.roam_rect = r
		level.add_child(brain)
		brain.setup(level, p, level.camera)
		brain.force("prowl")
		p.died.connect(_on_monster_died)
		monsters.append(p)
	if two_player:
		_place_ghost()


func room_monsters_left() -> int:
	var n := 0
	for m in monsters:
		if is_instance_valid(m) and not m.dead:
			n += 1
	return n


func _on_monster_died(_p: Player) -> void:
	if room_monsters_left() > 0:
		return
	if room < ROOMS.size() - 1:
		state = "open"
		_open_gate(ROOMS[room].end.x)
		level.camera.bounds = ROOMS[room].merge(ROOMS[room + 1])
		_say("THE WAY EAST IS OPEN", 2.5)
	else:
		state = "temple"
		_say("ALL CLEAR! WALK TO THE TEMPLE INCENSE", 3.0)


func _enter_room(i: int) -> void:
	room = i
	state = "fight"
	monsters = monsters.filter(func(m: Player) -> bool: return is_instance_valid(m) and not m.dead)
	level.camera.bounds = ROOMS[i]
	_close_gate(ROOMS[i - 1].end.x)
	_spawn_room(i)
	_say("ROOM %d" % (i + 1), 2.0)


# ─── 英雄、殭屍玩家、換邊 ───

func _on_caught(p: Player, by: Player) -> void:
	if p != hero or state in ["win", "lost"]:
		return
	if two_player and by == ghost:
		swap_roles()
		return
	lives -= 1
	if lives <= 0:
		state = "lost"
		_say("", 0.0)
	else:
		_say("OUCH! %d LIVES LEFT" % lives, 2.0)


## 殭屍玩家碰到英雄：兩人換邊（英雄的符咒數一起交接）。
func swap_roles() -> void:
	var talismans := hero.talismans
	var old_hero := hero
	var old_ghost := ghost
	old_hero.set_form(Player.Form.JIANGSHI)
	old_ghost.set_form(Player.Form.TAOIST)
	old_ghost.talismans = talismans
	hero = old_ghost
	ghost = old_hero
	swaps += 1
	_say("P%d IS THE HERO NOW!" % hero.player_index, 2.5)


func _on_player_died(p: Player) -> void:
	if p == ghost:
		_ghost_respawn = 3.0


func set_two_player(on: bool) -> void:
	two_player = on
	var p2 := level.player(2)
	if on:
		ghost = p2
		p2.ai_controlled = false
		p2.set_away(false)
		if p2.form != Player.Form.TAOIST:
			p2.set_form(Player.Form.JIANGSHI)
		_place_ghost()
		_say("P2 IS A JIANGSHI. CATCH THE HERO TO SWAP!", 2.5)
	else:
		if hero == p2:
			# P2 正在當英雄：把英雄還給 P1（P1 剛好被砍倒也一樣，就在英雄現在的位置回來）
			var t := p2.talismans
			var p1 := level.player(1)
			if p1.dead:
				p1.revive(p2.global_position)
			p1.set_form(Player.Form.TAOIST)
			p1.talismans = t
			hero = p1
		ghost = null
		_ghost_respawn = -1.0
		p2.ai_controlled = true
		p2.set_away(true)
		p2.set_form(Player.Form.HUMAN)
	level.p2_ai_changed.emit(not on)


func _place_ghost() -> void:
	if ghost == null:
		return
	var r: Rect2 = ROOMS[room]
	if ghost.dead:
		ghost.revive(Vector2(r.end.x - 24, 192))
		ghost.set_form(Player.Form.JIANGSHI)
	ghost.global_position = Vector2(r.end.x - 24, 192)
	ghost.velocity = Vector2.ZERO
	level.camera.snap_now()


# ─── 每幀 ───

func _physics_process(delta: float) -> void:
	hud.queue_redraw()
	if hero == null:
		return
	_message_t = maxf(0.0, _message_t - delta)
	if state in ["win", "lost"]:
		_over_t += delta
	if state == "open" and room < ROOMS.size() - 1 and hero.global_position.x > ROOMS[room].end.x + 24.0:
		_enter_room(room + 1)
	if state == "temple":
		var censer := level.get_node("World/Censer") as Node2D
		if hero.global_position.distance_to(censer.global_position + Vector2(0, 9)) < 24.0:
			state = "win"
	if _ghost_respawn > 0.0:
		_ghost_respawn -= delta
		if _ghost_respawn <= 0.0 and two_player:
			_place_ghost()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F2 and state not in ["win", "lost"]:
		set_two_player(not two_player)
	elif can_continue() and key.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
		get_tree().reload_current_scene()


func can_continue() -> bool:
	return state in ["win", "lost"] and _over_t >= RESULT_LOCK


## 底部操作提示（ControlsHint 會來問）。
func controls_lines() -> Array:
	var p2_line := "P2  ARROWS  CATCH THE HERO TO SWAP" if two_player else "F2  P2 JOINS AS A JIANGSHI"
	return ["WASD  Q SWORD  E SEAL  SPACE HOLD BREATH", p2_line, "CLEAR THE ROOM, GO EAST"]


func _say(text: String, seconds: float) -> void:
	_message = text
	_message_t = seconds


func _draw_hud() -> void:
	if hero == null:
		return
	var w := 320.0
	hud.draw_rect(Rect2(110, 2, 100, 13), Color(Palette.INK, 0.75))
	PixelFont.draw_text(hud, Vector2(114, 4), "ROOM %d/%d" % [room + 1, ROOMS.size()], Palette.MUSTARD, Palette.INK)
	for i in range(3):
		var hx := 160 + i * 8
		var col := Palette.LANTERN if i < lives else Color(Palette.INK_SOFT, 0.8)
		hud.draw_rect(Rect2(hx, 5, 2, 2), col)
		hud.draw_rect(Rect2(hx + 3, 5, 2, 2), col)
		hud.draw_rect(Rect2(hx, 6, 5, 2), col)
		hud.draw_rect(Rect2(hx + 1, 8, 3, 1), col)
		hud.draw_rect(Rect2(hx + 2, 9, 1, 1), col)
	PixelFont.draw_text(hud, Vector2(186, 4), "x%d" % room_monsters_left(), Palette.JS_SKIN, Palette.INK)
	PixelFont.draw_text(hud, Vector2(114, 10), "HERO P%d" % hero.player_index, Palette.player_colors(hero.player_index)[0], Palette.INK)
	if _message_t > 0.0 and _message != "":
		hud.draw_rect(Rect2(0, 40, w, 13), Color(Palette.INK, 0.7))
		PixelFont.draw_text(hud, Vector2(floorf((w - PixelFont.text_width(_message)) / 2.0), 44), _message, Palette.PAPER, Palette.INK)
	if state == "win" or state == "lost":
		var head := "THE TEMPLE IS SAFE!" if state == "win" else "THE HERO FELL"
		hud.draw_rect(Rect2(0, 66, w, 44), Color(Palette.INK, 0.8))
		PixelFont.draw_text(hud, Vector2(floorf((w - PixelFont.text_width_scaled(head, 2)) / 2.0), 72), head, Palette.MUSTARD, Palette.VERMILION_DARK, 2)
		if can_continue():
			var line := "E / ENTER  PLAY AGAIN    ESC  MENU"
			PixelFont.draw_text(hud, Vector2(floorf((w - PixelFont.text_width(line)) / 2.0), 94), line, Palette.PAPER, Palette.INK)
