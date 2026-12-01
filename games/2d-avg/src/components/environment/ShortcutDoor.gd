class_name ShortcutDoor
extends StaticBody2D

## 只能從一側打開的捷徑門。節點 position = 門板左上角。
## 玩家站在「內側」範圍內按 interact → 門開（碰撞關閉）並保持開啟。
## 從外側按 interact 只會晃一下，作為「這扇門從另一邊才打得開」的回饋。
## P3 會在此加入「會自動彈回、需用木板撐住」的規則。

signal opened
signal rattled

## -1 = 左側是內側，1 = 右側是內側
@export_enum("Left:-1", "Right:1") var inside_side: int = -1
@export var door_size: Vector2 = Vector2(80, 160)
@export var reach: float = 90.0

var is_open: bool = false

var _shape_node: CollisionShape2D
var _panel: Polygon2D
var _handle: Polygon2D
var _inside_zone: Area2D
var _outside_zone: Area2D
var _player_inside: bool = false
var _player_outside: bool = false
var _rattle_tween: Tween


func _ready() -> void:
	_shape_node = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = door_size
	_shape_node.shape = rect
	_shape_node.position = door_size * 0.5
	add_child(_shape_node)

	_panel = Polygon2D.new()
	_panel.polygon = PackedVector2Array([Vector2.ZERO, Vector2(door_size.x, 0), door_size, Vector2(0, door_size.y)])
	_panel.color = Color("7d8a91")
	add_child(_panel)
	# 鐵皮橫紋
	for i in range(1, 5):
		var rib := Polygon2D.new()
		var y := door_size.y * i / 5.0
		rib.polygon = PackedVector2Array([Vector2(4, y - 2), Vector2(door_size.x - 4, y - 2), Vector2(door_size.x - 4, y + 2), Vector2(4, y + 2)])
		rib.color = Color("5f6b72")
		_panel.add_child(rib)

	# 門把只畫在內側，外側看是平板 → 視覺上暗示「只有另一邊能開」
	_handle = Polygon2D.new()
	var hx := 6.0 if inside_side < 0 else door_size.x - 18.0
	_handle.polygon = PackedVector2Array([Vector2(hx, door_size.y * 0.5 - 8), Vector2(hx + 12, door_size.y * 0.5 - 8), Vector2(hx + 12, door_size.y * 0.5 + 8), Vector2(hx, door_size.y * 0.5 + 8)])
	_handle.color = Color("e0b04f")
	_panel.add_child(_handle)

	_inside_zone = _make_zone(inside_side)
	_outside_zone = _make_zone(-inside_side)
	_inside_zone.body_entered.connect(func(b): if b is Player: _player_inside = true)
	_inside_zone.body_exited.connect(func(b): if b is Player: _player_inside = false)
	_outside_zone.body_entered.connect(func(b): if b is Player: _player_outside = true)
	_outside_zone.body_exited.connect(func(b): if b is Player: _player_outside = false)


func _make_zone(side: int) -> Area2D:
	var zone := Area2D.new()
	zone.collision_layer = 0
	zone.collision_mask = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(reach, door_size.y)
	shape.shape = rect
	var cx := -reach * 0.5 if side < 0 else door_size.x + reach * 0.5
	shape.position = Vector2(cx, door_size.y * 0.5)
	zone.add_child(shape)
	add_child(zone)
	return zone


func _physics_process(_delta: float) -> void:
	if is_open or GameManager.current_state != GameManager.GameState.PLAYING:
		return
	if not Input.is_action_just_pressed("interact"):
		return
	if _player_inside:
		open()
	elif _player_outside:
		_rattle()


func can_open_from_player() -> bool:
	return _player_inside and not is_open


func open() -> void:
	if is_open:
		return
	is_open = true
	_shape_node.set_deferred("disabled", true)
	# 灰盒表現：門板往內側甩成窄條
	var t := create_tween()
	t.tween_property(_panel, "scale:x", 0.15, 0.18)
	if inside_side > 0:
		t.parallel().tween_property(_panel, "position:x", door_size.x * 0.85, 0.18)
	opened.emit()


func _rattle() -> void:
	rattled.emit()
	if _rattle_tween and _rattle_tween.is_valid():
		_rattle_tween.kill()
	_panel.position.x = 0.0
	_rattle_tween = create_tween()
	for offset in [3.0, -3.0, 2.0, 0.0]:
		_rattle_tween.tween_property(_panel, "position:x", offset, 0.04)
