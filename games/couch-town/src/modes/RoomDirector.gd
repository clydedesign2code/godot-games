extends Node

## 房間模式（參考 Crawl 一間一間推進）：同一條街切成三個房間，由西（教堂）往東（宮廟）。
## 你一開始就是道士英雄（三條命、三張符、桃木劍）。每個房間都有殭屍，全部砍倒後木柵欄打開；
## 走進下一間時背後的柵欄會關上、鏡頭鎖在新房間。最後一間清空後走到宮廟香爐前就過關。
## 單人時殭屍都由 AI 控制，被抓到扣一條命，命用完重來。
## 雙人（F2）：P2 是殭屍；P2 咬到英雄、咬痕發作就換邊——P2 變成道士英雄、你變成殭屍。
##
## 2026-12-01 參考 Crawl 但改成我們自己的版本（用戶同意做 #1 #2 #3、不做「等級傳送門」「多人操控 Boss」）：
##   咬痕：英雄被咬不會馬上扣命／換邊，而是 6 秒後發作；這段時間按互動鍵對自己貼一張符就沒事。
##        符也是用來定住殭屍的，所以每次被咬都要選：救自己，還是留著封殭屍。
##   怨氣：英雄每砍倒一隻殭屍，怨氣 +1，所有殭屍跳得更快（英雄越順，殭屍越兇）；英雄被咬發作時怨氣 -2。
##   選怪物：P2 殭屍被砍倒、等待回來的時候，可以花 3 點怨氣改當狼人（跑得快、但 12 秒後變回殭屍，
##          被桃木劍砍一下也會打回殭屍）。

const PLAYER := preload("res://src/entities/player/Player.tscn")
const ROOMS := [Rect2(0, 0, 363, 240), Rect2(363, 0, 363, 240), Rect2(726, 0, 362, 240)]
const JIANGSHI_PER_ROOM := [1, 2, 3]
const GATE_TOP := 146.0
const GATE_BOTTOM := 224.0
## 怨氣：每點讓殭屍跳快多少（最多 MAX_RAGE_BOOST）。
const RAGE_SPEED := 0.08
const MAX_RAGE_BOOST := 0.4
const RAGE_LOST_ON_TURN := 2
## P2 回來時改當狼人要花幾點怨氣、狼人能維持幾秒。
const WOLF_COST := 3
const WOLF_TIME := 12.0
const GHOST_RESPAWN := 3.0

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
var rage := 0
## P2 等待回來時選的怪物；狼人剩幾秒變回殭屍。
var ghost_pick: Player.Form = Player.Form.JIANGSHI
var _wolf_left := -1.0
var _base_hop := 90.0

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
	_base_hop = hero.hop_speed
	for p in [hero, p2]:
		(p as Player).caught.connect(_on_caught)
		(p as Player).died.connect(_on_player_died)
		(p as Player).bite_took_hold.connect(_on_bite_took_hold)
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
	_apply_rage()
	if two_player:
		_place_ghost()


func room_monsters_left() -> int:
	var n := 0
	for m in monsters:
		if is_instance_valid(m) and not m.dead:
			n += 1
	return n


func _on_monster_died(_p: Player) -> void:
	_add_rage(1)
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

## 英雄被咬：先不扣命，咬痕 6 秒後才發作（見 Player.bite）；期間對自己貼符就沒事。
func _on_caught(p: Player, by: Player) -> void:
	if p != hero or state in ["win", "lost"] or by == null:
		return
	if hero.is_bitten():
		return
	hero.bite(by)
	if hero.talismans > 0:
		_say("BITTEN! E: TALISMAN ON YOURSELF", 2.5)
	else:
		_say("BITTEN! NO TALISMANS LEFT", 2.5)


## 咬痕發作：被 P2 咬的就換邊，被 AI 殭屍咬的就扣一條命。殭屍的怨氣也消一點。
func _on_bite_took_hold(p: Player, by: Player) -> void:
	if p != hero or state in ["win", "lost"]:
		return
	_add_rage(-RAGE_LOST_ON_TURN)
	if two_player and by == ghost and ghost != null and not ghost.dead:
		swap_roles()
		return
	lives -= 1
	if lives <= 0:
		state = "lost"
		_say("", 0.0)
	else:
		_say("THE BITE TOOK HOLD. %d LIVES LEFT" % lives, 2.0)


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
	_wolf_left = -1.0
	swaps += 1
	_apply_rage()
	_say("P%d IS THE HERO NOW!" % hero.player_index, 2.5)


