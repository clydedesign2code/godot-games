class_name Player
extends CharacterBody2D

## 同屏玩家：俯視八方向走動、在椅子旁按互動坐下／站起、按變身鍵切換型態。
## 型態：人類 → 殭屍（跳著走、雙臂平舉）→ 狼人（駝背、跑得快）→ 人類。變身時冒一團煙、短暫停住。
## 原點在腳底；外觀由 PlayerPuppet 依關節角度畫出；移動受 SharedCamera 牽制，兩人永遠同框。

signal sat_down(player: Player, seat: Seat)
signal stood_up(player: Player, seat: Seat)
signal form_changed(player: Player, form: Form)

enum State { WALK, SIT }
enum Form { HUMAN, JIANGSHI, WEREWOLF }

@export_range(1, 2) var player_index := 1
@export var speed := 64.0
@export var acceleration := 700.0
@export var seat_reach := 12.0
## 殭屍：只在跳起來的時候前進。
@export var hop_speed := 90.0
@export var hop_cycle := 0.45
## 狼人：比人跑得快、加速也快。
@export var werewolf_speed := 100.0
@export var werewolf_acceleration := 1000.0
## 變身時間（秒）：一半時換外觀，整段期間站著不動。
@export var transform_time := 0.5

const HOP_AIR := 0.65   # 跳躍週期裡在空中的比例
const FORM_NAMES := ["human", "jiangshi", "werewolf"]

var state: State = State.WALK
var form: Form = Form.HUMAN
var seat: Seat = null
var facing := Vector2.DOWN
var body_color := Palette.P1
var dark_color := Palette.P1_DARK
var hair_color := Palette.P1_HAIR
var hair_dark := Palette.P1_HAIR_DARK

## 指定姿勢（PlayerPuppet.POSE_NAMES 之一）；空字串 = 依狀態自動選。
var pose_override := ""
## 姿勢時間；負值 = 用實際時間。
var pose_time := -1.0

var _camera: SharedCamera
var _hint_seat: Seat = null
var _stand_position := Vector2.ZERO
var _walk_time := 0.0
var _hop_t := 0.0
var _hop_dir := Vector2.ZERO
var _transform_left := 0.0
var _pending_form: Form = Form.HUMAN
var _actions: Dictionary = {}


func _ready() -> void:
	add_to_group("players")
	var colors := Palette.player_colors(player_index)
	body_color = colors[0]
	dark_color = colors[1]
	hair_color = colors[2]
	hair_dark = colors[3]
	for verb in ["left", "right", "up", "down", "interact", "transform"]:
		_actions[verb] = StringName("p%d_%s" % [player_index, verb])


func _physics_process(delta: float) -> void:
	if _camera == null:
		_camera = get_tree().get_first_node_in_group("shared_camera") as SharedCamera
	match state:
		State.WALK:
			if _transform_left > 0.0:
				_update_transform(delta)
			else:
				_walk(delta)
		State.SIT:
			if Input.is_action_just_pressed(_actions["interact"]):
				stand_up()
	queue_redraw()


func _process(_delta: float) -> void:
	# 物理處理關掉時（姿勢表）也要更新動畫
	if not is_physics_processing():
		queue_redraw()


func move_input() -> Vector2:
	return Input.get_vector(_actions["left"], _actions["right"], _actions["up"], _actions["down"])


func _walk(delta: float) -> void:
	var wish := move_input()
	match form:
		Form.JIANGSHI:
			_hop_move(wish, delta)
		Form.WEREWOLF:
			velocity = velocity.move_toward(wish * werewolf_speed, werewolf_acceleration * delta)
		_:
			velocity = velocity.move_toward(wish * speed, acceleration * delta)
	if _camera != null:
		velocity = _camera.clamp_velocity(self, velocity, delta)
	move_and_slide()
	if wish.length() > 0.2:
		facing = _snap_facing(wish)
		_walk_time += delta
	else:
		_walk_time = 0.0
	_update_hint()
	if Input.is_action_just_pressed(_actions["interact"]) and _hint_seat != null:
		sit_on(_hint_seat)
	elif Input.is_action_just_pressed(_actions["transform"]):
		start_transform()


