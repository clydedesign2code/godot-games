class_name Player
extends CharacterBody2D

## 鎮上的一個角色（真人玩家、AI 朋友、鎮民都是這個）：俯視八方向走動、互動、憋氣。
## 型態：人類、殭屍（跳著走）、狼人（跑得快）、道士（上香才會變，全鎮只能一位；變身鍵＝揮桃木劍）、
## 醉拳師傅（喝酒才會變，會退；變身鍵＝出拳）。哪些事在哪種玩法可以做，寫在 Rules（規則表）。
## 互動的東西（香爐、符咒桌、酒甕、棺材、被貼符的殭屍）都走同一套介面，見 nearest_interactable()。
## 原點在腳底；外觀由 PlayerPuppet 依關節角度畫出；移動受 SharedCamera 牽制，兩人永遠同框。

signal sat_down(player: Player, seat: Seat)
signal stood_up(player: Player, seat: Seat)
signal form_changed(player: Player, form: Form)
signal caught(player: Player, by: Player)
signal swung(player: Player)
signal hit(player: Player, by: Player)
signal died(player: Player)
signal infected(player: Player)
signal revived(player: Player)
## 道士被咬後沒有及時對自己貼符：咬痕發作了（一間一間由模式決定後果：扣命或換邊）。
signal bite_took_hold(player: Player, by: Player)

enum State { WALK, SIT }
enum Form { HUMAN, JIANGSHI, WEREWOLF, TAOIST, FIGHTER, EXORCIST }

## 1、2 是玩家；3 以後是鎮民（一定由 AI 控制）。
@export_range(1, 9) var player_index := 1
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
## 被怪物抓到：往外彈開、嚇到僵住的時間。
@export var stun_time := 1.0
@export var knockback_speed := 150.0

const HOP_AIR := 0.65   # 跳躍週期裡在空中的比例
const FORM_NAMES := ["human", "jiangshi", "werewolf", "taoist", "fighter", "exorcist"]
## 醉拳師傅（用戶）：在咖啡廳喝了酒就打醉拳——能把殭屍打退、打倒，但殺不死；要被咬三下才會感染。
const DRUNK_TIME := 45.0
const PUNCH_TIME := 0.36
const KNOCKDOWN_HITS := 3
const KNOCKDOWN_TIME := 3.5
const FIGHTER_BITES := 3
const SWING_TIME := 0.32
const RITUAL_TIME := 0.6
## 殭屍要被桃木劍砍幾刀才會死（用戶指定先 10 刀）。
const JIANGSHI_HP := 10
## 道士最多帶幾張符咒（用戶：一開始帶五張，用完去宮廟的符咒桌補）；貼在殭屍額頭可以把它定住。
const TALISMANS := 5
## 驅魔人（用戶 2026-12-01／02：教堂裡的驅魔人對付西方的怪物，照電影慣例）：教堂拿起十字架變身；
## 銀匕首傷狼人（WEREWOLF_HP 下就變回人）；聖水潑到狼人會燙、定住幾秒，回教堂的聖水盆補。
## 對口才能收服：道士收不了狼人、驅魔人收不了殭屍，打到對方的怪物只會把它彈開（hold_off）。
const WEREWOLF_HP := 5
const HOLY_WATER := 3
@export var holy_freeze_time := 5.0
const HOLD_OFF_SPEED := 120.0
@export var freeze_time := 15.0
## 劍擊撕破定身符後的短暫免疫，避免立即連續定住。
const RESEAL_IMMUNITY := 2.0
@export var sword_reach := 18.0
## 憋氣（對付殭屍）：按住憋氣鍵時站著不動，殭屍感覺不到你。每個人能憋多久不一樣，在這個範圍內隨機。
@export var breath_range := Vector2(4.0, 9.0)
## 被殭屍碰到後，多久會異變（秒，隨機）。
@export var infect_time := Vector2(8.0, 20.0)
## 道士被咬（一間一間）：多久後發作；這段時間內按互動鍵對自己貼一張符就沒事。
const BITE_TURN := 6.0

## 變身鍵要按住這麼久才會變（避免不小心點到）；哪種玩法能用變身鍵見 Rules.change_key。
const CHANGE_HOLD := 0.5

var state: State = State.WALK
var form: Form = Form.HUMAN
var seat: Seat = null
var facing := Vector2.DOWN
var body_color := Palette.P1
var dark_color := Palette.P1_DARK
var hair_color := Palette.P1_HAIR
var hair_dark := Palette.P1_HAIR_DARK

## 由 NpcBrain 控制（單人測試時的 P2）：不讀鍵盤／手把，改讀 ai_move，也不受鏡頭牽制。
var ai_controlled := false
var ai_move := Vector2.ZERO
## 走進建築裡（例如回家睡覺）：看不見、不碰撞。
var away := false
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
var _stun_left := 0.0
var _swing_left := 0.0
var _ritual_left := 0.0
var _ritual_pose := "bow"
var _drunk_left := 0.0
var _punch_left := 0.0
var _punch_hit := false
var _knocked_left := 0.0
var _knock_count := 0
## 被打倒時往哪邊倒（1 = 頭朝右，-1 = 頭朝左）。
var _knock_side := 1.0
var _change_hold := 0.0
var _change_need_release := false
## 醉拳師傅被咬了幾下（滿三下才開始感染）。
var bites := 0
var _hint_thing: Node2D = null
var hp := JIANGSHI_HP
var talismans := 0
var holy_water := 0
## 聖水潑到的水花剩幾秒（畫面效果）。
var _splash_t := 0.0
var dead := false
var _frozen_left := 0.0
var _seal_immunity := 0.0
var _push_left := 0.0
var _spark_t := 0.0
var _dead_t := 0.0
var _swing_hit := false
## 被殭屍咬到後的異變進度（0..1），由 NpcBrain 設定；臉色會慢慢發青、發抖。
var sick := 0.0
## 給互動系統用（道士貼符：站在殭屍旁邊按互動）。跟揮劍的提示距離差不多，兩個提示會一起出現。
var interact_reach := 24.0
var breath_capacity := 6.0
var breath := 6.0
var holding_breath := false
## AI 控制時由 NpcBrain 決定要不要憋氣。
var ai_hold_breath := false
var _gasp_t := 0.0
var _mutating := false
var _infected_left := -1.0
var _infect_total := 1.0
var _bite_cooldown := 0.0
## 道士身上的咬痕：剩幾秒發作（-1＝沒被咬）、是誰咬的。
var _bite_left := -1.0
var _bite_by: Player = null
var _prompt: Node2D
## 正在抬的棺材（抬的時候走得比較慢，人越多越快）。
var dragging: Coffin = null
## 被砍倒的 AI 殭屍封在哪口棺材裡；埋掉之後 buried = true。
var coffin: Coffin = null
var buried := false
var _pending_form: Form = Form.HUMAN
var _actions: Dictionary = {}


