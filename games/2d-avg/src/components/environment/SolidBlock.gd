@tool
class_name SolidBlock
extends StaticBody2D

## 灰盒地形塊。節點 position = 方塊左上角（即行走面左端）。
## 自動建立碰撞與 GroundSurface 視覺（皆為 internal 子節點，不寫入 .tscn）。
## one_way = true 時為可由下方跳穿的木板 / 鷹架。

@export var size: Vector2 = Vector2(400, 60):
	set(value):
		size = value
		_rebuild()
@export var one_way: bool = false:
	set(value):
		one_way = value
		_rebuild()
@export var surface_color: Color = Color("779b64"):
	set(value):
		surface_color = value
		_rebuild()
@export var body_color: Color = Color("455951"):
	set(value):
		body_color = value
		_rebuild()
@export var detail_seed: int = 7:
	set(value):
		detail_seed = value
		_rebuild()

var _shape_node: CollisionShape2D
var _visual: Node2D

const GroundSurfaceScript := preload("res://src/components/environment/GroundSurface.gd")


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _shape_node == null:
		_shape_node = CollisionShape2D.new()
		_shape_node.shape = RectangleShape2D.new()
		add_child(_shape_node, false, Node.INTERNAL_MODE_FRONT)
	if _visual == null:
		_visual = Node2D.new()
		_visual.set_script(GroundSurfaceScript)
		add_child(_visual, false, Node.INTERNAL_MODE_FRONT)

	(_shape_node.shape as RectangleShape2D).size = size
	_shape_node.position = size * 0.5
	_shape_node.one_way_collision = one_way

	_visual.width = size.x
	_visual.body_height = size.y
	_visual.top_depth = minf(20.0, size.y)
	_visual.grass_color = surface_color
	_visual.earth_color = body_color
	_visual.detail_seed = detail_seed


## 行走面世界座標矩形（測試與鏡頭計算用）。
func get_world_rect() -> Rect2:
	return Rect2(global_position, size)
