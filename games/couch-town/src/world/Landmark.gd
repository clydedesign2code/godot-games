@tool
class_name Landmark
extends Block

## 地標建築：中型石造教堂（西）、傳統宮廟（東）、宮廟前的香爐。目前只有外觀，不能進去。
## 互動：香爐上香變道士；教堂門口拿起十字架變驅魔人、回來補聖水、再放回去變回人（Rules.church，2026-12-02）。
## 原點在建築底邊中央（跟人行道同一條 y-sort 線）；碰撞、投影沿用 Block。
## 光線同全鎮：太陽在左前上方 → 左緣亮、右緣暗、投影往右。
## 小鎮的提示：有殭屍在外面時，香爐的煙變成又濃又暗的灰綠色；有狼人在外面時，教堂的鐘會擺動、響。
## 不會直接告訴你它在哪裡，要自己去看。

enum Kind { CHURCH, TEMPLE, CENSER }

@export var kind: Kind = Kind.CHURCH:
	set(value):
		kind = value
		_redraw_all()
		set_process(_animated())

var _smoke_phase := 0
var _hint := false
## 香爐：站在這個距離內按互動就能上香（哪種玩法能上香見 Rules.incense）。
var interact_reach := 14.0
## 教堂的聖水盆：補一次聖水後要等多久才又滿（秒）。Agent 定的預設，待試玩調整。
const BASIN_REFILL := 20.0
var _basin_wait := 0.0
var _drawn_state := -1


func _ready() -> void:
	super._ready()
	set_process(_animated() and not Engine.is_editor_hint())
	if (kind == Kind.CENSER or kind == Kind.CHURCH) and not Engine.is_editor_hint():
		add_to_group("interactables")
	if kind == Kind.CHURCH:
		interact_reach = 16.0
	set_physics_process(kind == Kind.CHURCH and not Engine.is_editor_hint())


func _physics_process(delta: float) -> void:
	_basin_wait = maxf(0.0, _basin_wait - delta)
	# 門上的十字架被拿走、聖水盆乾了又滿：狀態變了才重畫
	var state := _church_state()
	if state != _drawn_state:
		_drawn_state = state
		queue_redraw()


## 教堂門口畫成什麼樣子：bit 0 = 能用（Rules.church）、bit 1 = 十字架被拿走了、bit 2 = 聖水盆乾的。
func _church_state() -> int:
	if Engine.is_editor_hint() or not is_inside_tree():
		return 1
	var st := 1 if Rules.church else 0
	if current_exorcist() != null:
		st |= 2
	if _basin_wait > 0.0:
		st |= 4
	return st


# ─── 香爐互動：上香變道士（全鎮只能一位）、再上一次變回人 ───

func interact_point() -> Vector2:
	return global_position + Vector2(0, 9 if kind == Kind.CENSER else 8)


## 鎮上目前的道士（含正在上香變身中的人）；沒有就回傳 null。
func current_taoist() -> Player:
	for node in get_tree().get_nodes_in_group("players"):
		var p := node as Player
		if p != null and p.wants_form() == Player.Form.TAOIST:
			return p
	return null


## 鎮上目前的驅魔人（含正在變身中的人）。
func current_exorcist() -> Player:
	for node in get_tree().get_nodes_in_group("players"):
		var p := node as Player
		if p != null and p.wants_form() == Player.Form.EXORCIST:
			return p
	return null


func basin_wait() -> float:
	return _basin_wait


func can_interact(p: Player) -> bool:
	if kind == Kind.CHURCH:
		return _church_can(p)
	if kind != Kind.CENSER or not Rules.incense or p.is_transforming() or p.is_sitting():
		return false
	if p.form == Player.Form.TAOIST:
		return true
	return p.form == Player.Form.HUMAN and current_taoist() == null


func interact(p: Player) -> void:
	if not can_interact(p):
		return
	if kind == Kind.CHURCH:
		_church_use(p)
		return
	p.start_ritual(Player.Form.HUMAN if p.form == Player.Form.TAOIST else Player.Form.TAOIST)


func interact_prompt(p: Player) -> Array:
	if kind == Kind.CHURCH:
		if p.form != Player.Form.EXORCIST:
			return ["TAKE THE CROSS: EXORCIST", false]
		return ["REFILL HOLY WATER", false] if p.holy_water < Player.HOLY_WATER else ["PUT THE CROSS BACK", false]
	return ["BE HUMAN AGAIN" if p.form == Player.Form.TAOIST else "LIGHT INCENSE: TAOIST", false]


## 站在香爐前卻不能上香：說明為什麼（之前什麼都不顯示，看起來像壞掉）。
func idle_note(p: Player) -> String:
	if kind == Kind.CHURCH:
		return _church_note(p)
	if kind != Kind.CENSER or not Rules.incense or p.is_sitting():
		return ""
	if p.form == Player.Form.FIGHTER:
		return "TOO DRUNK TO LIGHT INCENSE"
	if p.form == Player.Form.EXORCIST:
		return "PUT THE CROSS BACK FIRST"
	var taoist := current_taoist()
	if p.form == Player.Form.HUMAN and taoist != null and taoist != p:
		return "P%d IS THE TAOIST. ONLY ONE AT A TIME" % taoist.player_index
	return ""


# ─── 教堂：拿起十字架變驅魔人（全鎮一次一位）、補聖水、放回去變回人 ───

