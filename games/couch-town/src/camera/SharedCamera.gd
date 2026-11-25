class_name SharedCamera
extends Camera2D

## 同屏共用鏡頭：跟隨所有真人玩家腳底的中點，不縮放（保持像素整數倍）。
## 單人測試時 P2 由 AI 控制，鏡頭只跟真人，NPC 可以自己走出畫面。
## 兩人同框的保證來自 clamp_velocity：玩家不能離其他人太遠，
## 走到畫面邊緣會被「牽住」。上方留比較多邊距，因為角色往上高約 23px。

## 腳底到畫面邊緣的最小距離（左、上、右、下）。
@export var margin_left := 14.0
@export var margin_top := 32.0
@export var margin_right := 14.0
@export var margin_bottom := 10.0
@export var follow_speed := 10.0
## 關卡邊界；鏡頭中心不會讓畫面超出這個範圍。
@export var bounds := Rect2(0, 0, 640, 240)

var _smoothed := Vector2.ZERO
var _initialized := false


func _ready() -> void:
	add_to_group("shared_camera")
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	position_smoothing_enabled = false
	make_current()


func view_size() -> Vector2:
	return get_viewport_rect().size / zoom


## 兩人腳底之間允許的最大距離。
func max_span() -> Vector2:
	var view := view_size()
	return Vector2(view.x - margin_left - margin_right, view.y - margin_top - margin_bottom)


func players() -> Array[Player]:
	var out: Array[Player] = []
	for node in get_tree().get_nodes_in_group("players"):
		if node is Player:
			out.append(node)
	return out


## 鏡頭要框住的玩家：AI 控制的 NPC 與待在建築裡的人不算。
func framed_players() -> Array[Player]:
	var out: Array[Player] = []
	for p in players():
		if not p.ai_controlled and not p.away:
			out.append(p)
	return out


func target_center() -> Vector2:
	var list := framed_players()
	if list.is_empty():
		return global_position
	var lo := list[0].global_position
	var hi := lo
	for p in list:
		lo = lo.min(p.global_position)
		hi = hi.max(p.global_position)
	var mid := (lo + hi) * 0.5
	# 上下邊距不同：把中心往上挪，讓腳底框正好落在可用範圍中間。
	mid.y += (margin_bottom - margin_top) * 0.5
	mid.x += (margin_right - margin_left) * 0.5
	return _clamp_to_bounds(mid)


func _clamp_to_bounds(center: Vector2) -> Vector2:
	var half := view_size() * 0.5
	var out := center
	out.x = clampf(out.x, bounds.position.x + half.x, bounds.end.x - half.x)
	out.y = clampf(out.y, bounds.position.y + half.y, bounds.end.y - half.y)
	return out


func snap_now() -> void:
	_smoothed = target_center()
	_initialized = true
	global_position = _smoothed.round()
	force_update_scroll()


func _physics_process(delta: float) -> void:
	if not _initialized:
		snap_now()
		return
	var target := target_center()
	_smoothed = _smoothed.lerp(target, 1.0 - exp(-follow_speed * delta))
	global_position = _smoothed.round()


## 限制玩家速度，讓他下一步不會離其他玩家超過 max_span。
func clamp_velocity(who: Player, vel: Vector2, delta: float) -> Vector2:
	if delta <= 0.0 or who.ai_controlled:
		return vel
	var span := max_span()
	var lo := Vector2(-INF, -INF)
	var hi := Vector2(INF, INF)
	for other in framed_players():
		if other == who:
			continue
		for point in other.leash_points():
			lo = lo.max(point - span)
			hi = hi.min(point + span)
	var pos := who.global_position
	var out := vel
	if pos.x + out.x * delta > hi.x:
		out.x = minf(out.x, maxf(0.0, (hi.x - pos.x) / delta))
	if pos.x + out.x * delta < lo.x:
		out.x = maxf(out.x, minf(0.0, (lo.x - pos.x) / delta))
	if pos.y + out.y * delta > hi.y:
		out.y = minf(out.y, maxf(0.0, (hi.y - pos.y) / delta))
	if pos.y + out.y * delta < lo.y:
		out.y = maxf(out.y, minf(0.0, (lo.y - pos.y) / delta))
	return out


## 目前畫面在世界中的範圍（測試用）。鏡頭沒有 drag／smoothing／limit，
## 位置就是畫面中心；邊界由 _clamp_to_bounds 處理。
func view_rect() -> Rect2:
	var size := view_size()
	return Rect2(global_position - size * 0.5, size)