func _ready() -> void:
	add_to_group("players")
	# 按鍵提示畫在獨立的子節點上（z 很高，不會被房子、桌子擋住）
	_prompt = Node2D.new()
	_prompt.name = "Prompt"
	_prompt.z_as_relative = false
	_prompt.z_index = 35
	_prompt.draw.connect(_draw_prompts)
	add_child(_prompt, false, Node.INTERNAL_MODE_FRONT)
	# 浮動模式預設撞牆角度小於 15° 時不會沿牆滑，會被盆栽、牆角卡死；改成任何角度都滑
	wall_min_slide_angle = 0.0
	var colors := Palette.player_colors(player_index)
	body_color = colors[0]
	dark_color = colors[1]
	hair_color = colors[2]
	hair_dark = colors[3]
	for verb in ["left", "right", "up", "down", "interact", "transform", "breath"]:
		_actions[verb] = StringName("p%d_%s" % [player_index, verb])
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	breath_capacity = rng.randf_range(breath_range.x, breath_range.y)
	breath = breath_capacity


func _physics_process(delta: float) -> void:
	if _camera == null:
		_camera = get_tree().get_first_node_in_group("shared_camera") as SharedCamera
	_spark_t = maxf(0.0, _spark_t - delta)
	_splash_t = maxf(0.0, _splash_t - delta)
	_bite_cooldown = maxf(0.0, _bite_cooldown - delta)
	_seal_immunity = maxf(0.0, _seal_immunity - delta)
	_tick_infection(delta)
	_tick_bite(delta)
	if form == Form.FIGHTER and _transform_left <= 0.0 and not dead:
		_drunk_left = maxf(0.0, _drunk_left - delta)
	if dead:
		_dead_t = maxf(0.0, _dead_t - delta)
		modulate.a = clampf(_dead_t / 1.2, 0.0, 1.0)
		if _dead_t <= 0.0:
			visible = false
		queue_redraw()
		return
	if _frozen_left > 0.0:
		_frozen_left = maxf(0.0, _frozen_left - delta)
		velocity = Vector2.ZERO
		queue_redraw()
		return
	if _knocked_left > 0.0:
		# 被醉拳打倒在地：躺一下才爬得起來
		_knocked_left = maxf(0.0, _knocked_left - delta)
		velocity = Vector2.ZERO
		queue_redraw()
		return
	if _push_left > 0.0:
		_push_left = maxf(0.0, _push_left - delta)
		velocity = velocity.move_toward(Vector2.ZERO, 400.0 * delta)
		move_and_slide()
		queue_redraw()
		return
	if ai_controlled or not Input.is_action_pressed(_actions["transform"]):
		_change_hold = 0.0
		_change_need_release = false
	match state:
		State.WALK:
			if _stun_left > 0.0:
				_update_stun(delta)
			elif _ritual_left > 0.0:
				_update_ritual(delta)
			elif _swing_left > 0.0:
				_swing_left = maxf(0.0, _swing_left - delta)
				velocity = Vector2.ZERO
				if not _swing_hit and 1.0 - _swing_left / SWING_TIME >= 0.4:
					_swing_hit = true
					_sword_strike()
			elif _punch_left > 0.0:
				_update_punch(delta)
			elif _transform_left > 0.0:
				_update_transform(delta)
			else:
				_walk(delta)
			if form == Form.FIGHTER and _drunk_left <= 0.0 and _stun_left <= 0.0 and _ritual_left <= 0.0:
				sober_up()
		State.SIT:
			if not ai_controlled and Input.is_action_just_pressed(_actions["interact"]):
				stand_up()
	queue_redraw()
	if _prompt != null:
		_prompt.queue_redraw()


func _process(_delta: float) -> void:
	# 物理處理關掉時（姿勢表）也要更新動畫
	if not is_physics_processing():
		queue_redraw()


func move_input() -> Vector2:
	if ai_controlled:
		return ai_move.limit_length(1.0)
	return Input.get_vector(_actions["left"], _actions["right"], _actions["up"], _actions["down"])


func _walk(delta: float) -> void:
	var want_breath := ai_hold_breath if ai_controlled else Input.is_action_pressed(_actions["breath"])
	_update_breath(want_breath, delta)
	if holding_breath:
		velocity = Vector2.ZERO
		_walk_time = 0.0
		_set_hint(null)
		return
	var wish := move_input()
	var sway := Vector2.ZERO
	match form:
		Form.JIANGSHI:
			_hop_move(wish, delta)
		Form.WEREWOLF:
			velocity = velocity.move_toward(wish * werewolf_speed, werewolf_acceleration * delta)
		_:
			var top := speed * (dragging.carry_speed() if dragging != null else 1.0)
			velocity = velocity.move_toward(wish * top, acceleration * delta)
			if form == Form.FIGHTER and wish.length() > 0.2:
				# 喝醉了：走路左右晃（只加在這一步，不累積到速度裡）
				sway = wish.normalized().orthogonal() * sin(_walk_time * 7.0) * 28.0
	velocity += sway
	if _camera != null:
		velocity = _camera.clamp_velocity(self, velocity, delta)
	move_and_slide()
	velocity -= sway
	if wish.length() > 0.2:
		facing = _snap_facing(wish)
		_walk_time += delta
	else:
		_walk_time = 0.0
	if ai_controlled:
		_set_hint(null)
		return
	if form == Form.JIANGSHI or form == Form.WEREWOLF:
		_bite_nearby()
	if dragging != null:
		# 抬棺中：互動＝埋下去（在空墓穴旁）或放手；變身鍵不作用
		_set_hint(null)
		if Input.is_action_just_pressed(_actions["interact"]):
			if not try_bury():
				stop_drag()
		return
	_update_hint()
	if Input.is_action_just_pressed(_actions["interact"]) and _hint_seat != null:
		sit_on(_hint_seat)
	elif Input.is_action_just_pressed(_actions["interact"]) and hint_thing() != null:
		_hint_thing.call("interact", self)
	elif form == Form.TAOIST or form == Form.FIGHTER or form == Form.EXORCIST:
		if Input.is_action_just_pressed(_actions["transform"]):
			if form == Form.TAOIST or form == Form.EXORCIST:
				swing()
			else:
				punch()
	else:
		_tick_change_hold(delta)


## 變身鍵（Rules.change_key 開著的玩法才有）：按住 CHANGE_HOLD 秒才變，頭上有一條在長的進度條；變完要放開再按才會再變。
func _tick_change_hold(delta: float) -> void:
	if not Rules.change_key or _change_need_release or not Input.is_action_pressed(_actions["transform"]):
		_change_hold = 0.0
		return
	_change_hold += delta
	if _change_hold >= CHANGE_HOLD:
		_change_hold = 0.0
		_change_need_release = true
		start_transform()


