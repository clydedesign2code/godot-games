extends Node2D

## 探索切片共用關卡腳本（P1 移動場景與 P2 環路灰盒共用）。
## 鏡頭邊界與掉落重置高度由關卡設定，不寫死在 Player.tscn。

@export var camera_bounds: Rect2i = Rect2i(0, 0, 2400, 1080)
@export var fall_reset_y: float = 1250.0

@onready var player: Player = $Player

var _spawn_position: Vector2

func _ready() -> void:
	GameManager.current_state = GameManager.GameState.PLAYING
	_spawn_position = player.global_position
	player.set_camera_limits(camera_bounds)
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.make_current()

func _physics_process(_delta: float) -> void:
	if player.global_position.y > fall_reset_y:
		_reset_player()

func _reset_player() -> void:
	player.global_position = _spawn_position
	player.velocity = Vector2.ZERO