func _church_can(p: Player) -> bool:
	if not Rules.church or p.is_transforming() or p.is_sitting():
		return false
	if p.form == Player.Form.EXORCIST:
		# 聖水沒滿：盆裡有水才補得到；滿了：可以把十字架放回去
		return p.holy_water >= Player.HOLY_WATER or _basin_wait <= 0.0
	return p.form == Player.Form.HUMAN and current_exorcist() == null


func _church_use(p: Player) -> void:
	if p.form != Player.Form.EXORCIST:
		p.start_ritual(Player.Form.EXORCIST)
	elif p.holy_water < Player.HOLY_WATER:
		p.holy_water = Player.HOLY_WATER
		_basin_wait = BASIN_REFILL
	else:
		p.start_ritual(Player.Form.HUMAN)


func _church_note(p: Player) -> String:
	if not Rules.church or p.is_sitting():
		return ""
	match p.form:
		Player.Form.FIGHTER:
			return "TOO DRUNK TO TAKE THE CROSS"
		Player.Form.TAOIST:
			return "BE HUMAN AGAIN AT THE TEMPLE FIRST"
		Player.Form.EXORCIST:
			if p.holy_water < Player.HOLY_WATER and _basin_wait > 0.0:
				return "HOLY WATER BASIN REFILLS IN %dS" % int(ceil(_basin_wait))
		Player.Form.HUMAN:
			var ex := current_exorcist()
			if ex != null and ex != p:
				return "P%d IS THE EXORCIST. ONLY ONE AT A TIME" % ex.player_index
	return ""


func _animated() -> bool:
	return kind == Kind.CENSER or kind == Kind.CHURCH


func _process(_delta: float) -> void:
	var hint := hint_active()
	var phase := int(Time.get_ticks_msec() / 220) % 6
	if kind == Kind.CHURCH and not hint and not _hint:
		return
	if phase != _smoke_phase or hint != _hint:
		_smoke_phase = phase
		_hint = hint
		queue_redraw()


## 這個地標現在有沒有在提示（香爐：殭屍在外面；教堂：狼人在外面）。
func hint_active() -> bool:
	if Engine.is_editor_hint() or not is_inside_tree():
		return false
	var want := Player.Form.JIANGSHI if kind == Kind.CENSER else Player.Form.WEREWOLF
	if kind == Kind.TEMPLE:
		return false
	for node in get_tree().get_nodes_in_group("players"):
		var p := node as Player
		if p != null and not p.away and not p.dead and p.form == want:
			return true
	return false


func _draw_shadow() -> void:
	var r := rect()
	if kind == Kind.CENSER:
		PixelArt.ellipse(_shadow, Rect2(r.position.x + 2, r.end.y - 4, r.size.x + 2, 5), Palette.SHADOW)
		return
	_shadow.draw_colored_polygon(PackedVector2Array([
		Vector2(r.end.x - 4, r.end.y), Vector2(r.end.x + 9, r.end.y - 5),
		Vector2(r.end.x + 9, r.position.y + 30), Vector2(r.end.x - 4, r.position.y + 22)]), Palette.SHADOW_SOFT)


func _draw() -> void:
	match kind:
		Kind.CHURCH:
			_draw_church()
		Kind.TEMPLE:
			_draw_temple()
		Kind.CENSER:
			_draw_censer()


# ─────────────────────────── 教堂 ───────────────────────────