## 人（不是怪物）：普通人、道士、醉拳師傅、驅魔人。
func is_person() -> bool:
	return form == Form.HUMAN or form == Form.TAOIST or form == Form.FIGHTER or form == Form.EXORCIST


# ─── 醉拳 ───

## 在咖啡廳喝酒：先仰頭喝一口，再冒一團琥珀色的煙變成醉拳師傅。
func start_drinking() -> void:
	if form != Form.HUMAN or state == State.SIT or is_transforming() or _ritual_left > 0.0:
		return
	facing = Vector2.DOWN   # 轉過來面向鏡頭，看得到他仰頭灌酒
	start_ritual(Form.FIGHTER, "drink")


## 酒退了：變回普通人。
func sober_up() -> void:
	if form != Form.FIGHTER or _transform_left > 0.0:
		return
	stop_drag()
	_pending_form = Form.HUMAN
	_transform_left = transform_time
	velocity = Vector2.ZERO


func drunk_left() -> float:
	return _drunk_left if form == Form.FIGHTER else 0.0


func punch() -> void:
	if form != Form.FIGHTER or _punch_left > 0.0 or state == State.SIT:
		return
	_punch_left = PUNCH_TIME
	_punch_hit = false


func is_punching() -> bool:
	return _punch_left > 0.0


func _update_punch(delta: float) -> void:
	_punch_left = maxf(0.0, _punch_left - delta)
	var k := 1.0 - _punch_left / PUNCH_TIME
	# 出拳時往前衝一小步
	velocity = facing * (40.0 if k > 0.3 and k < 0.6 else 0.0)
	move_and_slide()
	if not _punch_hit and k >= 0.45:
		_punch_hit = true
		var reach_point := global_position + facing * 7.0 + Vector2(0, -2)
		var best: Player = null
		var best_d := 16.0
		for node in get_tree().get_nodes_in_group("players"):
			var p := node as Player
			if p == null or p == self or p.dead or p.away or p.form != Form.JIANGSHI:
				continue
			var d := reach_point.distance_to(p.global_position)
			if d < best_d:
				best = p
				best_d = d
		if best != null:
			best.hit_by_fist(self)


## 被醉拳打到：往後退；連中三拳就被打倒在地一陣子。不扣血——醉拳殺不死殭屍。
func hit_by_fist(by: Player) -> void:
	if form != Form.JIANGSHI or dead:
		return
	_spark_t = 0.15
	var push := global_position - by.global_position
	push = push.normalized() if push.length() > 0.1 else Vector2.DOWN
	_knock_count += 1
	if _knock_count >= KNOCKDOWN_HITS:
		_knock_count = 0
		_knocked_left = KNOCKDOWN_TIME
		_knock_side = 1.0 if push.x >= 0.0 else -1.0
		velocity = Vector2.ZERO
	elif _frozen_left <= 0.0 and _knocked_left <= 0.0:
		velocity = push * 130.0
		_push_left = 0.2
	hit.emit(self, by)


func is_knocked() -> bool:
	return _knocked_left > 0.0


## 憋氣：人類與道士才能憋；憋完一口氣要喘一下才能再憋；不憋時慢慢回氣。
func _update_breath(want: bool, delta: float) -> void:
	var can := is_person() and _gasp_t <= 0.0 and breath > 0.0
	if want and can:
		holding_breath = true
		breath = maxf(0.0, breath - delta)
		if breath <= 0.0:
			holding_breath = false
			_gasp_t = 1.2
		return
	holding_breath = false
	_gasp_t = maxf(0.0, _gasp_t - delta)
	breath = minf(breath_capacity, breath + delta * 1.5)


func is_gasping() -> bool:
	return _gasp_t > 0.6


## 道士揮桃木劍、驅魔人刺銀匕首：打到面前最近的怪物（對口的扣血，不對口的只彈開）。
func swing() -> void:
	if (form != Form.TAOIST and form != Form.EXORCIST) or _swing_left > 0.0 or state == State.SIT:
		return
	_swing_left = SWING_TIME
	_swing_hit = false
	velocity = Vector2.ZERO
	swung.emit(self)


## 揮到一半時判定：面前最近的殭屍被砍一刀。
func _sword_strike() -> void:
	var reach_point := global_position + facing * 8.0 + Vector2(0, -2)
	var best: Player = null
	var best_d := sword_reach
	for node in get_tree().get_nodes_in_group("players"):
		var p := node as Player
		if p == null or p == self or p.dead or p.away:
			continue
		if p.form != Form.JIANGSHI and p.form != Form.WEREWOLF:
			continue
		var d := reach_point.distance_to(p.global_position)
		if d < best_d:
			best = p
			best_d = d
	if best != null:
		best.hit_by_sword(self)


## 被桃木劍砍到：扣一點血、往後退一下、冒火花；血扣光就死。只有殭屍會受傷。
func hit_by_sword(by: Player) -> void:
	if dead:
		return
	if by.form == Form.EXORCIST:
		# 銀匕首：狼人扣血；殭屍只彈開
		if form == Form.WEREWOLF:
			_silver_hit(by)
		elif form == Form.JIANGSHI:
			hold_off(by)
		return
	if form == Form.WEREWOLF and not Rules.sword_breaks_wolf:
		hold_off(by)   # 桃木劍收不了狼人，只能擋一下
		return
	if form == Form.WEREWOLF and Rules.sword_breaks_wolf and not dead:
		# 一間一間：狼人是殭屍借怨氣變的，一劍就打回殭屍原形
		set_form(Form.JIANGSHI)
		_spark_t = 0.3
		var away_dir := (global_position - by.global_position)
		velocity = (away_dir.normalized() if away_dir.length() > 0.1 else Vector2.DOWN) * 90.0
		_push_left = 0.2
		hit.emit(self, by)
		return
	if form != Form.JIANGSHI or dead:
		return
	hp -= 1
	_spark_t = 0.15
	var push := (global_position - by.global_position)
	push = push.normalized() if push.length() > 0.1 else Vector2.DOWN
	if _frozen_left > 0.0:
		_frozen_left = 0.0
		_seal_immunity = RESEAL_IMMUNITY
	velocity = push * 70.0
	_push_left = 0.15
	hit.emit(self, by)
	if hp <= 0:
		die()


## 不對口的英雄打到（道士打狼人、驅魔人打殭屍）：只能擋——彈開、愣一下，不扣血、不定住。
func hold_off(by: Player) -> void:
	if dead or away:
		return
	var push := global_position - by.global_position
	push = push.normalized() if push.length() > 0.1 else Vector2.DOWN
	velocity = push * HOLD_OFF_SPEED
	_push_left = 0.3
	_hop_t = 0.0
	_spark_t = 0.15


