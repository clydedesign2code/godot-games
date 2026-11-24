class_name StreetCafe
extends Node2D

## 灰盒切片 1：一小段街道＋一間咖啡廳，兩人同屏。
## 驗證：兩人能一起走、一起進店坐下、再各自離開；鏡頭永遠同時框住兩人。

signal together_changed(table_id: String, together: bool)

@onready var world: Node2D = $World
@onready var camera: SharedCamera = $SharedCamera
@onready var roof: CafeRoof = $World/Cafe/Roof

var _together_table := ""


func _ready() -> void:
	# 用玩家自己的訊號（狀態切換完成後才發出），不用椅子的 occupied_changed。
	for p in players():
		p.sat_down.connect(_on_seat_changed.unbind(1))
		p.stood_up.connect(_on_seat_changed.unbind(1))
	camera.snap_now()


func players() -> Array[Player]:
	return camera.players()


func player(index: int) -> Player:
	for p in players():
		if p.player_index == index:
			return p
	return null


func tables() -> Array[CafeTable]:
	var out: Array[CafeTable] = []
	for node in find_children("*", "CafeTable", true, false):
		out.append(node as CafeTable)
	return out


## 所有玩家都坐在同一張桌子時回傳該桌 id，否則回傳空字串。
func shared_table() -> String:
	var id := ""
	for p in players():
		if not p.is_sitting() or p.seat.table_id == "":
			return ""
		if id == "":
			id = p.seat.table_id
		elif id != p.seat.table_id:
			return ""
	return id


func _on_seat_changed(_player: Player) -> void:
	var id := shared_table()
	if id == _together_table:
		return
	if _together_table != "":
		together_changed.emit(_together_table, false)
	_together_table = id
	for table in tables():
		table.together = table.table_id == id and id != ""
	if id != "":
		together_changed.emit(id, true)