func _draw_church() -> void:
	var r := rect()
	var w := r.size.x
	# 中殿屋頂（石板瓦）
	var roof := Rect2(r.position.x, -104, w, 50)
	draw_rect(Rect2(roof.position.x, roof.position.y, w, 6), Palette.SLATE_DARK)
	draw_rect(Rect2(roof.position.x, roof.position.y + 6, w, 1), Palette.SLATE_LIGHT)
	var y := roof.position.y + 7
	var row := 0
	while y < roof.end.y - 4:
		var h := mini(5, int(roof.end.y - 4 - y))
		draw_rect(Rect2(roof.position.x, y, w, h), Palette.SLATE)
		draw_rect(Rect2(roof.position.x, y, w, 1), Palette.SLATE_LIGHT)
		draw_rect(Rect2(roof.position.x, y + h - 1, w, 1), Palette.SLATE_DARK)
		var x := roof.position.x - (3 if row % 2 else 0)
		while x < roof.end.x:
			if x >= roof.position.x:
				draw_rect(Rect2(x, y + 2, 1, h - 2), Palette.SLATE_DARK)
			x += 6
		y += 5
		row += 1
	draw_rect(Rect2(roof.position.x, roof.end.y - 4, w, 4), Palette.SLATE_DARK)
	draw_rect(Rect2(roof.position.x, roof.end.y - 1, w, 1), Palette.INK_SOFT)
	draw_rect(Rect2(roof.end.x - 2, roof.position.y, 2, roof.size.y), Palette.SLATE_DARK)
	# 中殿正面（石牆）
	var wall := Rect2(r.position.x + 4, -54, w - 8, 54)
	_stone_wall(wall, 3)
	draw_rect(Rect2(wall.end.x - 2, wall.position.y, 2, wall.size.y), Palette.STONE)   # 右緣背光（跟民宅一樣左亮右暗）
	draw_rect(Rect2(wall.position.x, wall.position.y, wall.size.x, 3), Palette.SHADOW_DEEP)
	# 屋簷投影往下用網點淡出（跟民宅、咖啡廳一樣）
	var phase := Vector2i(global_position)
	PixelArt.halftone(self, Rect2i(int(wall.position.x), int(wall.position.y) + 3, int(wall.size.x), 2), Palette.STONE, PixelArt.DOTS_50, phase)
	PixelArt.halftone(self, Rect2i(int(wall.position.x), int(wall.position.y) + 5, int(wall.size.x), 2), Palette.STONE, PixelArt.DOTS_25, phase)
	# 扶壁與彩繪玻璃窗（塔的兩側各兩扇）
	for sx in [-1.0, 1.0]:
		for cx in [30.0, 56.0]:
			_stained_window(Vector2(sx * cx - 5, -46), 10, 24, int(cx + sx * 7))
		_buttress(Rect2(sx * 43.0 - 2, -50, 4, 50))
		_buttress(Rect2(sx * 70.0 - 2, -50, 4, 50))
	# 鐘塔
	var tower := Rect2(-18, -100, 36, 100)
	_stone_wall(tower, 11)
	for qy in range(int(tower.position.y) + 2, -4, 8):
		draw_rect(Rect2(tower.position.x, qy, 4, 4), Palette.STONE_HL)
		draw_rect(Rect2(tower.end.x - 4, qy + 4, 4, 4), Palette.STONE)
	draw_rect(Rect2(tower.end.x - 2, tower.position.y, 2, tower.size.y), Palette.STONE_DARK)
	draw_rect(Rect2(tower.position.x - 1, tower.position.y, tower.size.x + 2, 2), Palette.STONE_HL)
	draw_rect(Rect2(tower.position.x - 1, tower.position.y + 2, tower.size.x + 2, 2), Palette.STONE_DARK)
	# 鐘樓開口與鐘（放低一點，站在人行道上也看得到鐘在擺）
	_arch(Rect2(-8, -76, 16, 18), Palette.INK_SOFT, Palette.STONE_DARK)
	var swing := 0
	if _hint:
		swing = [-2, -1, 0, 1, 2, 1][_smoke_phase]
	var bell := Vector2(swing, -68)
	draw_rect(Rect2(bell.x - 2, bell.y - 3, 4, 2), Palette.MUSTARD)
	draw_rect(Rect2(bell.x - 3, bell.y - 1, 6, 3), Palette.MUSTARD)
	draw_rect(Rect2(bell.x - 4, bell.y + 2, 8, 2), Palette.MUSTARD)
	draw_rect(Rect2(bell.x + 1, bell.y - 3, 2, 7), Palette.MUSTARD_DARK)
	draw_rect(Rect2(bell.x - 1, bell.y + 4, 2, 1), Palette.BRONZE_DARK)
	draw_rect(Rect2(-9, -58, 18, 2), Palette.STONE_HL)
	if _hint:
		# 鐘聲：塔的兩側一圈圈往外的聲波（括號形），左右輪流
		var side := 1 if _smoke_phase < 3 else -1
		for k in range(3):
			var x := side * (21 + k * 4) - (1 if side < 0 else 0)
			var h := 6 + k * 4
			var y0 := -68 - h / 2
			var c := Color(Palette.PAPER, 0.95 - k * 0.25)
			draw_rect(Rect2(x, y0 + 1, 1, h - 2), c)
			draw_rect(Rect2(x - side, y0, 1, 1), c)
			draw_rect(Rect2(x - side, y0 + h - 1, 1, 1), c)
	# 玫瑰窗
	var rose := Vector2(0, -46)
	PixelArt.ellipse(self, Rect2(rose.x - 8, rose.y - 8, 16, 16), Palette.STONE_DARK)
	PixelArt.ellipse(self, Rect2(rose.x - 7, rose.y - 7, 14, 14), Palette.INK_SOFT)
	var petals := [Palette.CORAL, Palette.GLASS, Palette.MUSTARD, Palette.INDIGO, Palette.CORAL, Palette.GLASS, Palette.MUSTARD, Palette.JADE]
	for i in range(8):
		var a := TAU * i / 8.0
		var p := rose + Vector2(cos(a), sin(a)) * 4.0
		draw_rect(Rect2(floorf(p.x - 1), floorf(p.y - 1), 3, 3), petals[i])
	draw_rect(Rect2(rose.x - 1, rose.y - 1, 2, 2), Palette.MUSTARD)
	# 拱門＋木門（視覺優化 #4，2026-12-02）：門框改成淺色石頭（左亮右暗），深色木門才不會跟塔身糊在一起
	_arch(Rect2(-10, -30, 20, 30), Palette.STONE_DARK, Palette.STONE_DARK)
	_arch(Rect2(-9, -29, 18, 29), Palette.STONE_LIGHT, Palette.STONE_LIGHT)
	draw_rect(Rect2(8, -20, 1, 20), Palette.STONE)
	_arch(Rect2(-8, -28, 16, 28), Palette.WOOD_DARK, Palette.WOOD_DARK)
	for px in [-6, -3, 2, 5]:
		draw_rect(Rect2(px, -22, 1, 21), Palette.WOOD)
	draw_rect(Rect2(-1, -28, 2, 28), Palette.INK_SOFT)
	draw_rect(Rect2(-8, -18, 16, 1), Palette.INK_SOFT)
	draw_rect(Rect2(-8, -8, 16, 1), Palette.INK_SOFT)
	draw_rect(Rect2(-3, -13, 1, 2), Palette.MUSTARD)
	draw_rect(Rect2(2, -13, 1, 2), Palette.MUSTARD)
	var state := _church_state()
	var usable := state & 1 != 0
	if usable:
		# 門上的十字架（驅魔人在這裡拿）；被拿走了只剩一個沒曬褪色的十字形印子
		if state & 2 == 0:
			draw_rect(Rect2(-1, -26, 2, 7), Palette.MUSTARD)
			draw_rect(Rect2(-3, -24, 6, 2), Palette.MUSTARD)
			draw_rect(Rect2(0, -26, 1, 7), Palette.MUSTARD_DARK)
			draw_rect(Rect2(2, -24, 1, 2), Palette.MUSTARD_DARK)
		else:
			draw_rect(Rect2(-1, -26, 2, 7), Palette.WOOD)
			draw_rect(Rect2(-3, -24, 6, 2), Palette.WOOD)
	# 台階
	draw_rect(Rect2(-16, -4, 32, 2), Palette.STONE_LIGHT)
	draw_rect(Rect2(-16, -4, 32, 1), Palette.STONE_HL)
	draw_rect(Rect2(-19, -2, 38, 2), Palette.STONE)
	draw_rect(Rect2(-19, -2, 38, 1), Palette.STONE_HL)
	if usable:
		# 聖水盆（門右邊的台階上，驅魔人在這裡補聖水）：有水是淺藍、剛補過還在等的時候是乾的
		# 塔身是淺色石頭，所以盆和柱子都用深色石頭描一圈，才看得出形狀
		var full := state & 4 == 0
		draw_rect(Rect2(12, -10, 5, 6), Palette.STONE_DARK)
		draw_rect(Rect2(13, -10, 2, 6), Palette.STONE)
		draw_rect(Rect2(10, -5, 9, 1), Palette.STONE_DARK)
		PixelArt.ellipse(self, Rect2(9, -15, 11, 6), Palette.STONE_DARK)
		PixelArt.ellipse(self, Rect2(10, -14, 9, 4), Palette.STONE_LIGHT)
		PixelArt.ellipse(self, Rect2(11, -13, 7, 2), Palette.GLASS if full else Palette.STONE_DARK)
		if full:
			draw_rect(Rect2(12, -13, 2, 1), Palette.GLASS_HL)
	# 尖塔＋四角小尖頂
	for py in range(24):
		var half := int(round(18.0 * (1.0 - py / 24.0)))
		var yy := tower.position.y - 1 - py
		draw_rect(Rect2(-half, yy, half, 1), Palette.SLATE_LIGHT)
		draw_rect(Rect2(0, yy, half, 1), Palette.SLATE_DARK)
		if py % 4 == 0 and half > 2:
			draw_rect(Rect2(-half, yy, half * 2, 1), Palette.SLATE)
	for sx in [-17, 15]:
		draw_rect(Rect2(sx, tower.position.y - 7, 2, 7), Palette.SLATE_DARK)
		draw_rect(Rect2(sx, tower.position.y - 9, 1, 2), Palette.SLATE_DARK)
	# 十字架（金色）
	var top := tower.position.y - 25
	draw_rect(Rect2(-1, top - 9, 2, 10), Palette.MUSTARD)
	draw_rect(Rect2(-3, top - 7, 6, 2), Palette.MUSTARD)
	draw_rect(Rect2(0, top - 9, 1, 10), Palette.MUSTARD_DARK)
	# 牆腳
	draw_rect(Rect2(wall.position.x, -5, wall.size.x, 1), Palette.STONE_HL)
	draw_rect(Rect2(wall.position.x, -1, wall.size.x, 1), Palette.STONE_DARK)