## 銀匕首刺中狼人：扣一點血；血扣光就變回人（狼人是被詛咒的鎮民）。被聖水定住時不會被刺得掙脫。
func _silver_hit(by: Player) -> void:
	if is_transforming():
		return
	hp -= 1
	_spark_t = 0.15
	if _frozen_left <= 0.0:
		var push := global_position - by.global_position
		velocity = (push.normalized() if push.length() > 0.1 else Vector2.DOWN) * 70.0
		_push_left = 0.15
	hit.emit(self, by)
	if hp <= 0:
		lift_curse()


## 狼人的詛咒解除：冒一團白煙變回人。
func lift_curse() -> void:
	if form != Form.WEREWOLF or dead:
		return
	_frozen_left = 0.0
	_push_left = 0.0
	_pending_form = Form.HUMAN
	_transform_left = transform_time
	_mutating = false
	velocity = Vector2.ZERO


## 驅魔人潑聖水：狼人被燙到、定住 holy_freeze_time 秒；殭屍只會被逼退（不對口）。用掉一瓶。
func splash_holy_water(by: Player) -> bool:
	if not can_interact(by) or by.form != Form.EXORCIST:
		return false
	by.holy_water -= 1
	_splash_t = 0.6
	if form == Form.WEREWOLF:
		_frozen_left = holy_freeze_time
		velocity = Vector2.ZERO
		_hop_t = 0.0
	else:
		hold_off(by)
	return true


func max_hp() -> int:
	return WEREWOLF_HP if form == Form.WEREWOLF else JIANGSHI_HP


## 把「正在做的事」全部歸零：揮劍、出拳、上香、變身、被嚇到／打退／打倒／定住、憋氣、按住變身鍵。
## 倒下、復活、破棺而出時都要呼叫，上一段的狀態才不會帶到下一段
## （之前：被醉拳打倒的殭屍被砍倒，從棺材出來／變回人之後還躺在地上不能動）。
func _reset_actions() -> void:
	_swing_left = 0.0
	_punch_left = 0.0
	_ritual_left = 0.0
	_transform_left = 0.0
	_mutating = false
	_stun_left = 0.0
	_push_left = 0.0
	_knocked_left = 0.0
	_knock_count = 0
	_frozen_left = 0.0
	_seal_immunity = 0.0
	_change_hold = 0.0
	_hop_t = 0.0
	holding_breath = false
	_clear_bite()


func die() -> void:
	if dead:
		return
	if state == State.SIT:
		stand_up()
	dead = true
	_dead_t = 1.2
	_infected_left = -1.0
	sick = 0.0
	stop_drag()
	_reset_actions()
	velocity = Vector2.ZERO
	$Shape.set_deferred("disabled", true)
	_set_hint(null)
	died.emit(self)


## 復活（給 AI 朋友、雙人模式的 P2 用）：在指定位置以人類身分回來。
func revive(at: Vector2) -> void:
	dead = false
	buried = false
	coffin = null
	_dead_t = 0.0
	_reset_actions()
	modulate.a = 1.0
	visible = not away
	global_position = at
	velocity = Vector2.ZERO
	set_form(Form.HUMAN)
	if not away:
		$Shape.set_deferred("disabled", false)


func is_frozen() -> bool:
	return _frozen_left > 0.0


## 道士把符貼在殭屍額頭：最多定住 freeze_time 秒，受劍擊會提前掙脫。
func stick_talisman(by: Player) -> bool:
	if form != Form.JIANGSHI or dead or _frozen_left > 0.0 or _seal_immunity > 0.0 or by.talismans <= 0:
		return false
	by.talismans -= 1
	_frozen_left = freeze_time
	velocity = Vector2.ZERO
	_hop_t = 0.0
	return true


# ─── 互動介面：道士站在殭屍旁邊按互動＝貼符 ───

func interact_point() -> Vector2:
	return global_position


func can_interact(by: Player) -> bool:
	if by == self:
		return is_bitten() and talismans > 0   # 被咬的道士：對自己貼符
	if by.form == Form.EXORCIST:
		# 驅魔人潑聖水：狼人、殭屍都潑得到（殭屍只會被逼退）
		return by.holy_water > 0 and (form == Form.WEREWOLF or form == Form.JIANGSHI) \
			and not dead and not away and _frozen_left <= 0.0 and not is_transforming()
	return by != self and by.form == Form.TAOIST and by.talismans > 0 \
		and form == Form.JIANGSHI and not dead and not away and _frozen_left <= 0.0 and _seal_immunity <= 0.0


func interact(by: Player) -> void:
	if by == self:
		cure_bite()
	elif by.form == Form.EXORCIST:
		splash_holy_water(by)
	else:
		stick_talisman(by)


func interact_prompt(by: Player) -> Array:
	if by == self:
		return ["TALISMAN ON YOURSELF (%d LEFT)" % talismans, true]
	if by.form == Form.EXORCIST:
		if form == Form.JIANGSHI:
			return ["HOLY WATER: PUSH IT BACK (%d LEFT)" % by.holy_water, false]
		return ["HOLY WATER (%d LEFT)" % by.holy_water, false]
	return ["SEAL IT (%d LEFT)" % by.talismans, false]


func is_swinging() -> bool:
	return _swing_left > 0.0


## 在香爐前上香：先鞠躬，再冒一團金色的煙換成目標型態。
func start_ritual(target: Form, pose_name: String = "bow") -> void:
	if state == State.SIT or _transform_left > 0.0 or _ritual_left > 0.0:
		return
	_ritual_pose = pose_name
	_pending_form = target
	_ritual_left = RITUAL_TIME
	velocity = Vector2.ZERO
	_set_hint(null)


func _update_ritual(delta: float) -> void:
	_ritual_left = maxf(0.0, _ritual_left - delta)
	velocity = Vector2.ZERO
	if _ritual_left <= 0.0:
		_transform_left = transform_time
		_hop_t = 0.0


## 變身中或上香中要變成的型態；不在變身時就是目前型態。
func wants_form() -> Form:
	if _transform_left > 0.0 or _ritual_left > 0.0:
		return _pending_form
	return form


## 被怪物抓到：坐著的先站起來，往遠離對方的方向彈開，嚇到僵住一下。
func stun(from_position: Vector2, by: Player = null) -> void:
	if _stun_left > 0.0 or away:
		return
	stop_drag()
	if state == State.SIT:
		stand_up()
	if _transform_left > 0.0 and _mutating:
		# 異變到一半被嚇到：嚇完繼續變（之前感染會就這樣消失）
		_infected_left = 0.0
	_transform_left = 0.0
	_mutating = false
	# 被嚇到：手上的動作中斷，也憋不住氣了
	_swing_left = 0.0
	_punch_left = 0.0
	_change_hold = 0.0
	holding_breath = false
	var away_dir := (global_position - from_position)
	if away_dir.length() < 0.1:
		away_dir = Vector2.DOWN
	away_dir = away_dir.normalized()
	velocity = away_dir * knockback_speed
	facing = _snap_facing(-away_dir)
	_stun_left = stun_time
	_walk_time = 0.0
	_set_hint(null)
	caught.emit(self, by)


