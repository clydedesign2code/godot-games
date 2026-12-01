extends Node2D

## 開場選單：四個輸入槽都能選擇，或直接按主鍵盤 1／2／3／4。
## 在任何模式裡按 Esc 都會回到這裡。

const PLAYER := preload("res://src/entities/player/Player.tscn")
const MODES := [
	{"key": "1", "title": "NIGHT ROUNDS", "line": "SEAL THEM OR LAST TILL DAWN",
		"scene": "res://src/modes/NightRounds.tscn"},
	{"key": "2", "title": "ROOM BY ROOM", "line": "CLEAR THE STREET TO THE TEMPLE",
		"scene": "res://src/modes/RoomByRoom.tscn"},
	{"key": "3", "title": "FREE TOWN", "line": "LIVE IN TOWN. NO GOAL, JUST PLAY",
		"scene": "res://src/levels/street_cafe/StreetCafe.tscn"},
	{"key": "4", "title": "GHOST PARTY", "line": "4 PLAYERS. DIE, POSSESS, PUSH",
		"scene": "res://src/modes/GhostParty.tscn"},
]

var selected := 0
var _stars: Array[Vector2] = []


func _ready() -> void:
	# 四人試作可能保留 P1/P2 為鍵盤；返回選單恢復一般分配，舊模式仍從 P1/P2 用手把。
	PlayerControls.reset_devices()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(40):
		_stars.append(Vector2(rng.randi_range(0, 319), rng.randi_range(0, 70)))
	_spawn(Vector2(40, 150), Player.Form.TAOIST, Vector2.RIGHT, "idle", 1)
	_spawn(Vector2(282, 150), Player.Form.JIANGSHI, Vector2.LEFT, "js_stand", 3)


func _spawn(pos: Vector2, f: Player.Form, face: Vector2, pose: String, index: int) -> void:
	var p := PLAYER.instantiate() as Player
	p.player_index = index
	p.position = pos
	add_child(p)
	p.set_physics_process(false)
	p.form = f
	p.facing = face
	p.pose_override = pose
	p.pose_time = 0.0


var _starting := false


func _process(_delta: float) -> void:
	# 一個實體方向鍵可能同時匹配 p2_down 和 ui_down；先合併成一次意圖。
	var up := _pressed_any("up", &"ui_up")
	var down := _pressed_any("down", &"ui_down")
	if up != down:
		selected = posmod(selected + (1 if down else -1), MODES.size())
	if _pressed_any("interact", &"ui_accept"):
		start(selected)
	queue_redraw()


func _pressed_any(verb: String, fallback: StringName) -> bool:
	if Input.is_action_just_pressed(fallback):
		return true
	for slot in range(1, PlayerControls.PLAYER_COUNT + 1):
		if Input.is_action_just_pressed(PlayerControls.action(slot, verb)):
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		match key.keycode:
			KEY_1:
				start(0)
			KEY_2:
				start(1)
			KEY_3:
				start(2)
			KEY_4:
				start(3)


## Enter 同時是 P2 互動鍵和選單確認鍵，同一幀會呼叫兩次；只換一次場景。
func start(index: int) -> void:
	if _starting or not is_inside_tree():
		return
	_starting = true
	get_tree().change_scene_to_file(MODES[index]["scene"])


func _draw() -> void:
	# 夜空、星星、遠方的教堂與宮廟剪影
	draw_rect(Rect2(0, 0, 320, 180), Palette.INK)
	draw_rect(Rect2(0, 60, 320, 120), Palette.INK_SOFT.lerp(Palette.INK, 0.4))
	for st in _stars:
		draw_rect(Rect2(st, Vector2(1, 1)), Color(Palette.PAPER, 0.6))
	var sil := Palette.INK
	draw_rect(Rect2(10, 112, 70, 40), sil)
	draw_rect(Rect2(36, 84, 16, 30), sil)
	draw_colored_polygon(PackedVector2Array([Vector2(36, 84), Vector2(52, 84), Vector2(44, 70)]), sil)
	draw_rect(Rect2(43, 64, 2, 7), Palette.MUSTARD_DARK)
	draw_rect(Rect2(41, 66, 6, 2), Palette.MUSTARD_DARK)
	draw_rect(Rect2(236, 118, 76, 34), sil)
	draw_rect(Rect2(230, 112, 88, 6), sil)
	draw_rect(Rect2(226, 108, 6, 6), sil)
	draw_rect(Rect2(316, 108, 4, 6), sil)
	for lx in [252, 296]:
		PixelArt.ellipse(self, Rect2(lx - 3, 120, 6, 7), Palette.LANTERN)
	draw_rect(Rect2(0, 152, 320, 28), Palette.ROAD_DARK)
	draw_rect(Rect2(0, 152, 320, 1), Palette.STONE_DARK)
	PixelArt.ellipse(self, Rect2(268, 14, 18, 18), Palette.PAPER)
	PixelArt.ellipse(self, Rect2(273, 12, 16, 16), Palette.INK)
	# 標題
	var title := "COUCH TOWN"
	PixelFont.draw_text(self, Vector2(floorf((320 - PixelFont.text_width_scaled(title, 3)) / 2.0), 16), title, Palette.MUSTARD, Palette.INK_SOFT, 3)
	var sub := "PICK A WAY TO PLAY"
	PixelFont.draw_text(self, Vector2(floorf((320 - PixelFont.text_width(sub)) / 2.0), 38), sub, Palette.STONE_LIGHT)
	# 選項
	for i in range(MODES.size()):
		var m: Dictionary = MODES[i]
		var y := 56 + i * 24
		var on := i == selected
		var box := Rect2(64, y - 3, 192, 20)
		draw_rect(box, Color(Palette.INK, 0.85) if on else Color(Palette.INK, 0.5))
		if on:
			draw_rect(Rect2(box.position, Vector2(box.size.x, 1)), Palette.MUSTARD)
			draw_rect(Rect2(box.position.x, box.end.y - 1, box.size.x, 1), Palette.MUSTARD)
			draw_rect(Rect2(58, y + 1, 3, 5), Palette.MUSTARD)
		var label := "%s  %s" % [m["key"], m["title"]]
		PixelFont.draw_text(self, Vector2(70, y), label, Palette.PAPER if on else Palette.STONE, Palette.INK, 1)
		PixelFont.draw_text(self, Vector2(70, y + 8), m["line"], Palette.MUSTARD if on else Palette.STONE_DARK)
	var help := "W/S OR ARROWS  E/ENTER START  ESC IN GAME: BACK HERE"
	PixelFont.draw_text(self, Vector2(floorf((320 - PixelFont.text_width(help)) / 2.0), 170), help, Palette.STONE)
