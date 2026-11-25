extends Node2D

## 開場選單：選一種玩法試試看。上下（W/S、方向鍵）選、E／Enter 開始，或直接按 1／2／3。
## 在任何模式裡按 Esc 都會回到這裡。

const PLAYER := preload("res://src/entities/player/Player.tscn")
const MODES := [
	{"key": "1", "title": "NIGHT ROUNDS", "line": "SOMEONE IS BITTEN. SEAL THEM OR LAST TILL DAWN",
		"scene": "res://src/modes/NightRounds.tscn"},
	{"key": "2", "title": "ROOM BY ROOM", "line": "TAOIST HERO CLEARS THE STREET TO THE TEMPLE",
		"scene": "res://src/modes/RoomByRoom.tscn"},
	{"key": "3", "title": "FREE TOWN", "line": "LIVE IN TOWN. NO GOAL, JUST PLAY",
		"scene": "res://src/levels/street_cafe/StreetCafe.tscn"},
]

var selected := 0
var _stars: Array[Vector2] = []


func _ready() -> void:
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


func _process(_delta: float) -> void:
	for a in [&"p1_up", &"p2_up", &"ui_up"]:
		if Input.is_action_just_pressed(a):
			selected = (selected + MODES.size() - 1) % MODES.size()
	for a in [&"p1_down", &"p2_down", &"ui_down"]:
		if Input.is_action_just_pressed(a):
			selected = (selected + 1) % MODES.size()
	for a in [&"p1_interact", &"p2_interact", &"ui_accept"]:
		if Input.is_action_just_pressed(a):
			start(selected)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		match key.keycode:
			KEY_1, KEY_KP_1:
				start(0)
			KEY_2, KEY_KP_2:
				start(1)
			KEY_3, KEY_KP_3:
				start(2)


func start(index: int) -> void:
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