func _update_stun(delta: float) -> void:
	_stun_left = maxf(0.0, _stun_left - delta)
	velocity = velocity.move_toward(Vector2.ZERO, knockback_speed * 3.0 * delta)
	if _camera != null:
		velocity = _camera.clamp_velocity(self, velocity, delta)
	move_and_slide()


func is_stunned() -> bool:
	return _stun_left > 0.0


## 直接換型態（不播煙霧）。給 NPC 在沒人看見的地方變身用。
func set_form(f: Form) -> void:
	_transform_left = 0.0
	_mutating = false
	if f == form:
		return
	form = f
	_hop_t = 0.0
	_on_form_set()
	form_changed.emit(self, form)


## 進出建築：在裡面時看不見、不碰撞、不佔椅子。
func set_away(value: bool) -> void:
	if value == away:
		return
	if value and state == State.SIT:
		stand_up()
	away = value
	visible = not value
	velocity = Vector2.ZERO
	$Shape.set_deferred("disabled", value)
	_set_hint(null)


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
	if state == State.SIT or _transform_left > 0.0 or _ritual_left > 0.0 \
			or form == Form.TAOIST or form == Form.FIGHTER or form == Form.EXORCIST:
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
		_on_form_set()
		form_changed.emit(self, form)
	if _transform_left <= 0.0:
		_mutating = false


# ─── 抬棺、埋棺 ───

func start_drag(c: Coffin) -> bool:
	if dragging != null or c == null:
		return false
	if not c.attach(self):
		return false
	dragging = c
	_set_hint(null)
	return true


func stop_drag() -> void:
	if dragging == null:
		return
	var c := dragging
	dragging = null
	if is_instance_valid(c):
		c.detach(self)


## 棺材跟在後面的方向：照移動方向，沒在動就照面向。
func drag_direction() -> Vector2:
	if velocity.length() > 5.0:
		return velocity.normalized()
	return facing


func graveyard() -> Graveyard:
	return get_tree().get_first_node_in_group("graveyard") as Graveyard


## 抬著棺材在空墓穴旁：埋下去。
func try_bury() -> bool:
	if dragging == null:
		return false
	var g := graveyard()
	if g == null:
		return false
	var i := g.nearest_free_plot(dragging.global_position)
	if i < 0:
		i = g.nearest_free_plot(global_position)
	if i < 0:
		return false
	var c := dragging
	g.fill(i, c.jiangshi)
	c.bury()
	return true


## 被放出棺材（有人在封得夠久時打開、或自己破棺而出）：滿血跳出來。
func release_from_coffin(at: Vector2) -> void:
	dead = false
	buried = false
	coffin = null
	_dead_t = 0.0
	modulate.a = 1.0
	visible = true
	away = false
	global_position = at
	velocity = Vector2.ZERO
	hp = JIANGSHI_HP
	_reset_actions()
	_spark_t = 0.3
	$Shape.set_deferred("disabled", false)
	revived.emit(self)


func is_infected() -> bool:
	return _infected_left >= 0.0


## 被殭屍碰到一下：開始潛伏，時間一到就當眾異變成殭屍。只有普通人會被感染（道士不會）。
func infect() -> void:
	if (form != Form.HUMAN and form != Form.FIGHTER) or dead or is_infected():
		return
	if not ai_controlled and not Rules.players_get_infected:
		return
	if form == Form.FIGHTER:
		# 醉拳師傅比較耐咬：滿三下才開始感染
		bites += 1
		if bites < FIGHTER_BITES:
			return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_infect_total = rng.randf_range(infect_time.x, infect_time.y)
	_infected_left = _infect_total
	infected.emit(self)


## 潛伏期：後半段才看得出來——臉和手發青、頭上飄屍氣、發抖；時間到就異變。
func _tick_infection(delta: float) -> void:
	if not is_infected():
		return
	if (form != Form.HUMAN and form != Form.FIGHTER) or dead:
		_infected_left = -1.0
		sick = 0.0
		return
	# 停在 0 等：正在冒煙換型態、或被嚇到彈開時先不發作，結束後馬上異變
	# （之前這裡會變成負數，下一幀就被當成「沒感染」，等於白白解毒）
	_infected_left = maxf(0.0, _infected_left - delta)
	var progress := 1.0 - _infected_left / _infect_total
	sick = clampf((progress - 0.45) / 0.55, 0.0, 1.0)
	if _infected_left <= 0.0 and not is_transforming() and _stun_left <= 0.0:
		_infected_left = -1.0
		start_mutation()


# ─── 道士的咬痕（一間一間） ───

## 道士被殭屍咬到：不會馬上倒下，BITE_TURN 秒後才發作；臉色慢慢發青。已經被咬就不重算。
func bite(by: Player) -> void:
	if form != Form.TAOIST or dead or is_bitten():
		return
	_bite_left = BITE_TURN
	_bite_by = by


func is_bitten() -> bool:
	return _bite_left >= 0.0


func bite_left() -> float:
	return maxf(0.0, _bite_left)


## 對自己貼一張符：咬痕消掉（用掉一張符）。
func cure_bite() -> bool:
	if not is_bitten() or talismans <= 0:
		return false
	talismans -= 1
	_clear_bite()
	_spark_t = 0.3
	return true


func _clear_bite() -> void:
	if _bite_left >= 0.0:
		sick = 0.0
	_bite_left = -1.0
	_bite_by = null


func _tick_bite(delta: float) -> void:
	if not is_bitten():
		return
	if form != Form.TAOIST or dead:
		_clear_bite()
		return
	_bite_left = maxf(0.0, _bite_left - delta)
	sick = 1.0 - _bite_left / BITE_TURN
	if _bite_left <= 0.0 and _stun_left <= 0.0:
		var by := _bite_by
		_clear_bite()
		bite_took_hold.emit(self, by)


## 真人控制的殭屍（狼人也一樣，但不感染）：碰到普通人就把對方彈開、嚇住、感染（憋氣的人碰不到）。
func _bite_nearby() -> void:
	if _bite_cooldown > 0.0:
		return
	for node in get_tree().get_nodes_in_group("players"):
		var p := node as Player
		if p == null or p == self or p.away or p.dead or p.holding_breath:
			continue
		if not p.is_person():
			continue
		if global_position.distance_to(p.global_position) < 10.0:
			p.stun(global_position, self)
			if form == Form.JIANGSHI:
				p.infect()   # 狼人只把人撲開、嚇住，不會感染
			_bite_cooldown = 1.5
			return


