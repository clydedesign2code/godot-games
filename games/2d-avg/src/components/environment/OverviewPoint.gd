class_name OverviewPoint
extends Area2D

## 觀察點：玩家進入範圍時切換到俯瞰鏡頭，離開後回到玩家鏡頭。
## 「回望」地標只有在這個尺度下才拼得出形狀。

signal overview_entered
signal overview_exited

@export var overview_camera: Camera2D
@export var zone_size: Vector2 = Vector2(300, 140)

var is_active: bool = false
var _player: Player


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = zone_size
	shape.shape = rect
	shape.position = Vector2(zone_size.x * 0.5, -zone_size.y * 0.5)
	add_child(shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if not body is Player or overview_camera == null:
		return
	_player = body
	is_active = true
	overview_camera.make_current()
	overview_entered.emit()


func _on_body_exited(body: Node2D) -> void:
	if body != _player:
		return
	is_active = false
	var cam := _player.get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.make_current()
	overview_exited.emit()
