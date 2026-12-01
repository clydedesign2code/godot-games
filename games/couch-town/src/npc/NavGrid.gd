class_name NavGrid
extends RefCounted

## 走路用的格子地圖：把關卡切成 8px 的格子，哪一格站得下一個人是直接問物理世界（牆、桌子、樹、柵欄…）。
## 不用手放節點，所以地圖改了、或 AI 被追到路網外面（屋子後面、墓園裡）都還找得到路回來。
## NpcBrain 平常照舊走馬路中線的路網（看起來像在逛街）；只有「直線被擋住」或「人不在路網上」的那一段才問這裡。
## 之前沒有這個：AI 逃到屋子後面之後，只會朝最近的路網節點直直走、頂著牆，永遠回不來。

const CELL := 8
## 隔幾個物理幀重新掃一次障礙物（房間模式的柵欄會開會關，不能只掃一次）。
const REFRESH_FRAMES := 120
## 跟角色腳底的碰撞盒一樣大（Player.tscn：8×4，中心在腳底上方 2px），四邊各多留 1px。
const BODY := Vector2(10, 6)
const BODY_OFFSET := Vector2(0, -2)

var _world: World2D
var _region: Rect2i
var _origin: Vector2
var _grid := AStarGrid2D.new()
var _built_frame := -1


func _init(world: World2D, bounds: Rect2) -> void:
	_world = world
	_origin = bounds.position
	_region = Rect2i(0, 0, int(ceil(bounds.size.x / CELL)), int(ceil(bounds.size.y / CELL)))
	_grid.region = _region
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = _origin + Vector2(CELL, CELL) * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()


## from 走到 to 要經過的點（最後一個就是 to）；走不到就回傳空陣列。
func path(from: Vector2, to: Vector2) -> Array[Vector2]:
	_refresh()
	var out: Array[Vector2] = []
	var a := _free_cell(from)
	var b := _free_cell(to)
	if a.x < 0 or b.x < 0:
		return out
	var points := _grid.get_point_path(a, b)
	if points.is_empty():
		return out
	# 同一個方向連續的點只留轉彎的地方
	for i in range(1, points.size() - 1):
		var before := (points[i] - points[i - 1]).normalized()
		var after := (points[i + 1] - points[i]).normalized()
		if before.distance_to(after) > 0.01:
			out.append(points[i])
	if points.size() > 1 and _grid.is_point_solid(_cell(to)):
		out.append(points[points.size() - 1])   # 終點本身站不下：先到最近站得下的那一格
	out.append(to)
	return out


## 那個位置站得下一個人嗎。
func is_free(pos: Vector2) -> bool:
	_refresh()
	var c := _cell(pos)
	return _region.has_point(c) and not _grid.is_point_solid(c)


func _cell(pos: Vector2) -> Vector2i:
	var c := Vector2i(((pos - _origin) / CELL).floor())
	return c.clamp(_region.position, _region.end - Vector2i.ONE)


## pos 所在的格子；那格站不下就找附近最近、站得下的一格。找不到回傳 (-1, -1)。
func _free_cell(pos: Vector2) -> Vector2i:
	var c := _cell(pos)
	if not _grid.is_point_solid(c):
		return c
	var best := Vector2i(-1, -1)
	var best_d := INF
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			var n := c + Vector2i(dx, dy)
			if not _region.has_point(n) or _grid.is_point_solid(n):
				continue
			var d := _grid.get_point_position(n).distance_to(pos)
			if d < best_d:
				best = n
				best_d = d
	return best


func _refresh() -> void:
	var frame := Engine.get_physics_frames()
	if _built_frame >= 0 and frame - _built_frame < REFRESH_FRAMES:
		return
	_built_frame = frame
	var space := _world.direct_space_state
	var box := RectangleShape2D.new()
	box.size = BODY
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.collision_mask = 1   # 只看不會動的東西（牆、家具、柵欄）；人在第 2 層
	for y in range(_region.size.y):
		for x in range(_region.size.x):
			var c := Vector2i(x, y)
			query.transform = Transform2D(0.0, _grid.get_point_position(c) + BODY_OFFSET)
			_grid.set_point_solid(c, not space.intersect_shape(query, 1).is_empty())