## 被殭屍咬到後異變：冒一團暗綠色的煙，變成殭屍（看得到，這是嚇人的一刻）。
func start_mutation() -> void:
	if (form != Form.HUMAN and form != Form.FIGHTER) or dead:
		return
	stop_drag()
	if state == State.SIT:
		stand_up()
	holding_breath = false
	_pending_form = Form.JIANGSHI
	_transform_left = transform_time
	_mutating = true
	velocity = Vector2.ZERO
	_set_hint(null)


func _on_form_set() -> void:
	# 上一個型態專屬的狀態不帶過來（揮劍、出拳、被打倒、被定住、憋氣）
	_swing_left = 0.0
	_punch_left = 0.0
	_knocked_left = 0.0
	_knock_count = 0
	_frozen_left = 0.0
	if not is_person():
		holding_breath = false
	if form == Form.JIANGSHI:
		hp = JIANGSHI_HP
	elif form == Form.WEREWOLF:
		hp = WEREWOLF_HP
	elif form == Form.TAOIST:
		talismans = TALISMANS
	elif form == Form.EXORCIST:
		holy_water = HOLY_WATER
	elif form == Form.FIGHTER:
		_drunk_left = DRUNK_TIME
		bites = 0
	if form != Form.HUMAN and form != Form.FIGHTER:
		sick = 0.0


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
	elif form == Form.TAOIST:
		r = r.grow_individual(4, 4, 4, 0)   # 舉在身前的劍
	return Rect2(global_position + r.position, r.size)


## 決定「現在按互動鍵會做什麼」——提示和按鍵都只看這裡的結果，所以提示寫什麼、按下去就做什麼。
## 優先順序：道士貼符（殭屍就在旁邊，最急）＞椅子＞其他東西（香爐、符咒桌、酒甕、棺材）。
func _update_hint() -> void:
	# 被咬了：對自己貼符最優先（旁邊剛咬你的殭屍不會搶走這一鍵）
	var thing: Node2D = self if can_interact(self) else _seal_target()
	var seat_hint: Seat = null
	if thing == null:
		seat_hint = nearest_free_seat()
		if seat_hint == null:
			thing = nearest_interactable()
	_set_hint(seat_hint)
	_hint_thing = thing


## 道士：旁邊還沒被定住的殭屍（按互動＝貼符）；驅魔人：旁邊的狼人或殭屍（按互動＝潑聖水）。
func _seal_target() -> Player:
	if not ((form == Form.TAOIST and talismans > 0) or (form == Form.EXORCIST and holy_water > 0)):
		return null
	var best: Player = null
	var best_d := interact_reach
	for node in get_tree().get_nodes_in_group("players"):
		var p := node as Player
		if p != null and p.can_interact(self):
			var d := global_position.distance_to(p.global_position)
			if d <= best_d:
				best_d = d
				best = p
	return best


## 現在按互動鍵會用到的東西（已經不在了就當作沒有）。
func hint_thing() -> Node2D:
	return _hint_thing if _hint_thing != null and is_instance_valid(_hint_thing) else null


## 附近可以互動的東西。任何節點加進 "interactables" 群組、提供下面這幾樣就能互動，Player 不用認得它是什麼：
##   interact_reach、interact_point()、can_interact(p)、interact(p)、
##   interact_prompt(p) → [提示文字, 要不要閃]；
##   （可選）idle_note(p) → 站在旁邊但現在用不了時要說的話，例如「酒喝完了，還要幾秒」。
func nearest_interactable() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("interactables"):
		var n := node as Node2D
		if n == null or not n.call("can_interact", self):
			continue
		var d := global_position.distance_to(n.call("interact_point"))
		if d <= float(n.get("interact_reach")) and d < best_d:
			best = n
			best_d = d
	return best


func _set_hint(target: Seat) -> void:
	if target == null:
		_hint_thing = null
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
	var skin := Palette.skin_colors(player_index)
	var colors := {"shirt": body_color, "shirt_dark": dark_color, "hair": hair_color, "hair_dark": hair_dark,
		"skin": skin[0], "skin_shade": skin[1]}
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
	if _stun_left > 0.0:
		return ["scared", now]
	if _frozen_left > 0.0:
		return ["js_stand", 0.0] if form == Form.JIANGSHI else ["scared", 0.15]
	if holding_breath:
		return ["hold_breath", now]
	if is_gasping():
		return ["gasp", now]
	if _ritual_left > 0.0:
		return [_ritual_pose, now]
	if _knocked_left > 0.0:
		return ["knocked", now]
	if _punch_left > 0.0:
		return ["drunk_punch", 1.0 - _punch_left / PUNCH_TIME]
	if _swing_left > 0.0:
		return ["swing", 1.0 - _swing_left / SWING_TIME]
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
		Form.FIGHTER:
			if _walk_time > 0.0:
				return ["drunk_walk", _cycle_phase(WALK_CYCLE)]
			return ["drunk_idle", now]
	if _walk_time > 0.0:
		return ["walk", _cycle_phase(WALK_CYCLE)]
	return ["idle", now]


