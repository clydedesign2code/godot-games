@tool
class_name PlankSlot
extends Node2D

## 短木板的預留擺放位（P2 灰盒）。
## 平時只畫虛線標記；開發鍵切換「替身木板」以測試木板就位後的路線。
## P3 會由正式的「拿起、搬運、放下」規則呼叫 set_deployed()。
## start / end 為行走面兩端的本地座標（木板頂面）。

signal deployed_changed(deployed: bool)

@export_enum("bridge", "ramp") var usage: String = "bridge"
@export var start: Vector2 = Vector2.ZERO:
	set(value):
		start = value
		queue_redraw()
@export var end: Vector2 = Vector2(360, 0):
	set(value):
		end = value
		queue_redraw()
@export var thickness: float = 16.0
## 開發用切換鍵（實體按鍵）。KEY_NONE 表示不綁定。
@export var dev_toggle_key: Key = KEY_NONE

var deployed: bool = false

var _body: StaticBody2D
var _polygon: CollisionPolygon2D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_body = StaticBody2D.new()
	_polygon = CollisionPolygon2D.new()
	_polygon.polygon = _plank_polygon()
	_polygon.disabled = true
	_body.add_child(_polygon)
	add_child(_body)


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or dev_toggle_key == KEY_NONE:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == dev_toggle_key:
		set_deployed(not deployed)
		get_viewport().set_input_as_handled()


func set_deployed(value: bool) -> void:
	if deployed == value:
		return
	deployed = value
	if _polygon:
		_polygon.set_deferred("disabled", not deployed)
	queue_redraw()
	deployed_changed.emit(deployed)


func _plank_polygon() -> PackedVector2Array:
	var down := Vector2(0, thickness)
	return PackedVector2Array([start, end, end + down, start + down])


func _draw() -> void:
	if deployed and not Engine.is_editor_hint():
		draw_colored_polygon(_plank_polygon(), Color("b0834f"))
		draw_line(start, end, Color("d6a96a"), 3.0)
		return
	# 虛線標記：提示這裡「少了什麼」，不寫字。
	var dir := (end - start)
	var length := dir.length()
	if length <= 0.0:
		return
	dir /= length
	var t := 0.0
	while t < length:
		var seg_end := minf(t + 18.0, length)
		draw_line(start + dir * t, start + dir * seg_end, Color(0.92, 0.82, 0.6, 0.55), 3.0)
		t += 30.0
	draw_circle(start, 5.0, Color(0.92, 0.82, 0.6, 0.7))
	draw_circle(end, 5.0, Color(0.92, 0.82, 0.6, 0.7))
