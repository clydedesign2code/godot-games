extends Node2D

@onready var player: Player = $Player

var _spawn_position: Vector2

func _ready() -> void:
	GameManager.current_state = GameManager.GameState.PLAYING
	_spawn_position = player.global_position

func _physics_process(_delta: float) -> void:
	if player.global_position.y > 1250.0:
		_reset_player()

func _reset_player() -> void:
	player.global_position = _spawn_position
	player.velocity = Vector2.ZERO
