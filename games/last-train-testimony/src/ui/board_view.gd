extends Control

## 車廂棋盤：只負責畫和回報滑鼠。規則都在 TrainCar。

signal cell_hovered(cell: Vector2i)
signal cell_clicked(cell: Vector2i, button: int)

const CELL := 64.0
const DOOR := 18.0
const WINDOW := 16.0
const LABEL_H := 22.0
const NOWHERE := Vector2i(-1, -1)

const C_FLOOR := Color("#3a3f47")
const C_SEAT := Color("#4d5360")
const C_AISLE := Color("#33373e")
const C_GRID := Color("#262a30")
const C_WINDOW := Color("#1f3448")
const C_RAIN := Color("#7fa6c9")
const C_DOOR := Color("#8a6d3b")
const C_PLAYER := Color("#f2d45c")
const C_PASSENGER := Color("#c9ced8")
const C_ANOMALY := Color("#e0524a")
const C_SUSPECT := Color("#f29b38")
const C_CLEARED := Color("#5b6270")
const C_TARGET := Color("#7ee0a1")
const C_ARROW := Color("#f2d45c")
const C_SEEN_MOVE := Color("#9fb4d9")

var car: TrainCar
var targets: Array[Vector2i] = []
var move_cells: Array[Vector2i] = []
var arrows: Array = []
var hover := NOWHERE
var _time := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(DOOR * 2 + CELL * TrainCar.ROWS, LABEL_H + WINDOW * 2 + CELL * 3)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(DOOR + (cell.x - 1) * CELL, LABEL_H + WINDOW + cell.y * CELL, CELL, CELL)


func cell_at(pos: Vector2) -> Vector2i:
	var x := pos.x - DOOR
	var y := pos.y - LABEL_H - WINDOW
	if x < 0 or y < 0:
		return NOWHERE
	var cell := Vector2i(int(x / CELL) + 1, int(y / CELL))
	return cell if car != null and car.in_bounds(cell) else NOWHERE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var c := cell_at(event.position)
		if c != hover:
			hover = c
			cell_hovered.emit(c)
	elif event is InputEventMouseButton and event.pressed:
		var c := cell_at(event.position)
		if c != NOWHERE:
			cell_clicked.emit(c, event.button_index)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and hover != NOWHERE:
		hover = NOWHERE
		cell_hovered.emit(NOWHERE)


func _draw() -> void:
	if car == null:
		return
	var font := get_theme_default_font()
	var width := CELL * TrainCar.ROWS
	# 排號：車頭在左。
	draw_string(font, Vector2(0, 15), "車頭", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#8c93a0"))
	for r in range(1, TrainCar.ROWS + 1):
		draw_string(font, Vector2(DOOR + (r - 1) * CELL, 16), str(r), HORIZONTAL_ALIGNMENT_CENTER, CELL, 14, Color("#b8bec9"))
	# 車窗與雨
	for y in [LABEL_H, LABEL_H + WINDOW + CELL * 3]:
		draw_rect(Rect2(DOOR, y, width, WINDOW), C_WINDOW)
		for i in 28:
			var x := DOOR + fposmod(i * 37.0 - _time * 60.0, width)
			var yy: float = y + fposmod(i * 5.0 + _time * 90.0, WINDOW - 4)
			draw_line(Vector2(x, yy), Vector2(x - 2, yy + 4), C_RAIN, 1.0)
	# 兩端緊急門
	for x in [0.0, DOOR + width]:
		var r := Rect2(x, LABEL_H + WINDOW + CELL, DOOR, CELL)
		draw_rect(r, C_DOOR)
		draw_string(font, r.position + Vector2(2, 38), "門", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.BLACK)
	# 格子
	for r in range(1, TrainCar.ROWS + 1):
		for lane in 3:
			var c := Vector2i(r, lane)
			var rect := cell_rect(c)
			draw_rect(rect, C_AISLE if lane == TrainCar.AISLE else C_SEAT)
			draw_rect(rect, C_GRID, false, 2.0)
			if car.salted.has(c):
				for k in 6:
					draw_circle(rect.position + Vector2(10 + k * 8, 54 - (k % 2) * 4), 2.0, Color.WHITE)
	# 可走／可選目標
	for c in move_cells:
		draw_rect(cell_rect(c).grow(-6), Color(C_TARGET, 0.18))
	for c in targets:
		draw_rect(cell_rect(c).grow(-3), C_TARGET, false, 2.0)
	if hover != NOWHERE:
		draw_rect(cell_rect(hover).grow(-1), Color(1, 1, 1, 0.5), false, 2.0)
	# 人
	for p in car.passengers:
		if not car.can_see(p.pos):
			continue
		var center := cell_rect(p.pos).get_center()
		var fill := C_PASSENGER
		if p.revealed:
			fill = C_ANOMALY
		elif p.tag == 2:
			fill = C_CLEARED
		draw_circle(center, 20.0, fill)
		if p.tag == 1 and not p.revealed:
			draw_arc(center, 24.0, 0, TAU, 32, C_SUSPECT, 3.0)
		if p.mark_seen == 1:
			draw_circle(center + Vector2(14, -14), 5.0, Color.BLACK)
		if p.heard:
			draw_string(font, center + Vector2(-26, -14), "♪", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#9fb4d9"))
		draw_string(font, center + Vector2(-20, 7), p.id, HORIZONTAL_ALIGNMENT_CENTER, 40, 20, Color("#1b1d22"))
	var pc := cell_rect(car.player).get_center()
	draw_rect(Rect2(pc - Vector2(16, 16), Vector2(32, 32)), C_PLAYER)
	draw_string(font, pc + Vector2(-16, 6), "你", HORIZONTAL_ALIGNMENT_CENTER, 32, 16, Color("#1b1d22"))
	# 黑暗：隧道裡看不見的格子蓋黑
	for r in range(1, TrainCar.ROWS + 1):
		for lane in 3:
			var c := Vector2i(r, lane)
			if not car.can_see(c):
				draw_rect(cell_rect(c), Color(0.02, 0.02, 0.04, 0.93))
	# 車燈閃爍：出隧道那一回合整節車廂忽明忽暗
	if car.is_flicker() and car.state == TrainCar.State.PLAYING:
		var a := 0.0 if fmod(_time, 1.3) > 0.2 else 0.35
		draw_rect(Rect2(DOOR, LABEL_H + WINDOW, width, CELL * 3), Color(0, 0, 0, a))
	# 移動箭頭：看到的隧道移動（淡藍）與懸停預覽（黃）
	for m in car.shown_moves:
		_arrow(cell_rect(m.from).get_center(), cell_rect(m.to).get_center(), C_SEEN_MOVE)
	for a in arrows:
		_arrow(cell_rect(a[0]).get_center(), cell_rect(a[1]).get_center(), C_ARROW)


func _arrow(from: Vector2, to: Vector2, color: Color) -> void:
	if from.distance_to(to) < 1.0:
		return
	var dir := (to - from).normalized()
	var tip := to - dir * 14.0
	var start := from + dir * 14.0
	draw_line(start, tip, color, 3.0)
	var side := dir.orthogonal() * 7.0
	draw_colored_polygon(PackedVector2Array([tip + dir * 8.0, tip + side, tip - side]), color)