## 石牆：一列列錯縫石塊，少數換色。
## 視覺優化 #8（2026-12-02）：換色的石塊從三分之一以上減到約七分之一（亮的約 8%、暗的約 6%），
## 跟人行道一樣安靜；之前一大片亮暗拼布，比民宅花很多。
func _stone_wall(r: Rect2, seed: int) -> void:
	draw_rect(r, Palette.STONE_LIGHT)
	var y := int(r.position.y)
	var row := 0
	while y < int(r.end.y):
		var h := mini(5, int(r.end.y) - y)
		var x := int(r.position.x) - (5 if row % 2 else 0)
		var k := 0
		while x < int(r.end.x):
			var v := PixelArt.hash2(k, row, seed)
			var x0 := maxi(x, int(r.position.x))
			var x1 := mini(x + 10, int(r.end.x))
			if v < 20:
				draw_rect(Rect2(x0, y, x1 - x0, h), Palette.STONE_HL)
			elif v > 240:
				draw_rect(Rect2(x0, y, x1 - x0, h), Palette.STONE)
			if x >= int(r.position.x):
				draw_rect(Rect2(x, y, 1, h), Palette.STONE)
			k += 1
			x += 10
		draw_rect(Rect2(r.position.x, y + h - 1, r.size.x, 1), Palette.STONE)
		y += 5
		row += 1
	draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), Palette.STONE_HL)


func _buttress(r: Rect2) -> void:
	draw_rect(r.grow_individual(1, 0, 1, 0), Palette.STONE_DARK)
	draw_rect(r, Palette.STONE)
	draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), Palette.STONE_HL)
	draw_rect(Rect2(r.position.x - 1, r.position.y - 2, r.size.x + 2, 2), Palette.STONE_DARK)


