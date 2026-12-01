class_name Player
extends CharacterBody2D

## 探索玩家控制器（橫向平台移動）。
## 場景結構（Player.tscn）：
##   Player (CharacterBody2D)
##   ├── StateMachine
##   │   ├── IdleState
##   │   ├── WalkState
##   │   ├── AirState
##   │   └── InteractState
##   └── Visual

@export_group("Movement")
@export var walk_speed: float = 240.0
@export var run_speed: float = 380.0
@export var ground_acceleration: float = 1800.0
@export var ground_deceleration: float = 2200.0
@export var air_acceleration: float = 1050.0
@export var gravity: float = 1700.0
@export var max_fall_speed: float = 900.0
@export var jump_velocity: float = 620.0
@export_range(0.0, 0.3, 0.01) var coyote_time: float = 0.12
@export_range(0.0, 0.3, 0.01) var jump_buffer_time: float = 0.12
@export_range(0.1, 1.0, 0.05) var jump_cut_multiplier: float = 0.45

@onready var state_machine: StateMachine = $StateMachine
@onready var visual: Node2D = $Visual

var _coyote_time_left: float = 0.0
var _jump_buffer_time_left: float = 0.0

## 非空字串表示玩家正持有道具準備使用
var selected_item_id: String = ""

## 目前在範圍內可互動的 Hotspot
var nearby_hotspot: HotspotComponent = null

func _ready() -> void:
	EventBus.hotspot_clicked.connect(_on_hotspot_clicked)

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	# 靠近時按 interact 鍵觸發
	if event.is_action_pressed("interact") and nearby_hotspot != null:
		nearby_hotspot._activate()

## 由移動狀態每個 physics frame 呼叫。Player 擁有共同物理規則，狀態只負責語意切換。
func simulate_platform_motion(delta: float) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		_simulate_locked_motion(delta)
		return

	_update_jump_windows(delta)

	var direction := Input.get_axis("move_left", "move_right")
	var target_speed := direction * (run_speed if Input.is_action_pressed("run") else walk_speed)
	var acceleration := ground_acceleration if is_on_floor() else air_acceleration

	if is_zero_approx(direction) and is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, ground_deceleration * delta)
	else:
		velocity.x = move_toward(velocity.x, target_speed, acceleration * delta)

	if not is_on_floor():
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	elif velocity.y > 0.0:
		velocity.y = 0.0

	if _jump_buffer_time_left > 0.0 and _coyote_time_left > 0.0:
		velocity.y = -jump_velocity
		_jump_buffer_time_left = 0.0
		_coyote_time_left = 0.0

	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= jump_cut_multiplier

	move_and_slide()

	if not is_zero_approx(direction):
		visual.scale.x = -absf(visual.scale.x) if direction < 0.0 else absf(visual.scale.x)

	# 讓落地前輸入的跳躍可以在下一個 physics frame 觸發。
	if is_on_floor():
		_coyote_time_left = coyote_time

func _simulate_locked_motion(delta: float) -> void:
	_jump_buffer_time_left = 0.0
	velocity.x = 0.0
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	elif velocity.y > 0.0:
		velocity.y = 0.0
	move_and_slide()

## 由關卡設定鏡頭邊界（世界座標）。
func set_camera_limits(bounds: Rect2i) -> void:
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	cam.limit_left = bounds.position.x
	cam.limit_top = bounds.position.y
	cam.limit_right = bounds.end.x
	cam.limit_bottom = bounds.end.y
	cam.reset_smoothing()

func has_move_input() -> bool:
	return not is_zero_approx(Input.get_axis("move_left", "move_right"))

func _update_jump_windows(delta: float) -> void:
	if Input.is_action_just_pressed("jump"):
		_jump_buffer_time_left = jump_buffer_time
	else:
		_jump_buffer_time_left = maxf(_jump_buffer_time_left - delta, 0.0)

	if is_on_floor():
		_coyote_time_left = coyote_time
	else:
		_coyote_time_left = maxf(_coyote_time_left - delta, 0.0)

# ─── 互動 ────────────────────────────────────────────────
func _on_hotspot_clicked(hotspot_id: String, _verb: String) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	if selected_item_id != "":
		EventBus.item_used_on.emit(selected_item_id, hotspot_id)
		deselect_item()
		return
	state_machine.transition_to("interact")

# ─── 道具選取模式 ────────────────────────────────────────
func select_item(item_id: String) -> void:
	selected_item_id = item_id
	CursorManager.set_cursor("use")

func deselect_item() -> void:
	selected_item_id = ""
	CursorManager.reset_cursor()