func _on_player_died(p: Player) -> void:
	if p == ghost:
		_ghost_respawn = GHOST_RESPAWN
		_wolf_left = -1.0
		ghost_pick = Player.Form.JIANGSHI


# ─── 怨氣 ───

func _add_rage(n: int) -> void:
	var before := rage
	rage = maxi(0, rage + n)
	_apply_rage()
	if rage > before and state == "fight":
		_say("RAGE %d: JIANGSHI HOP FASTER" % rage, 1.8)


func rage_boost() -> float:
	return minf(MAX_RAGE_BOOST, rage * RAGE_SPEED)


## 所有殭屍（AI 跟 P2）照怨氣調跳躍速度。
func _apply_rage() -> void:
	var hop := _base_hop * (1.0 + rage_boost())
	for m in monsters:
		if is_instance_valid(m):
			m.hop_speed = hop
	if ghost != null:
		ghost.hop_speed = hop
	if hero != null:
		hero.hop_speed = _base_hop


## P2 等著回來時：左右鍵選殭屍或狼人（狼人要夠怨氣）。
func _tick_ghost_pick() -> void:
	if Input.is_action_just_pressed(&"p2_left") or Input.is_action_just_pressed(&"p2_right"):
		if ghost_pick == Player.Form.JIANGSHI and rage >= WOLF_COST:
			ghost_pick = Player.Form.WEREWOLF
		else:
			ghost_pick = Player.Form.JIANGSHI


func ghost_waiting() -> bool:
	return two_player and ghost != null and ghost.dead and _ghost_respawn > 0.0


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
		_say("P2 IS A JIANGSHI. BITE THE HERO TO SWAP!", 2.5)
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
		_wolf_left = -1.0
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
		if ghost_pick == Player.Form.WEREWOLF and rage >= WOLF_COST:
			rage -= WOLF_COST
			ghost.set_form(Player.Form.WEREWOLF)
			_wolf_left = WOLF_TIME
			_say("P2 COMES BACK AS A WEREWOLF!", 2.0)
		else:
			ghost.set_form(Player.Form.JIANGSHI)
		ghost_pick = Player.Form.JIANGSHI
		_apply_rage()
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
	if ghost_waiting():
		_tick_ghost_pick()
	if _wolf_left > 0.0 and ghost != null:
		_wolf_left -= delta
		if _wolf_left <= 0.0 or ghost.form != Player.Form.WEREWOLF:
			_wolf_left = -1.0
			if ghost.form == Player.Form.WEREWOLF and not ghost.dead:
				ghost.set_form(Player.Form.JIANGSHI)
				_say("THE WEREWOLF FADES BACK TO A JIANGSHI", 1.8)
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
	var p2_line := "P2  ARROWS  BITE THE HERO TO SWAP" if two_player else "F2  P2 JOINS AS A JIANGSHI"
	return ["WASD  Q SWORD  E SEAL  SPACE HOLD BREATH", p2_line, "BITTEN? E: TALISMAN ON YOURSELF"]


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
	if rage > 0:
		PixelFont.draw_text(hud, Vector2(156, 10), "RAGE %d" % rage, Palette.VERMILION, Palette.INK)
	if hero.is_bitten():
		# 咬痕倒數：面板下面一條青色的條，越短越危險
		var left := hero.bite_left() / Player.BITE_TURN
		hud.draw_rect(Rect2(130, 16, 60, 9), Color(Palette.INK, 0.75))
		hud.draw_rect(Rect2(132, 22, 56.0 * left, 2), Palette.SICK)
		var bt := "BITE %dS" % int(ceil(hero.bite_left()))
		PixelFont.draw_text(hud, Vector2(floorf(160 - PixelFont.text_width(bt) / 2.0), 17), bt, Palette.SICK, Palette.INK)
	if ghost_waiting():
		var pick := "WEREWOLF" if ghost_pick == Player.Form.WEREWOLF else "JIANGSHI"
		var line := "P2 BACK IN %d  < %s >" % [int(ceil(_ghost_respawn)), pick]
		var sub := "LEFT/RIGHT: WEREWOLF COSTS %d RAGE" % WOLF_COST if rage >= WOLF_COST else "WEREWOLF NEEDS %d RAGE" % WOLF_COST
		hud.draw_rect(Rect2(0, 136, w, 19), Color(Palette.INK, 0.7))
		PixelFont.draw_text(hud, Vector2(floorf((w - PixelFont.text_width(line)) / 2.0), 138), line, Palette.PAPER, Palette.INK)
		PixelFont.draw_text(hud, Vector2(floorf((w - PixelFont.text_width(sub)) / 2.0), 146), sub, Palette.MUSTARD, Palette.INK)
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