## 尖拱彩繪玻璃窗：上方逐列收窄，玻璃是一格格不同顏色，中間是鉛條。
func _stained_window(p: Vector2, w: int, h: int, seed: int) -> void:
	var colors := [Palette.CORAL, Palette.MUSTARD, Palette.GLASS, Palette.TEAL_LIGHT, Palette.INDIGO, Palette.JADE]
	for row in range(h + 2):
		var inset := maxi(0, 4 - row) if row < 5 else 0
		draw_rect(Rect2(p.x - 1 + inset, p.y - 1 + row, w + 2 - inset * 2, 1), Palette.STONE_DARK)
	for row in range(h):
		var inset := maxi(0, 4 - row) if row < 5 else 0
		draw_rect(Rect2(p.x + inset, p.y + row, w - inset * 2, 1), Palette.INK_SOFT)
		if row % 3 == 2:
			continue
		var x := inset
		while x < w - inset:
			if x % 3 != 2:
				var v := PixelArt.hash2(x / 3, row / 3, seed)
				draw_rect(Rect2(p.x + x, p.y + row, 1, 1), colors[v % colors.size()])
			x += 1
	draw_rect(Rect2(p.x - 2, p.y + h + 1, w + 4, 1), Palette.STONE_HL)


## 半圓拱：上方以圓弧收邊。
func _arch(r: Rect2, fill: Color, _edge: Color) -> void:
	var radius := r.size.x / 2.0
	for row in range(int(r.size.y)):
		var w := r.size.x
		if row < radius:
			var dy := radius - row - 0.5
			w = 2.0 * floorf(sqrt(maxf(0.0, radius * radius - dy * dy)))
		var x0 := r.position.x + (r.size.x - w) / 2.0
		draw_rect(Rect2(x0, r.position.y + row, w, 1), fill)


# ─────────────────────────── 宮廟 ───────────────────────────

func _draw_temple() -> void:
	var r := rect()
	# 台基＋台階
	draw_rect(Rect2(r.position.x, -6, r.size.x, 6), Palette.STONE)
	draw_rect(Rect2(r.position.x, -6, r.size.x, 1), Palette.STONE_HL)
	draw_rect(Rect2(r.position.x, -1, r.size.x, 1), Palette.STONE_DARK)
	draw_rect(Rect2(-22, -4, 44, 2), Palette.STONE_LIGHT)
	draw_rect(Rect2(-26, -2, 52, 2), Palette.STONE_LIGHT)
	draw_rect(Rect2(-22, -4, 44, 1), Palette.STONE_HL)
	# 朱紅牆身＋石牆裙
	var wall := Rect2(r.position.x + 4, -58, r.size.x - 8, 52)
	draw_rect(wall, Palette.VERMILION)
	draw_rect(Rect2(wall.position.x, wall.position.y, 1, wall.size.y), Palette.VERMILION_LIGHT)
	draw_rect(Rect2(wall.end.x - 2, wall.position.y, 2, wall.size.y), Palette.VERMILION_DARK)
	var dado := Rect2(wall.position.x, -16, wall.size.x, 10)
	draw_rect(dado, Palette.STONE)
	draw_rect(Rect2(dado.position.x, dado.position.y, dado.size.x, 1), Palette.STONE_HL)
	for px in range(int(dado.position.x) + 3, int(dado.end.x) - 8, 12):
		draw_rect(Rect2(px, dado.position.y + 2, 9, 6), Palette.STONE_DARK)
		draw_rect(Rect2(px + 1, dado.position.y + 3, 7, 4), Palette.STONE_LIGHT)
	# 彩繪樑枋（簷下）
	var beam_y := -58
	var colors := [Palette.JADE, Palette.MUSTARD, Palette.CORAL, Palette.INDIGO]
	var i := 0
	for bx in range(int(wall.position.x), int(wall.end.x), 6):
		draw_rect(Rect2(bx, beam_y, mini(6, int(wall.end.x) - bx), 5), colors[i % 4])
		draw_rect(Rect2(bx, beam_y, 1, 5), Palette.INK_SOFT)
		i += 1
	draw_rect(Rect2(wall.position.x, beam_y + 5, wall.size.x, 1), Palette.INK_SOFT)
	# 柱子：外側朱紅木柱，中門兩側石雕龍柱
	for cx in [-76, -64, 64, 76]:
		_red_column(Rect2(cx - 2, -52, 4, 46))
	for cx in [-22, 22]:
		_dragon_column(Rect2(cx - 2, -52, 5, 46))
	# 中門（門神）與兩側門（門釘）
	_door_gods(Rect2(-16, -44, 32, 38))
	_studded_door(Rect2(-58, -40, 24, 34))
	_studded_door(Rect2(34, -40, 24, 34))
	# 圓形石窗
	for cx in [-70, 70]:
		var c := Vector2(cx, -30)
		PixelArt.ellipse(self, Rect2(c.x - 5, c.y - 5, 10, 10), Palette.STONE_DARK)
		PixelArt.ellipse(self, Rect2(c.x - 4, c.y - 4, 8, 8), Palette.STONE)
		draw_rect(Rect2(c.x - 4, c.y - 1, 8, 1), Palette.STONE_DARK)
		draw_rect(Rect2(c.x - 1, c.y - 4, 1, 8), Palette.STONE_DARK)
	# 匾額
	var plaque := Rect2(-15, -53, 30, 8)
	draw_rect(plaque.grow(1), Palette.MUSTARD)
	draw_rect(plaque, Palette.INDIGO_DARK)
	for k in range(3):
		var gx := plaque.position.x + 4 + k * 8
		draw_rect(Rect2(gx, plaque.position.y + 2, 5, 1), Palette.MUSTARD)
		draw_rect(Rect2(gx + 2, plaque.position.y + 1, 1, 6), Palette.MUSTARD)
		draw_rect(Rect2(gx + (k % 2) * 3, plaque.position.y + 5, 2, 1), Palette.MUSTARD)
	# 石獅
	_stone_lion(Vector2(-30, -6), false)
	_stone_lion(Vector2(30, -6), true)
	# 中間一進較高：簷下的斗拱帶，補滿中簷與牆頂之間
	draw_rect(Rect2(-46, -66, 92, 8), Palette.VERMILION_DARK)
	for bx in range(-44, 44, 5):
		draw_rect(Rect2(bx, -65, 3, 2), Palette.MUSTARD)
		draw_rect(Rect2(bx + 1, -63, 1, 3), Palette.JADE)
	draw_rect(Rect2(-46, -59, 92, 1), Palette.INK_SOFT)
	# 屋頂：兩側低、中間高（三川殿）
	_temple_roof(Rect2(r.position.x, -84, 42, 26), -1)
	_temple_roof(Rect2(r.end.x - 42, -84, 42, 26), 1)
	_temple_roof(Rect2(-46, -100, 92, 36), 0)
	# 燈籠
	for lx in [-28, 28, -66, 66]:
		_lantern(Vector2(lx, -52))