func _draw() -> void:
	if _knocked_left > 0.0:
		_draw_knocked()
		return
	var view := _view()
	var info := current_pose()
	var pose := PlayerPuppet.pose(info[0], view, info[1])
	var look := _look()
	if form == Form.TAOIST:
		if info[0] == "idle" or info[0] == "walk":
			# 道士平常把劍舉在身前
			pose["arm_a"] = Vector2(30, 70) if view == "side" else Vector2(25, 95)
		elif info[0] == "swing":
			# 揮劍殘影：前兩個時間點的手臂角度
			var t: float = info[1]
			pose["trail"] = [
				PlayerPuppet.pose("swing", view, maxf(0.0, t - 0.15))["arm_a"],
				PlayerPuppet.pose("swing", view, maxf(0.0, t - 0.3))["arm_a"],
			]
	if state != State.SIT and int(pose["drop"]) >= -1:
		PixelArt.ellipse(self, Rect2(-5, -2, 11, 4), Palette.SHADOW)
	elif state != State.SIT:
		PixelArt.ellipse(self, Rect2(-3, -2, 8, 3), Palette.SHADOW)   # 跳起來時影子變小
	if sick > 0.0 and (form == Form.HUMAN or form == Form.FIGHTER or is_bitten()):
		# 異變中：臉色發青，後段開始發抖
		var legend: Dictionary = look["legend"]
		var skin := Palette.skin_colors(player_index)
		var sick_skin := skin[0].lerp(Palette.SICK, sick)
		var sick_shade := skin[1].lerp(Palette.SICK_SHADE, sick)
		legend["s"] = sick_skin
		legend["S"] = sick_shade
		var arm: Array = look["arm"]
		arm[1] = sick_skin
		arm[2] = sick_skin
		if sick > 0.6 and (Time.get_ticks_msec() / 70) % 2 == 0:
			pose["lean"] = int(pose["lean"]) + 1
	if _frozen_left > 0.0 and _frozen_left < 3.0 and (Time.get_ticks_msec() / 60) % 2 == 0:
		pose["lean"] = int(pose["lean"]) + 1   # 符快失效：開始掙扎
	PlayerPuppet.draw(self, view, facing == Vector2.LEFT, pose, look)
	if _frozen_left > 0.0 and form == Form.JIANGSHI:
		_draw_freeze_talisman(int(pose["drop"]))
	elif _frozen_left > 0.0:
		_draw_holy_steam()
	if _splash_t > 0.0:
		_draw_splash(1.0 - _splash_t / 0.6)
	if sick > 0.5 and (form == Form.HUMAN or form == Form.FIGHTER or is_bitten()) and not dead:
		# 屍氣：頭上飄一縷暗綠色的煙
		var ph := (Time.get_ticks_msec() / 200) % 4
		for k in range(3):
			var wy := -29 - k * 2 - ph % 2
			draw_rect(Rect2(-1 + ((k + ph) % 3) - 1, wy, 2, 1), Color(Palette.JADE_DARK, (0.9 - k * 0.25) * sick))
	if (form == Form.JIANGSHI or form == Form.WEREWOLF) and hp < max_hp() and not dead:
		var bar := Rect2(-6, -33 if form == Form.JIANGSHI else -36, 12, 3)
		draw_rect(bar, Palette.INK)
		draw_rect(Rect2(bar.position + Vector2(1, 1), Vector2(10.0 * hp / max_hp(), 1)), Palette.LANTERN if form == Form.JIANGSHI else Palette.STONE_LIGHT)
	if _spark_t > 0.0:
		var c := Vector2(facing.x * -3.0, -14)
		draw_rect(Rect2(c.x - 3, c.y, 7, 1), Palette.PAPER)
		draw_rect(Rect2(c.x, c.y - 3, 1, 7), Palette.PAPER)
		draw_rect(Rect2(c.x - 1, c.y - 1, 3, 3), Palette.MUSTARD)
	if dead:
		_draw_puff(1.0 - _dead_t / 1.2, Palette.JADE_DARK)
	if _transform_left > 0.0:
		_draw_puff(1.0 - _transform_left / transform_time, Palette.JADE_DARK if _mutating else Palette.PAPER)
	# 憋氣量（在憋或還沒回滿時）
	if not dead and is_person() and (holding_breath or breath < breath_capacity - 0.05):
		var bar := Rect2(-6, -31 if form == Form.HUMAN or form == Form.FIGHTER else -33, 12, 3)
		draw_rect(bar, Palette.INK)
		var fill := Palette.GLASS if _gasp_t <= 0.0 else Palette.CORAL
		draw_rect(Rect2(bar.position + Vector2(1, 1), Vector2(10.0 * breath / breath_capacity, 1)), fill)
	# 按住變身鍵：頭上一條玩家色的進度條
	if _change_hold > 0.0 and not dead:
		var top := PlayerPuppet.bounds(look).position.y
		var cb := Rect2(-6, top - 5, 12, 3)
		draw_rect(cb, Palette.INK)
		draw_rect(Rect2(cb.position + Vector2(1, 1), Vector2(10.0 * clampf(_change_hold / CHANGE_HOLD, 0.0, 1.0), 1)), Palette.player_colors(player_index)[0])
	# （可以坐／互動的提示改成頭上的按鍵提示，見 _draw_prompts）


## 被醉拳打倒：直挺挺地仰躺在地上，兩手還是往上伸著，頭上轉著金星。
func _draw_knocked() -> void:
	var side := _knock_side
	PixelArt.ellipse(self, Rect2(-14, -3, 28, 5), Palette.SHADOW)
	# 轉 90°：腳在原點那頭、頭朝 side 那邊；整個人置中、背貼地
	draw_set_transform(Vector2(-12.0 * side, -4.0), PI / 2.0 * side)
	var pose := PlayerPuppet.pose("js_stand", "side", 0.0)
	PlayerPuppet.draw(self, "side", side > 0.0, pose, _look())
	draw_set_transform(Vector2.ZERO)
	var head := Vector2(10.0 * side, -6.0)
	var a := Time.get_ticks_msec() / 160.0
	for k in range(3):
		var ang := a + k * TAU / 3.0
		var q := (head + Vector2(cos(ang) * 6.0, sin(ang) * 2.0 - 6.0)).floor()
		if k == 0:
			draw_rect(Rect2(q.x - 1, q.y, 3, 1), Color(Palette.MUSTARD, 0.5))
		draw_rect(Rect2(q.x, q.y, 1, 1), Palette.MUSTARD)
	if _spark_t > 0.0:
		draw_rect(Rect2(head.x - 3, -10, 7, 1), Palette.PAPER)
		draw_rect(Rect2(head.x, -13, 1, 7), Palette.PAPER)


# ─── 按鍵提示：真人玩家頭上直接寫「按哪個鍵、做什麼」 ───

## 這個玩家的某個動作現在對應哪個鍵（有接手把就顯示手把鍵）。
func key_label(verb: String) -> String:
	if (player_index - 1) in Input.get_connected_joypads():
		return {"interact": "A", "transform": "Y", "breath": "B"}[verb]
	if player_index == 1:
		return {"interact": "E", "transform": "Q", "breath": "SPACE"}[verb]
	return {"interact": "ENTER", "transform": "SHIFT", "breath": "."}[verb]


