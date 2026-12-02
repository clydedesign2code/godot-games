@tool
class_name Graveyard
extends Node2D

## 宮廟東邊、出了鎮的山坡墓園：幾座台灣傳統墓（墓龜、墓手、墓碑、供桌）、一座后土小石碑，
## 和幾個挖好的空墓穴。把棺材抬到空墓穴旁按互動就能埋掉。
## 埋好的墓穴會變成新墳：土堆＋木牌＋一條封條。
## 埋葬淨化（用戶 2026-12-01，Rules.buried_rise）：埋了 rise_time 秒，殭屍被土地淨化，從墳裡出來變回正常人，
## 墓穴空出來可以再埋。快出來前墳會抖、封條發金光。自由小鎮、夜晚回合有；一間一間沒有（墓園不開放）。
## 原點在墓園前緣中央（跟人行道同一條線）；座標都是相對原點。

## 舊墓的位置（擋路）。
@export var old_tombs: Array[Vector2] = [Vector2(-62, -74), Vector2(0, -88), Vector2(62, -74)]
## 空墓穴的位置。
@export var plots: Array[Vector2] = [Vector2(-48, -42), Vector2(48, -42), Vector2(-48, -12), Vector2(48, -12)]
## 抬著棺材離墓穴多近才埋得下去。
@export var bury_reach := 22.0
## 埋多久會變回人出來（秒）。Agent 定的預設，待試玩調整。
@export var rise_time := 25.0
## 快出來前幾秒開始有動靜（墳在抖、封條發光）。
const STIR_TIME := 5.0
const RISE_FX := 0.8

signal rose(player: Player, plot: int)

var filled: Array[bool] = []
## 埋葬對象重新在家醒來後，空出的墓穴可再使用；不累積無上限的墓穴。
var _occupants: Array[WeakRef] = []
## 每個墓穴埋了多久；剛有人出來的墓穴冒金煙的剩餘時間。
var _buried_for: Array[float] = []
var _rise_fx: Array[float] = []


func _ready() -> void:
	z_index = -4
	filled.resize(plots.size())
	filled.fill(false)
	_occupants.resize(plots.size())
	_buried_for.resize(plots.size())
	_buried_for.fill(0.0)
	_rise_fx.resize(plots.size())
	_rise_fx.fill(0.0)
	if Engine.is_editor_hint():
		return
	add_to_group("graveyard")
	# 舊墓擋路：每座一塊碰撞（墓手＋墓碑的底）
	for t in old_tombs:
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(26, 8)
		shape.shape = box
		body.position = t + Vector2(0, -4)
		body.add_child(shape)
		add_child(body)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	for i in range(_rise_fx.size()):
		if _rise_fx[i] > 0.0:
			_rise_fx[i] = maxf(0.0, _rise_fx[i] - delta)
			queue_redraw()
	for i in range(_occupants.size()):
		if not filled[i] or _occupants[i] == null:
			continue
		var occupant := _occupants[i].get_ref() as Player
		if Rules.buried_rise and occupant != null and occupant.dead and occupant.buried:
			_buried_for[i] += delta
			if _buried_for[i] >= rise_time - STIR_TIME:
				queue_redraw()
			if _buried_for[i] >= rise_time:
				_rise(i, occupant)
		if occupant == null or not occupant.dead or not occupant.buried:
			filled[i] = false
			_occupants[i] = null
			queue_redraw()


func plot_global(i: int) -> Vector2:
	return to_global(plots[i])


## 離 pos 最近、還空著、在 reach 內的墓穴；沒有就回傳 -1。
func nearest_free_plot(pos: Vector2, reach: float = -1.0) -> int:
	var r := bury_reach if reach < 0.0 else reach
	var best := -1
	var best_d := r
	for i in range(plots.size()):
		if filled[i]:
			continue
		var d := pos.distance_to(plot_global(i))
		if d < best_d:
			best = i
			best_d = d
	return best


## 不限距離，最近的空墓穴（給 AI 找路用）。
func any_free_plot(pos: Vector2) -> int:
	return nearest_free_plot(pos, INF)


func fill(i: int, occupant: Player = null) -> void:
	if i >= 0 and i < filled.size():
		filled[i] = true
		_buried_for[i] = 0.0
		_occupants[i] = weakref(occupant) if occupant != null else null
		queue_redraw()


func free_plots() -> int:
	return filled.count(false)