func _red_column(r: Rect2) -> void:
	draw_rect(r.grow_individual(1, 0, 1, 0), Palette.INK_SOFT)
	draw_rect(r, Palette.VERMILION_DARK)
	draw_rect(Rect2(r.position.x + 1, r.position.y, 1, r.size.y), Palette.VERMILION_LIGHT)
	draw_rect(Rect2(r.position.x - 1, r.end.y - 3, r.size.x + 2, 3), Palette.STONE)


func _dragon_column(r: Rect2) -> void:
	draw_rect(r.grow_individual(1, 0, 1, 0), Palette.INK_SOFT)
	draw_rect(r, Palette.STONE_LIGHT)
	for y in range(int(r.position.y), int(r.end.y) - 3, 2):
		var off := int(round(sin(y * 0.55) * 1.5)) + 2
		draw_rect(Rect2(r.position.x + off, y, 2, 2), Palette.STONE_DARK)
		if y % 6 == 0:
			draw_rect(Rect2(r.position.x + off, y, 1, 1), Palette.JADE)
	draw_rect(Rect2(r.position.x - 1, r.end.y - 3, r.size.x + 2, 3), Palette.STONE)


func _door_gods(r: Rect2) -> void:
	draw_rect(r.grow(1), Palette.MUSTARD)
	draw_rect(r, Palette.VERMILION)
	draw_rect(Rect2(r.position.x + r.size.x / 2.0 - 1, r.position.y, 2, r.size.y), Palette.INK_SOFT)
	var half := r.size.x / 2.0
	for k in range(2):
		var x0 := r.position.x + k * half + 3
		var face: Color = Palette.SKIN if k == 0 else Palette.VERMILION_DARK   # 視覺優化 #7：不用 lerp 調色
		# 頭盔、臉、鎧甲、長袍、兵器
		draw_rect(Rect2(x0 + 3, r.position.y + 3, 6, 2), Palette.MUSTARD)
		draw_rect(Rect2(x0 + 4, r.position.y + 5, 4, 4), face)
		draw_rect(Rect2(x0 + 5, r.position.y + 6, 1, 1), Palette.INK)
		draw_rect(Rect2(x0 + 7, r.position.y + 6, 1, 1), Palette.INK)
		draw_rect(Rect2(x0 + 2, r.position.y + 9, 8, 9), Palette.MUSTARD)
		draw_rect(Rect2(x0 + 4, r.position.y + 11, 4, 3), Palette.JADE)
		draw_rect(Rect2(x0 + 1, r.position.y + 18, 10, 14), Palette.JADE if k == 0 else Palette.INDIGO)
		draw_rect(Rect2(x0 + 1, r.position.y + 18, 10, 1), Palette.MUSTARD)
		var wx := x0 if k == 0 else x0 + 10
		draw_rect(Rect2(wx, r.position.y + 4, 1, 28), Palette.STONE_DARK)
		draw_rect(Rect2(wx - 1, r.position.y + 3, 3, 2), Palette.STONE_HL)
	draw_rect(Rect2(r.position.x + half - 4, r.position.y + 20, 2, 2), Palette.MUSTARD)
	draw_rect(Rect2(r.position.x + half + 2, r.position.y + 20, 2, 2), Palette.MUSTARD)


func _studded_door(r: Rect2) -> void:
	draw_rect(r.grow(1), Palette.INK_SOFT)
	draw_rect(r, Palette.VERMILION_DARK)
	draw_rect(Rect2(r.position.x + r.size.x / 2.0, r.position.y, 1, r.size.y), Palette.INK_SOFT)
	for row in range(5):
		for col in range(6):
			var x := r.position.x + 2 + col * 4 - (1 if col >= 3 else 0)
			draw_rect(Rect2(x, r.position.y + 4 + row * 6, 1, 1), Palette.MUSTARD)


