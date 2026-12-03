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
	# 視覺優化 #3（2026-12-02）：不再畫一塊「比較乾的草」長方形（色盤外的 lerp 色、邊緣看得出是方塊）；
	# 墓園就在鎮上同一片草地上，靠石板路、舊墓和墓穴認出來。
	_draw_paths()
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


## 石板路：從人行道一路通到正中間那座舊墓，中途一條橫的路通往四個墓穴（之前只畫到一半，看起來沒畫完）。
## 跟人行道同一種畫法：STONE 石板、STONE_DARK 1px 縫，暗邊在右／下（光從左上來），不畫亮線。
func _draw_paths() -> void:
	var axis_top := int(old_tombs[1].y) if old_tombs.size() > 1 else -88
	# 直路：人行道 → 正中間的舊墓
	draw_rect(Rect2(-5, axis_top, 10, -axis_top), Palette.STONE)
	draw_rect(Rect2(4, axis_top, 1, -axis_top), Palette.STONE_DARK)
	draw_rect(Rect2(-5, axis_top, 1, -axis_top), Palette.STONE_DARK)
	for y in range(axis_top + 6, 0, 6):
		draw_rect(Rect2(-5, y, 10, 1), Palette.STONE_DARK)
	# 橫路：通往左右兩排墓穴，兩頭收邊
	draw_rect(Rect2(-60, -24, 120, 6), Palette.STONE)
	draw_rect(Rect2(-60, -19, 120, 1), Palette.STONE_DARK)
	draw_rect(Rect2(-60, -24, 120, 1), Palette.STONE_DARK)
	draw_rect(Rect2(-60, -24, 1, 6), Palette.STONE_DARK)
	draw_rect(Rect2(59, -24, 1, 6), Palette.STONE_DARK)
	for x in range(-54, 60, 6):
		if x > -6 and x < 6:
			continue
		draw_rect(Rect2(x, -24, 1, 6), Palette.STONE_DARK)
	# 十字路口：直路從橫路中間穿過去
	draw_rect(Rect2(-4, -23, 8, 4), Palette.STONE)


## 台灣傳統墓（視覺優化 #3 重畫）：後面是隆起、長草的墓龜（主角，最大的形狀）；
## 墓碑立在墓龜前面；兩條低矮的石砌墓手從墓碑兩旁往前伸，圍出石板鋪的墓埕，開口朝鏡頭；墓埕中間一張小供桌、兩炷香。
## 之前的墓手是兩串往外斜的小方塊（像蜘蛛腳），石圈又把墓龜圍成一池綠水，看不出是隆起的土丘。
## 原點 c 在墓的最前緣；光從左上來：墓龜左上亮、右下暗；石牆頂面亮、朝鏡頭的面暗；投影落在右後方。
func _draw_tomb(c: Vector2) -> void:
	var x := c.x
	var y := c.y
	# 投影（右後方，跟全鎮的物件一樣）
	PixelArt.ellipse(self, Rect2(x - 10, y - 24, 28, 19), Palette.SHADOW)
	# 墓龜：三階明暗的長草土丘；比樹冠扁、比較寬，貼著地面，才不會看起來像一棵樹
	PixelArt.ellipse(self, Rect2(x - 13, y - 25, 26, 13), Palette.LEAF_DARK)
	PixelArt.ellipse(self, Rect2(x - 13, y - 25, 23, 11), Palette.LEAF)
	PixelArt.ellipse(self, Rect2(x - 10, y - 24, 10, 3), Palette.LEAF_LIGHT)
	# 墓埕的地面（比牆頂暗一階，看起來是凹下去的院子）
	draw_rect(Rect2(x - 11, y - 12, 22, 8), Palette.STONE_DARK)
	# 墓手：後牆＋左右兩條手臂（頂面本色、朝鏡頭的面暗）。整座墓壓在中間調，
	# 最亮的只有墓碑碑面——舊墓不能互動，不能比墓穴、棺材搶眼。
	draw_rect(Rect2(x - 13, y - 13, 26, 2), Palette.STONE)
	draw_rect(Rect2(x - 13, y - 11, 26, 1), Palette.STONE_DARK)
	for ax in [x - 13, x + 10]:
		draw_rect(Rect2(ax, y - 13, 3, 9), Palette.STONE)
		draw_rect(Rect2(ax, y - 4, 3, 1), Palette.STONE_DARK)
	draw_rect(Rect2(x - 13, y - 13, 1, 9), Palette.STONE_LIGHT)   # 左臂外側受光
	draw_rect(Rect2(x - 14, y - 13, 1, 10), Palette.STONE_DARK)
	draw_rect(Rect2(x + 13, y - 13, 1, 10), Palette.STONE_DARK)
	draw_rect(Rect2(x - 10, y - 11, 1, 7), Palette.STONE_DARK)
	draw_rect(Rect2(x + 9, y - 11, 1, 7), Palette.STONE_DARK)
	# 墓碑：立在後牆中間、擋在墓龜前面；石框、淺色碑面、一行紅字
	draw_rect(Rect2(x - 4, y - 19, 9, 1), Palette.STONE_DARK)
	draw_rect(Rect2(x - 3, y - 18, 7, 8), Palette.STONE_DARK)
	draw_rect(Rect2(x - 2, y - 17, 5, 6), Palette.STONE_LIGHT)
	draw_rect(Rect2(x, y - 16, 1, 4), Palette.VERMILION)
	# 供桌與兩炷香（香很短，只有一點紅和亮的香頭）
	draw_rect(Rect2(x - 3, y - 7, 7, 2), Palette.STONE)
	draw_rect(Rect2(x - 3, y - 5, 7, 1), Palette.STONE_DARK)
	for sx in [x - 2, x + 2]:
		draw_rect(Rect2(sx, y - 9, 1, 2), Palette.VERMILION)
		draw_rect(Rect2(sx, y - 10, 1, 1), Palette.TILE_LIGHT)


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
	PixelArt.ellipse(self, Rect2(c.x - 8, c.y - 10, 22, 10), Palette.SHADOW)
	PixelArt.ellipse(self, Rect2(c.x - 11, c.y - 9, 22, 11), Palette.HONEY_DARK)
	PixelArt.ellipse(self, Rect2(c.x - 9, c.y - 9, 16, 7), Palette.HONEY)
	draw_rect(Rect2(c.x - 2, c.y - 17, 5, 10), Palette.WOOD_DARK)
	draw_rect(Rect2(c.x - 1, c.y - 16, 3, 8), Palette.WOOD_LIGHT)
	draw_rect(Rect2(c.x, c.y - 15, 1, 5), Palette.INK)
	# 封條發光：芥末黃和白之間閃（不用 lerp 調中間色），越接近出來閃得越久
	var seal := Palette.PAPER if stir > 0.0 and sin(Time.get_ticks_msec() * 0.02) > 1.0 - stir * 1.6 else Palette.MUSTARD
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
	PixelArt.ellipse(self, Rect2(c.x - 2, c.y - 6, 10, 7), Palette.SHADOW)
	draw_rect(Rect2(c.x - 4, c.y - 9, 8, 9), Palette.STONE_DARK)
	draw_rect(Rect2(c.x - 3, c.y - 8, 6, 8), Palette.STONE)
	draw_rect(Rect2(c.x - 5, c.y - 10, 10, 2), Palette.STONE_DARK)
	draw_rect(Rect2(c.x - 1, c.y - 7, 2, 5), Palette.VERMILION)
	draw_rect(Rect2(c.x - 3, c.y, 6, 2), Palette.STONE_DARK)