## 這個墓穴還要幾秒才會有人出來（沒埋人或規則沒開就是 -1）。
func rise_left(i: int) -> float:
	if not Rules.buried_rise or i < 0 or i >= filled.size() or not filled[i] or _occupants[i] == null:
		return -1.0
	return maxf(0.0, rise_time - _buried_for[i])


## 淨化完成：殭屍變回正常人，站在墳前；墓穴下一幀就空出來（occupant 不再是 dead）。
func _rise(i: int, p: Player) -> void:
	p.revive(plot_global(i) + Vector2(0, 8))
	p.facing = Vector2.DOWN
	_buried_for[i] = 0.0
	_rise_fx[i] = RISE_FX
	queue_redraw()
	rose.emit(p, i)


func _draw() -> void:
	# 墓園地面：比較乾的草、碎石小路
	var dry := Palette.GRASS.lerp(Palette.HONEY_DARK, 0.22)
	draw_rect(Rect2(-86, -106, 172, 106), dry)
	# 邊緣不規則地融進草地
	for i in range(0, 184, 4):
		var v := PixelArt.hash2(i, 7, 43)
		draw_rect(Rect2(-92 + i, -112 + (v % 7), 4, 6 - (v % 7) + 1), dry)
		draw_rect(Rect2(-92 + (v % 6), -106 + i * 0.55, 6 - (v % 6), 4), dry)
		draw_rect(Rect2(86, -106 + i * 0.55, (v >> 3) % 6 + 1, 4), dry)
	for i in range(28):
		var v := PixelArt.hash2(i, 3, 41)
		draw_rect(Rect2(-88 + (v % 176), -108 + ((v >> 2) % 100), 2, 1), Palette.GRASS_DARK)
	draw_rect(Rect2(-6, -20, 12, 20), Palette.STONE)
	draw_rect(Rect2(-66, -24, 132, 6), Palette.STONE)
	for x in range(-64, 64, 6):
		draw_rect(Rect2(x, -24, 1, 6), Palette.STONE_DARK)
	for y in range(-20, 0, 5):
		draw_rect(Rect2(-6, y, 12, 1), Palette.STONE_DARK)
	# 后土（土地公）小石碑
	_draw_houtu(Vector2(-84, -48))
	for t in old_tombs:
		_draw_tomb(t)
	for i in range(plots.size()):
		if filled[i]:
			_draw_new_grave(plots[i], _stir(i))
		else:
			_draw_open_plot(plots[i])
		if _rise_fx[i] > 0.0:
			_draw_rise_puff(plots[i], 1.0 - _rise_fx[i] / RISE_FX)


## 快出來了：0（還早）到 1（就要出來）。
func _stir(i: int) -> float:
	if Engine.is_editor_hint() or not Rules.buried_rise or i >= _buried_for.size():
		return 0.0
	return clampf((_buried_for[i] - (rise_time - STIR_TIME)) / STIR_TIME, 0.0, 1.0)


## 台灣傳統墓：後面是長草的墓龜（土丘），前面一圈石砌墓手，中間墓碑，最前面供桌與兩炷香。
func _draw_tomb(c: Vector2) -> void:
	PixelArt.ellipse(self, Rect2(c.x - 13, c.y - 22, 26, 14), Palette.LEAF_DARK)
	PixelArt.ellipse(self, Rect2(c.x - 11, c.y - 22, 20, 10), Palette.LEAF)
	draw_rect(Rect2(c.x - 6, c.y - 20, 4, 2), Palette.LEAF_LIGHT)
	# 墓手（左右兩道弧形石牆）
	for side in [-1, 1]:
		for k in range(5):
			var x: float = c.x + side * (9 + k)
			var y := c.y - 12 + k * 2
			draw_rect(Rect2(x - 1, y, 3, 3), Palette.STONE_DARK)
			draw_rect(Rect2(x - 1, y, 3, 1), Palette.STONE_LIGHT)
	draw_rect(Rect2(c.x - 9, c.y - 13, 18, 4), Palette.STONE)
	draw_rect(Rect2(c.x - 9, c.y - 13, 18, 1), Palette.STONE_HL)
	# 墓碑（紅字）
	draw_rect(Rect2(c.x - 4, c.y - 18, 8, 10), Palette.INK_SOFT)
	draw_rect(Rect2(c.x - 3, c.y - 17, 6, 9), Palette.STONE_LIGHT)
	draw_rect(Rect2(c.x - 5, c.y - 19, 10, 2), Palette.STONE_DARK)
	for k in range(3):
		draw_rect(Rect2(c.x - 2 + k * 2, c.y - 15, 1, 5), Palette.VERMILION)
	# 供桌與香
	draw_rect(Rect2(c.x - 7, c.y - 7, 14, 3), Palette.STONE)
	draw_rect(Rect2(c.x - 7, c.y - 7, 14, 1), Palette.STONE_HL)
	draw_rect(Rect2(c.x - 7, c.y - 4, 14, 1), Palette.STONE_DARK)
	draw_rect(Rect2(c.x - 2, c.y - 11, 1, 4), Palette.VERMILION)
	draw_rect(Rect2(c.x + 1, c.y - 11, 1, 4), Palette.VERMILION)
	draw_rect(Rect2(c.x - 2, c.y - 12, 1, 1), Palette.TILE_LIGHT)
	draw_rect(Rect2(c.x + 1, c.y - 12, 1, 1), Palette.TILE_LIGHT)