func _stone_lion(base: Vector2, flip: bool) -> void:
	var rows := [
		"..oooo..",
		".oMMMMo.",
		"oMsMMsMo",
		"oMMddMMo",
		".oMMMMoo",
		"oMSSSSSo",
		"oSoSSoSo",
		"oooooooo",
	]
	var legend := {"o": Palette.INK_SOFT, "M": Palette.STONE_DARK, "s": Palette.INK, "d": Palette.STONE_LIGHT, "S": Palette.STONE}
	PixelArt.sprite(self, base + Vector2(-4, -rows.size()), PackedStringArray(rows), legend, flip)


func _lantern(top: Vector2) -> void:
	draw_rect(Rect2(top.x, top.y, 1, 3), Palette.INK_SOFT)
	var body := Rect2(top.x - 3, top.y + 3, 7, 8)
	PixelArt.ellipse(self, body.grow(1), Palette.VERMILION_DARK)
	PixelArt.ellipse(self, body, Palette.LANTERN)
	draw_rect(Rect2(body.position.x + 1, body.position.y + 2, 2, 3), Palette.CORAL)
	draw_rect(Rect2(top.x - 2, top.y + 2, 5, 1), Palette.MUSTARD)
	draw_rect(Rect2(top.x - 2, body.end.y, 5, 1), Palette.MUSTARD)
	draw_rect(Rect2(top.x, body.end.y + 1, 1, 3), Palette.MUSTARD)


## 宮廟屋頂：筒瓦（直條）、簷口瓦當、屋脊剪黏、燕尾。side：-1 左側、1 右側、0 中間（兩端燕尾＋雙龍搶珠）。
func _temple_roof(r: Rect2, side: int) -> void:
	var ridge_h := 4
	var body := Rect2(r.position.x, r.position.y + ridge_h, r.size.x, r.size.y - ridge_h - 4)
	# 筒瓦
	for x in range(int(body.position.x), int(body.end.x)):
		var m := (x - int(body.position.x)) % 3
		var c: Color = [Palette.TILE_LIGHT, Palette.TILE, Palette.TILE_DARK][m]
		draw_rect(Rect2(x, body.position.y, 1, body.size.y), c)
	draw_rect(Rect2(body.position.x, body.position.y, body.size.x, 1), Palette.TILE_DARK)
	# 簷口：瓦當一排＋翠綠滴水
	var eave := Rect2(r.position.x - 2, body.end.y, r.size.x + 4, 4)
	draw_rect(eave, Palette.TILE_DARK)
	for x in range(int(eave.position.x), int(eave.end.x) - 1, 3):
		draw_rect(Rect2(x, eave.position.y, 2, 2), Palette.TILE_LIGHT)
		draw_rect(Rect2(x, eave.position.y + 2, 2, 1), Palette.JADE)
	draw_rect(Rect2(eave.position.x, eave.end.y - 1, eave.size.x, 1), Palette.INK_SOFT)
	# 簷角起翹
	draw_rect(Rect2(eave.position.x - 2, eave.position.y - 2, 3, 2), Palette.TILE_DARK)
	draw_rect(Rect2(eave.end.x - 1, eave.position.y - 2, 3, 2), Palette.TILE_DARK)
	# 屋脊（深綠）＋剪黏彩色碎片
	var ridge := Rect2(r.position.x, r.position.y, r.size.x, ridge_h)
	draw_rect(ridge.grow_individual(0, 1, 0, 0), Palette.INK_SOFT)
	draw_rect(ridge, Palette.JADE_DARK)
	var shards := [Palette.CORAL, Palette.MUSTARD, Palette.PAPER, Palette.GLASS, Palette.JADE]
	for x in range(int(ridge.position.x) + 1, int(ridge.end.x) - 1, 2):
		draw_rect(Rect2(x, ridge.position.y + 1, 1, 1), shards[PixelArt.hash2(x, int(ridge.position.y), 5) % shards.size()])
	draw_rect(Rect2(ridge.position.x, ridge.end.y - 1, ridge.size.x, 1), Palette.TILE_DARK)
	# 燕尾：在外側端往上翹、尾端分叉
	if side <= 0:
		_swallowtail(Vector2(ridge.position.x, ridge.position.y), -1)
	if side >= 0:
		_swallowtail(Vector2(ridge.end.x, ridge.position.y), 1)
	if side == 0:
		_dragons_and_pearl(ridge)


func _swallowtail(p: Vector2, dir: int) -> void:
	for i in range(8):
		var x := p.x + dir * i * 0.9 - (3 if dir > 0 else 0)
		var y := p.y - i * 1.2
		draw_rect(Rect2(floorf(x) - 1, floorf(y) - 1, 5, 4), Palette.INK_SOFT)
		draw_rect(Rect2(floorf(x), floorf(y), 3, 2), Palette.JADE_DARK)
	var tip := Vector2(p.x + dir * 7.2 - (3 if dir > 0 else 0), p.y - 9.6)
	draw_rect(Rect2(floorf(tip.x) + (2 if dir > 0 else -1), floorf(tip.y) - 3, 2, 3), Palette.JADE_DARK)
	draw_rect(Rect2(floorf(tip.x) + (0 if dir > 0 else 1), floorf(tip.y) - 2, 1, 2), Palette.JADE_DARK)
	draw_rect(Rect2(floorf(tip.x), floorf(tip.y), 3, 1), Palette.MUSTARD)