## 殭屍跳躍：有輸入（或還在空中）時跳躍計時才前進；只有在空中那段會移動。
func _hop_move(wish: Vector2, delta: float) -> void:
	var holding := wish.length() > 0.2
	if holding:
		_hop_dir = wish.limit_length(1.0)
	if holding or (_hop_t > 0.0 and is_hop_airborne()):
		_hop_t += delta
		if _hop_t >= hop_cycle:
			_hop_t = fmod(_hop_t, hop_cycle) if holding else 0.0
	else:
		_hop_t = 0.0
	velocity = _hop_dir * hop_speed if (_hop_t > 0.0 and is_hop_airborne()) else Vector2.ZERO


func is_hop_airborne() -> bool:
	return _hop_t / hop_cycle < HOP_AIR


## 開始變身：人類 → 殭屍 → 狼人 → 人類。坐著或正在變身時不能變。
func start_transform() -> void:
	if state == State.SIT or _transform_left > 0.0:
		return
	_pending_form = [Form.JIANGSHI, Form.WEREWOLF, Form.HUMAN][int(form)]
	_transform_left = transform_time
	velocity = Vector2.ZERO
	_hop_t = 0.0
	_set_hint(null)


func _update_transform(delta: float) -> void:
	var before := _transform_left
	_transform_left = maxf(0.0, _transform_left - delta)
	velocity = Vector2.ZERO
	var half := transform_time * 0.5
	if before > half and _transform_left <= half:
		form = _pending_form
		form_changed.emit(self, form)


func is_transforming() -> bool:
	return _transform_left > 0.0


func form_name() -> String:
	return FORM_NAMES[int(form)]


func nearest_free_seat() -> Seat:
	var best: Seat = null
	var best_d := seat_reach
	for node in get_tree().get_nodes_in_group("seats"):
		var s := node as Seat
		if s == null or not s.is_free():
			continue
		var d := global_position.distance_to(s.global_position)
		if d <= best_d:
			best = s
			best_d = d
	return best


func sit_on(target: Seat) -> void:
	if target == null or not target.is_free() or state == State.SIT:
		return
	_set_hint(null)
	_stand_position = global_position
	seat = target
	state = State.SIT
	velocity = Vector2.ZERO
	_hop_t = 0.0
	facing = target.facing
	$Shape.set_deferred("disabled", true)
	global_position = target.sit_position()
	seat.set_occupant(self)
	sat_down.emit(self, target)


func stand_up() -> void:
	if state != State.SIT:
		return
	var left := seat
	seat = null
	state = State.WALK
	global_position = _stand_position
	$Shape.set_deferred("disabled", false)
	left.set_occupant(null)
	stood_up.emit(self, left)


func is_sitting() -> bool:
	return state == State.SIT


## 鏡頭牽制要考慮的位置。坐著時也算上站起來會回到的位置，
## 避免另一人趁坐下時走遠、站起來後跑出畫面。
func leash_points() -> Array[Vector2]:
	if state == State.SIT:
		return [global_position, _stand_position]
	return [global_position]


## 角色目前大概佔的畫面範圍（世界座標），含跳起來的高度。
func visual_rect() -> Rect2:
	var r := PlayerPuppet.bounds(_look())
	if form == Form.JIANGSHI:
		r = r.grow_individual(0, 4, 0, 0)
	return Rect2(global_position + r.position, r.size)


func _update_hint() -> void:
	_set_hint(nearest_free_seat())


func _set_hint(target: Seat) -> void:
	if target == _hint_seat:
		return
	if _hint_seat != null:
		_hint_seat.remove_hint(self)
	_hint_seat = target
	if _hint_seat != null:
		_hint_seat.add_hint(self)


func _snap_facing(v: Vector2) -> Vector2:
	if absf(v.x) >= absf(v.y):
		return Vector2.RIGHT if v.x > 0.0 else Vector2.LEFT
	return Vector2.DOWN if v.y > 0.0 else Vector2.UP