func _draw_open_plot(c: Vector2) -> void:
	# 挖好的空墓穴＋旁邊一堆土＋插著的鏟子
	PixelArt.ellipse(self, Rect2(c.x - 11, c.y - 6, 22, 9), Palette.WOOD_DARK)
	PixelArt.ellipse(self, Rect2(c.x - 9, c.y - 5, 18, 6), Palette.INK_SOFT)
	PixelArt.ellipse(self, Rect2(c.x + 9, c.y - 8, 10, 7), Palette.HONEY_DARK)
	PixelArt.ellipse(self, Rect2(c.x + 10, c.y - 8, 7, 4), Palette.HONEY)
	draw_rect(Rect2(c.x + 15, c.y - 15, 1, 8), Palette.WOOD)
	draw_rect(Rect2(c.x + 14, c.y - 9, 3, 3), Palette.STONE_DARK)


func _draw_new_grave(c: Vector2, stir: float = 0.0) -> void:
	# 新墳：土堆、木牌、一條黃封條
	if stir > 0.0 and (Time.get_ticks_msec() / int(lerpf(160.0, 60.0, stir))) % 2 == 0:
		c.x += 1   # 快出來了：墳在抖，越接近越快
	PixelArt.ellipse(self, Rect2(c.x - 11, c.y - 9, 22, 11), Palette.HONEY_DARK)
	PixelArt.ellipse(self, Rect2(c.x - 9, c.y - 9, 16, 7), Palette.HONEY)
	draw_rect(Rect2(c.x - 2, c.y - 17, 5, 10), Palette.WOOD_DARK)
	draw_rect(Rect2(c.x - 1, c.y - 16, 3, 8), Palette.WOOD_LIGHT)
	draw_rect(Rect2(c.x, c.y - 15, 1, 5), Palette.INK)
	var seal := Palette.MUSTARD.lerp(Palette.PAPER, stir * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02)))
	draw_rect(Rect2(c.x - 6, c.y - 6, 3, 5), seal)
	draw_rect(Rect2(c.x - 5, c.y - 5, 1, 3), Palette.VERMILION)
	if stir > 0.0:
		# 金色的光點從土裡往上飄（被淨化中）
		var ph := Time.get_ticks_msec() / 90
		for k in range(3):
			var t := float((ph + k * 5) % 14) / 14.0
			draw_rect(Rect2(c.x - 7 + k * 6, c.y - 6 - t * 14.0, 1, 1), Color(Palette.MUSTARD, stir * (1.0 - t)))


## 有人從墳裡出來：一團往上散的金白色煙。
func _draw_rise_puff(c: Vector2, t: float) -> void:
	var a := 1.0 - t
	for k in range(6):
		var ang := k * TAU / 6.0
		var r := 3.0 + t * 10.0
		var p := (c + Vector2(cos(ang) * r, sin(ang) * r * 0.5 - t * 10.0 - 6.0)).floor()
		draw_rect(Rect2(p, Vector2(2, 2)), Color(Palette.PAPER if k % 2 == 0 else Palette.MUSTARD, a))


func _draw_houtu(c: Vector2) -> void:
	draw_rect(Rect2(c.x - 4, c.y - 9, 8, 9), Palette.INK_SOFT)
	draw_rect(Rect2(c.x - 3, c.y - 8, 6, 8), Palette.STONE)
	draw_rect(Rect2(c.x - 5, c.y - 10, 10, 2), Palette.STONE_DARK)
	draw_rect(Rect2(c.x - 1, c.y - 7, 2, 5), Palette.VERMILION)
	draw_rect(Rect2(c.x - 3, c.y, 6, 2), Palette.STONE_DARK)