func _dragons_and_pearl(ridge: Rect2) -> void:
	var pearl := Vector2(0, ridge.position.y - 6)
	# 火珠
	draw_rect(Rect2(pearl.x - 1, pearl.y - 5, 2, 2), Palette.MUSTARD)
	draw_rect(Rect2(pearl.x, pearl.y - 7, 1, 2), Palette.MUSTARD)
	PixelArt.ellipse(self, Rect2(pearl.x - 3, pearl.y - 3, 6, 6), Palette.VERMILION_DARK)
	PixelArt.ellipse(self, Rect2(pearl.x - 2, pearl.y - 2, 4, 4), Palette.LANTERN)
	draw_rect(Rect2(pearl.x - 1, pearl.y - 1, 1, 1), Palette.PAPER)
	# 雙龍（S 形身體，朝火珠）
	for dir: int in [-1, 1]:
		for k in range(18):
			var t := k / 17.0
			var x: float = dir * (34.0 - 28.0 * t)
			var y := ridge.position.y - 2 - 3.0 * t - sin(t * TAU * 1.5) * 2.0
			draw_rect(Rect2(floorf(x) - 1, floorf(y) - 1, 4, 4), Palette.INK_SOFT)
		for k in range(18):
			var t := k / 17.0
			var x: float = dir * (34.0 - 28.0 * t)
			var y := ridge.position.y - 2 - 3.0 * t - sin(t * TAU * 1.5) * 2.0
			draw_rect(Rect2(floorf(x), floorf(y), 2, 2), Palette.JADE)
			if k % 4 == 0:
				draw_rect(Rect2(floorf(x), floorf(y) + 1, 2, 1), Palette.MUSTARD)
		# 龍頭
		var hx: float = dir * 6.0
		var hy := ridge.position.y - 6
		draw_rect(Rect2(floorf(hx) - (3 if dir > 0 else 0), hy - 2, 4, 3), Palette.JADE)
		draw_rect(Rect2(floorf(hx) - (1 if dir > 0 else -2), hy - 2, 1, 1), Palette.MUSTARD)
		draw_rect(Rect2(floorf(hx) - (3 if dir > 0 else 0), hy - 3, 1, 1), Palette.CORAL)


# ─────────────────────────── 香爐 ───────────────────────────

func _draw_censer() -> void:
	# 三隻腳
	for lx in [-5, -1, 3]:
		draw_rect(Rect2(lx, -3, 2, 3), Palette.BRONZE_DARK)
	# 爐身、耳、爐口
	var body := Rect2(-7, -11, 14, 9)
	PixelArt.ellipse(self, body.grow(1), Palette.INK_SOFT)
	PixelArt.ellipse(self, body, Palette.BRONZE)
	draw_rect(Rect2(body.end.x - 4, body.position.y + 2, 3, 5), Palette.BRONZE_DARK)
	draw_rect(Rect2(body.position.x + 2, body.position.y + 2, 2, 2), Palette.MUSTARD)
	draw_rect(Rect2(body.position.x - 2, body.position.y + 1, 2, 3), Palette.BRONZE_DARK)
	draw_rect(Rect2(body.end.x, body.position.y + 1, 2, 3), Palette.BRONZE_DARK)
	draw_rect(Rect2(-6, body.position.y - 1, 12, 2), Palette.BRONZE_DARK)
	draw_rect(Rect2(-5, body.position.y - 1, 10, 1), Palette.INK_SOFT)
	# 三炷香
	for k in range(3):
		var sx := -3 + k * 3
		draw_rect(Rect2(sx, body.position.y - 6, 1, 5), Palette.VERMILION)
		draw_rect(Rect2(sx, body.position.y - 7, 1, 1), Palette.TILE_LIGHT)
	# 裊裊輕煙（往上飄、左右擺）；殭屍在外面時變成又濃又暗的灰綠色、飄得更高
	var smoke := Palette.PAPER
	var thick := 1
	var puffs := 4
	if _hint:
		smoke = Palette.JADE_DARK   # 視覺優化 #12：之前用 lerp 調出色盤外的灰綠
		thick = 2
		puffs = 10
	for k in range(3):
		var sx := -3 + k * 3
		for j in range(puffs):
			var phase := (_smoke_phase + j + k * 2) % 6
			var sway: int = [0, 1, 1, 0, -1, -1][phase]
			var a := (0.85 if _hint else 0.55) - j * (0.09 if _hint else 0.12)
			var w := thick + (j / 4 if _hint else 0)
			draw_rect(Rect2(sx + sway - (w - 1), body.position.y - 9 - j * 3, w, 2), Color(smoke, maxf(0.15, a)))
	if _hint:
		# 煙頂聚成一團暗綠的雲，左右飄
		var drift: int = [0, 1, 2, 1, 0, -1][_smoke_phase]
		var top := body.position.y - 9 - puffs * 3
		PixelArt.ellipse(self, Rect2(-7 + drift, top - 5, 14, 7), Color(Palette.INK_SOFT, 0.55))
		PixelArt.ellipse(self, Rect2(-5 + drift, top - 4, 10, 5), Color(Palette.JADE_DARK, 0.7))
		# 雲頂左上一小團亮一點的綠（光從左上來）：看起來是一團煙，不是門神上的一塊髒污
		PixelArt.ellipse(self, Rect2(-5 + drift, top - 5, 6, 3), Color(Palette.JADE, 0.7))
