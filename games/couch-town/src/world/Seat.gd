@tool
class_name Seat
extends Node2D

## 可以坐的椅子。不擋路；玩家站在旁邊按互動就會坐上去。
## 原點在椅腳底；facing 是坐下後面向的方向（朝桌子）。

signal occupied_changed(seat: Seat)

@export var facing := Vector2.RIGHT:
	set(value):
		facing = value
		queue_redraw()
## 同一張桌子的椅子用相同 table_id；兩位玩家坐同一桌時關卡會有反應。
@export var table_id := ""

var occupant: Node2D = null
var _hints: Array[Node2D] = []

# 側面木椅（面向右：椅背在左）。o 輪廓、w 木、W 暗木、m 坐墊、M 坐墊暗面
const CHAIR := [
	".o......",
	"owo.....",
	"owo.....",
	"owo.....",
	"owoooooo",
	"owmmmmmo",
	"oWMMMMMo",
	".oWoooWo",
	".oWo.oWo",
	".oo..oo.",
]


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("seats")


func is_free() -> bool:
	return occupant == null


func sit_position() -> Vector2:
	# 稍微往下，讓坐著的玩家在 y-sort 時畫在椅子前面。
	return global_position + Vector2(0, 1)


func set_occupant(who: Node2D) -> void:
	if occupant == who:
		return
	occupant = who
	queue_redraw()
	occupied_changed.emit(self)


func add_hint(who: Node2D) -> void:
	if who not in _hints:
		_hints.append(who)
		queue_redraw()


func remove_hint(who: Node2D) -> void:
	if who in _hints:
		_hints.erase(who)
		queue_redraw()


func _draw() -> void:
	PixelArt.ellipse(self, Rect2(-3, -2, 9, 3), Palette.SHADOW)
	var legend := {
		"o": Palette.INK, "w": Palette.WOOD_LIGHT, "W": Palette.WOOD_DARK,
		"m": Palette.MUSTARD, "M": Palette.MUSTARD_DARK,
	}
	if not _hints.is_empty() and occupant == null:
		legend["o"] = _hints[0].get("body_color")
	PixelArt.sprite(self, Vector2(-4, -10), PackedStringArray(CHAIR), legend, facing.x < 0.0)