## 現在該顯示的提示：[[動作, 說明, 是否閃爍]]，最重要的放第一個。
func prompts() -> Array:
	var out: Array = []
	if ai_controlled or dead or away or is_transforming() or _ritual_left > 0.0 or _stun_left > 0.0 \
			or _frozen_left > 0.0 or _knocked_left > 0.0:
		return out
	if state == State.SIT:
		out.append(["interact", "STAND UP", false])
		return out
	if dragging != null:
		var g := graveyard()
		var near_plot := g != null and (g.nearest_free_plot(dragging.global_position) >= 0 or g.nearest_free_plot(global_position) >= 0)
		out.append(["interact", "BURY IT" if near_plot else "LET GO", false])
		if dragging.is_restless():
			out.append(["", "HURRY! %ds TILL IT BREAKS OUT" % int(ceil(dragging.breakout_left())), true])
		return out
	# 打得到的殭屍（被定住、倒地的也算：那正是該砍的時候）跟會來抓你的殭屍（要憋氣）是兩回事
	var sword_js := _nearest_jiangshi(28.0, true, true)
	var fist_js := _nearest_jiangshi(24.0, true, false)
	var threat := _nearest_jiangshi(70.0)
	if form == Form.TAOIST and sword_js != null:
		out.append(["transform", "SWORD (%d MORE)" % sword_js.hp if sword_js.hp < JIANGSHI_HP else "SWORD", false])
		if sword_js._seal_immunity > 0.0:
			out.append(["", "SEAL RESIST %dS" % int(ceil(sword_js._seal_immunity)), false])
	elif form == Form.TAOIST and not Rules.sword_breaks_wolf and _nearest_form(Form.WEREWOLF, 28.0, true) != null:
		out.append(["transform", "SWORD: ONLY PUSHES IT BACK", false])
	if form == Form.EXORCIST:
		var wolf := _nearest_form(Form.WEREWOLF, 28.0, true)
		if wolf != null:
			out.append(["transform", "SILVER DAGGER (%d MORE)" % wolf.hp if wolf.hp < WEREWOLF_HP else "SILVER DAGGER", false])
		elif sword_js != null:
			out.append(["transform", "DAGGER: ONLY PUSHES IT BACK", false])
	var thing := hint_thing()
	if thing != null:
		var pr: Array = thing.call("interact_prompt", self)
		out.append(["interact", pr[0], pr[1]])
	elif _hint_seat != null:
		out.append(["interact", "SIT", false])
	else:
		# 站在某樣東西旁邊但現在用不了：說明為什麼（酒喝完了、符還沒生出來、已經有道士了…）
		for node in get_tree().get_nodes_in_group("interactables"):
			var n := node as Node2D
			if n == null or not n.has_method("idle_note"):
				continue
			if global_position.distance_to(n.call("interact_point")) > float(n.get("interact_reach")):
				continue
			var note: String = n.call("idle_note", self)
			if note != "":
				out.append(["", note, false])
	if is_bitten() and talismans <= 0:
		out.push_front(["", "BITTEN! NO TALISMANS: %dS" % int(ceil(bite_left())), true])
	if form == Form.FIGHTER and fist_js != null:
		out.push_front(["transform", "DRUNKEN FIST (%d TO KNOCK DOWN)" % (KNOCKDOWN_HITS - fist_js._knock_count), false])
	if threat != null and is_person() and not holding_breath and _gasp_t <= 0.0 and breath > 0.5:
		out.append(["breath", "HOLD BREATH", true])
	return out


## 最近的殭屍。預設只算會動的（會來抓你的）；被符定住、被打倒在地的要另外說要不要算。
func _nearest_jiangshi(within: float, with_frozen: bool = false, with_knocked: bool = false) -> Player:
	return _nearest_form(Form.JIANGSHI, within, with_frozen, with_knocked)


func _nearest_form(f: Form, within: float, with_frozen: bool = false, with_knocked: bool = false) -> Player:
	var best: Player = null
	var best_d := within
	for node in get_tree().get_nodes_in_group("players"):
		var p := node as Player
		if p == null or p == self or p.dead or p.away or p.form != f:
			continue
		if (p.is_frozen() and not with_frozen) or (p.is_knocked() and not with_knocked):
			continue
		var d := global_position.distance_to(p.global_position)
		if d < best_d:
			best = p
			best_d = d
	return best


func _draw_prompts() -> void:
	var list := prompts()
	var y := -44.0
	for item: Array in list:
		var key := key_label(item[0]) if item[0] != "" else ""
		var text: String = item[1]
		var flash: bool = item[2] and (Time.get_ticks_msec() / 300) % 2 == 0
		var key_w := PixelFont.text_width(key) + 4 if key != "" else -2
		var total := key_w + 2 + PixelFont.text_width(text)
		var x := floorf(-total / 2.0)
		# 底板、鍵帽、說明
		_prompt.draw_rect(Rect2(x - 2, y - 2, total + 4, 10), Color(Palette.INK, 0.75))
		if key != "":
			_prompt.draw_rect(Rect2(x, y - 1, key_w, 8), Palette.PAPER if not flash else Palette.MUSTARD)
			_prompt.draw_rect(Rect2(x + 1, y, key_w - 2, 6), Palette.INK)
			PixelFont.draw_text(_prompt, Vector2(x + 2, y + 1), key, Palette.PAPER if not flash else Palette.MUSTARD)
		PixelFont.draw_text(_prompt, Vector2(x + key_w + 2, y + 1), text, Palette.MUSTARD if flash else Palette.PAPER, Palette.INK)
		y -= 11.0


## 定身符：額頭上多貼一張大黃符（紅字），邊緣閃金光。
## 被聖水燙到、定住的狼人：身上冒白煙。
func _draw_holy_steam() -> void:
	var ph := Time.get_ticks_msec() / 120
	for k in range(4):
		var t := float((ph + k * 3) % 10) / 10.0
		var x := -6 + k * 4 + (k + ph) % 2
		draw_rect(Rect2(x, -18 - t * 16.0, 2, 1), Color(Palette.PAPER, 0.85 * (1.0 - t)))


## 聖水潑到：一圈往外濺的藍白水花。
func _draw_splash(t: float) -> void:
	for k in range(8):
		var ang := k * TAU / 8.0
		var r := 4.0 + t * 9.0
		var q := (Vector2(cos(ang) * r, sin(ang) * r * 0.6 - 14.0 - t * 3.0)).floor()
		draw_rect(Rect2(q, Vector2(2, 2) if k % 2 == 0 else Vector2(1, 1)), Color(Palette.GLASS_HL if k % 2 == 0 else Palette.GLASS, 1.0 - t))


func _draw_freeze_talisman(drop: int) -> void:
	var y := -25 + drop
	var glow := (Time.get_ticks_msec() / 150) % 2 == 0
	draw_rect(Rect2(-3, y - 1, 6, 10), Palette.MUSTARD_DARK if glow else Palette.INK)
	draw_rect(Rect2(-2, y, 4, 8), Palette.MUSTARD)
	draw_rect(Rect2(-1, y + 1, 2, 1), Palette.VERMILION)
	draw_rect(Rect2(0, y + 2, 1, 4), Palette.VERMILION)
	draw_rect(Rect2(-1, y + 5, 2, 1), Palette.VERMILION)
	if glow:
		draw_rect(Rect2(-5, y + 2, 1, 1), Palette.MUSTARD)
		draw_rect(Rect2(4, y + 5, 1, 1), Palette.MUSTARD)


## 變身煙霧：中間閃一下白光蓋住換裝，外圈一圈煙往外擴散、變小、變淡。
func _draw_puff(k: float, tint: Color = Palette.PAPER) -> void:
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
		PixelArt.ellipse(self, r, Color(tint, alpha))
		if i % 3 == 0:
			draw_rect(Rect2(floorf(p.x), floorf(p.y - size), 1, 1), Color(body_color, alpha))
		if _pending_form == Form.FIGHTER or form == Form.FIGHTER:
			draw_rect(Rect2(floorf(p.x) - 1, floorf(p.y), 1, 1), Color(Palette.TERRACOTTA_LIGHT, alpha))
		elif _pending_form == Form.TAOIST or form == Form.TAOIST:
			# 道士的煙帶金光
			draw_rect(Rect2(floorf(p.x) - 1, floorf(p.y), 1, 1), Color(Palette.MUSTARD, alpha))