const HINT_ARROW := [
	"ooooooo",
	"occccco",
	".occco.",
	"..oco..",
	"...o...",
]
## 一個完整步態週期（秒）與每週期的格數（量化，避免四肢像素抖動）。
const WALK_CYCLE := 0.6
const RUN_CYCLE := 0.42
const WALK_FRAMES := 8


func _look() -> Dictionary:
	var colors := {"shirt": body_color, "shirt_dark": dark_color, "hair": hair_color, "hair_dark": hair_dark}
	return PlayerPuppet.look(form_name(), colors)


func _view() -> String:
	if facing == Vector2.UP:
		return "back"
	if facing == Vector2.LEFT or facing == Vector2.RIGHT:
		return "side"
	return "front"


func _cycle_phase(cycle: float) -> float:
	return floorf(fmod(_walk_time / cycle, 1.0) * WALK_FRAMES) / WALK_FRAMES


## 目前要畫的姿勢名稱與時間。pose_override 不為空時優先（之後的誇張動作、姿勢表都走這裡）。
func current_pose() -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	if pose_override != "":
		return [pose_override, pose_time if pose_time >= 0.0 else now]
	if _transform_left > 0.0:
		return ["transform", now]
	if state == State.SIT:
		return ["sit", 0.0]
	match form:
		Form.JIANGSHI:
			if _hop_t > 0.0:
				return ["hop", _hop_t / hop_cycle]
			return ["js_stand", 0.0]
		Form.WEREWOLF:
			if _walk_time > 0.0:
				return ["run", _cycle_phase(RUN_CYCLE)]
			return ["prowl", now]
	if _walk_time > 0.0:
		return ["walk", _cycle_phase(WALK_CYCLE)]
	return ["idle", now]


func _draw() -> void:
	var view := _view()
	var info := current_pose()
	var pose := PlayerPuppet.pose(info[0], view, info[1])
	var look := _look()
	if state != State.SIT and int(pose["drop"]) >= -1:
		PixelArt.ellipse(self, Rect2(-5, -2, 11, 4), Palette.SHADOW)
	elif state != State.SIT:
		PixelArt.ellipse(self, Rect2(-3, -2, 8, 3), Palette.SHADOW)   # 跳起來時影子變小
	PlayerPuppet.draw(self, view, facing == Vector2.LEFT, pose, look)
	if _transform_left > 0.0:
		_draw_puff(1.0 - _transform_left / transform_time)
	# 「可以坐」提示：頭上的小箭頭（椅子外框常被自己擋住）
	if _hint_seat != null:
		var y := -33.0 + (1.0 if (Time.get_ticks_msec() / 250) % 2 == 0 else 0.0)
		PixelArt.sprite(self, Vector2(-3, y), PackedStringArray(HINT_ARROW), {"o": Palette.INK, "c": body_color})


## 變身煙霧：中間閃一下白光蓋住換裝，外圈一圈煙往外擴散、變小、變淡。
func _draw_puff(k: float) -> void:
	var center := Vector2(0, -13)
	if k > 0.3 and k < 0.7:
		PixelArt.ellipse(self, Rect2(center.x - 9, center.y - 12, 18, 22), Color(Palette.PAPER, 0.85))
	var radius := 5.0 + 13.0 * k
	var size := maxf(2.0, 7.0 - 5.0 * k)
	var alpha := clampf(1.2 - k, 0.0, 1.0)
	for i in range(10):
		var a := TAU * i / 10.0 + k * 0.8
		var p := center + Vector2(cos(a) * radius, sin(a) * radius * 0.75)
		var r := Rect2(floorf(p.x - size / 2.0), floorf(p.y - size / 2.0), ceilf(size), ceilf(size))
		PixelArt.ellipse(self, r.grow(1), Color(Palette.STONE_DARK, alpha * 0.6))
		PixelArt.ellipse(self, r, Color(Palette.PAPER, alpha))
		if i % 3 == 0:
			draw_rect(Rect2(floorf(p.x), floorf(p.y - size), 1, 1), Color(body_color, alpha))
