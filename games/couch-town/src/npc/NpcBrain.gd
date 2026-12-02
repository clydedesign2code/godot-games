class_name NpcBrain
extends Node2D

## 單人測試用的 AI 朋友：接管 P2，讓它自己在鎮上生活。
## 人類時會輪流做：來找你打招呼、陪你一下（你坐在咖啡廳時可能來同桌）、自己去喝咖啡、
## 回家睡覺（走進鼠尾草色房子、消失一陣子）、在路上玩、去看教堂或宮廟。
## 變身只在你看不到的時候發生（在家裡、或在畫面外），所以你永遠是「遇到」怪物，不會看到變身。
## 怪物時：在街上遊蕩，看到你就追；抓到你會把你彈開、嚇住，自己退開一下，可能再追。
## 過一陣子它會回家，在家裡變回人類。
## 路網：馬路中線一條通道（y=190），往上接到各個目的地的人行道節點。
##
## 同一個腦也拿來控制鎮民（role = "townsfolk"）：過日常生活（喝咖啡、回家、在路上走、去廟或教堂），
## 不會自己變身；但被殭屍碰到一下就會感染，過一陣子（infect_time）當眾異變成殭屍，之後一直是殭屍，
## 只能靠道士砍倒。普通人遇到殭屍會逃跑，或按住憋氣——殭屍感覺不到憋氣的人，會停在旁邊或繞開。

signal activity_changed(activity: String)

const ROAD_Y := 190.0
const WALK_Y := 156.0
const ROAD_X := [40.0, 112.0, 200.0, 352.0, 450.0, 540.0, 640.0, 736.0, 850.0, 940.0, 1050.0, 1188.0, 1250.0]
const SPUR_X := [112.0, 352.0, 540.0, 736.0, 940.0, 1188.0]
const GRAVE_IN := Vector2(1188, 120)
## 整張地圖（給格子尋路用）。
const MAP := Rect2(0, 0, 1288, 240)
const CAFE_IN := Vector2(540, 120)
const HOME_DOOR := Vector2(736, 150)
const CHURCH_SPOT := Vector2(112, 156)
const TEMPLE_SPOT := Vector2(940, 156)
const ACTIVITIES := ["visit", "cafe", "home", "play", "landmark"]
const WEIGHTS := [30.0, 25.0, 15.0, 20.0, 10.0]
const TOWN_ACTIVITIES := ["cafe", "home", "play", "landmark"]
const TOWN_WEIGHTS := [30.0, 20.0, 35.0, 15.0]
## 有棺材時：膽子大的人去抬去埋，好奇的人去掀開看一眼。
const BURY_WEIGHT := 40.0
const PEEK_WEIGHT := 18.0

@export var active := true
## friend＝AI 朋友（單人時的 P2）；townsfolk＝鎮民。
@export_enum("friend", "townsfolk") var role := "friend"
## 控制哪一位（Player.player_index）。
@export var npc_index := 2
## 自己家的門口。
@export var home_door := Vector2(736, 150)
## 遇到殭屍時選擇憋氣（不然就逃跑）的機率。
@export var hold_breath_chance := 0.5
## 會不會對危險有反應（逃跑／憋氣）；測試時可以關掉。
@export var react := true
## AI 朋友被道士砍倒後，多久在家裡醒來（變回人）。
@export var respawn_time := 8.0
## 怪物當夠了會不會自己回家變回人（只有 AI 朋友會；玩法不允許時也不會，見 _reverts()）。
@export var can_revert := true
## 遊蕩範圍；空的＝整條街（房間模式把殭屍關在自己的房間裡）。
@export var roam_rect := Rect2()
@export var sit_time := Vector2(12, 20)
@export var sleep_time := Vector2(12, 20)
@export var hang_time := Vector2(6, 10)
@export var monster_time := Vector2(50, 80)
## 睡醒時變成怪物的機率。
@export var monster_after_sleep := 0.45
## 在畫面外時，每隔 offscreen_roll_every 秒擲一次變身。
@export var offscreen_change_chance := 0.2
@export var offscreen_roll_every := 30.0
## 變回人類後多久內不會再變。
@export var monster_cooldown := 40.0
## 怪物看得到你的距離（px）。
@export var sight := 110.0
@export var chase_give_up := 8.0
## 狼人追人時的速度比例（全速會比人快太多，躲不掉）。
@export var werewolf_chase_scale := 0.8
## 抓到人、退開之後，多久內不會再追。
@export var after_catch_calm := 4.0
@export var debug_draw := false

var npc: Player
var activity := ""
var step := ""

var _level: Node
var _camera: SharedCamera
var _rng := RandomNumberGenerator.new()
var _graph := {}
var _path: Array[Vector2] = []
var _goal := Vector2.ZERO
var _timer := 0.0
var _goal_seat: Seat = null
var _stuck_t := 0.0
var _stuck_pos := Vector2.ZERO
var _replan_t := 0.0
var _monster_left := 0.0
var _cooldown := 0.0
var _roll_t := 0.0
var _pending_monster := -1
var _chase_t := 0.0
var _calm_t := 0.0
var _waypoints_left := 0
## 卡住而放棄活動的次數（除錯與測試用）。
var stuck_count := 0
var _nudge_t := 0.0
var _nudge_dir := Vector2.ZERO
var _strikes := 0
var _target: Player = null
var _ignore: Player = null
var _ignore_t := 0.0
var _threat: Player = null
var _dead_wait := 0.0
## 好奇心（0..1，每個人不同）：越高越常去掀棺材，越低越常去抬去埋。
var curiosity := 0.5
var _coffin: Coffin = null


func _ready() -> void:
	z_index = 40
	process_physics_priority = -10
	add_to_group("npc_brains")
	_rng.randomize()
	_build_graph()
	_level = get_parent()
	_roll_t = offscreen_roll_every
	curiosity = _rng.randf()


func setup(level: Node, controlled: Player, camera: SharedCamera) -> void:
	_level = level
	npc = controlled
	_camera = camera
	if npc != null and not npc.died.is_connected(_on_died):
		npc.died.connect(_on_died)
		npc.form_changed.connect(_on_form_changed)
		npc.revived.connect(_on_revived)
	if role == "townsfolk" and npc != null:
		npc.ai_controlled = true


func is_infected() -> bool:
	return npc != null and npc.is_infected()


## 被殭屍碰到：開始潛伏（計時在 Player 身上），時間一到就異變。
func infect() -> void:
	if npc != null:
		npc.infect()


## 變成殭屍（被感染異變、或 AI 朋友自己偷偷變）：開始當怪物。
func _on_form_changed(_p: Player, f: Player.Form) -> void:
	if f != Player.Form.JIANGSHI and f != Player.Form.WEREWOLF:
		# 還在當怪物的時候被變回人（例如狼人被驅魔人的銀匕首解除詛咒）：不再追人，回去過日子
		if not npc.dead and activity in ["prowl", "chase", "retreat", "lost"]:
			_calm_t = 3.0
			_cooldown = monster_cooldown
			_end()
		return
	_clear_pose()
	npc.ai_hold_breath = false
	if npc.away and activity != "revert":
		# 在家裡睡覺時發作：直接衝出家門
		npc.global_position = home_door
		npc.set_away(false)
		queue_redraw()
	if npc.ai_controlled and activity not in ["prowl", "chase", "retreat", "lost"]:
		_monster_left = _rng.randf_range(monster_time.x, monster_time.y)
		_start("prowl")


## 從棺材裡跳出來了：繼續當怪物。
func _on_revived(_p: Player) -> void:
	_clear_pose()
	_monster_left = _rng.randf_range(monster_time.x, monster_time.y)
	_calm_t = 0.0
	_start("prowl")


func _on_died(_p: Player) -> void:
	_path.clear()
	_clear_pose()
	npc.ai_move = Vector2.ZERO
	npc.ai_hold_breath = false
	activity = "dead"
	step = ""
	_dead_wait = respawn_time


func human() -> Player:
	if _level == null:
		return null
	for p in _camera.players():
		if not p.ai_controlled:
			return p
	return null


## 手動指定下一個活動（測試與除錯用）。
func force(what: String) -> void:
	_clear_pose()
	if npc != null and npc.is_sitting():
		npc.stand_up()
	if npc != null and npc.away and what != "home":
		npc.set_away(false)
	_start(what)


## 原地站著 seconds 秒（測試與除錯用）。
func force_wait(seconds: float) -> void:
	force("wait")
	_timer = seconds


## 想變成某個怪物：會等到沒人看見時才變（測試與除錯用）。
func request_monster(f: Player.Form) -> void:
	_pending_monster = int(f)


## 當怪物當夠了會不會自己回家變回人：只有 AI 朋友，而且這種玩法允許它自己變來變去。
## 鎮民（和房間模式的殭屍）永遠不會自己變回來，只能靠道士砍倒。
func _reverts() -> bool:
	return role == "friend" and can_revert and Rules.friend_secret_change


## 接手控制（F2 把 P2 交給 AI）：不管它之前在做什麼，照現在的型態重新開始。
func take_over() -> void:
	_path.clear()
	activity = ""
	step = ""
	_monster_left = _rng.randf_range(monster_time.x, monster_time.y)


## 交還控制（切回雙人模式時）。
func release() -> void:
	if npc == null:
		return
	npc.ai_move = Vector2.ZERO
	_clear_pose()
	if npc.away:
		npc.set_away(false)
	_path.clear()
	activity = ""
	step = ""
	queue_redraw()


func is_on_screen() -> bool:
	if npc == null or _camera == null or npc.away:
		return false
	return _camera.view_rect().grow(8).intersects(npc.visual_rect())


func is_monster() -> bool:
	return npc != null and (npc.form == Player.Form.JIANGSHI or npc.form == Player.Form.WEREWOLF)


# ─────────────────────────── 主迴圈 ───────────────────────────

func _physics_process(delta: float) -> void:
	if not active or npc == null or not npc.ai_controlled:
		return
	if npc.dead:
		# 鎮民倒下就不會再起來；AI 朋友過一陣子在家裡醒來
		if role == "friend" and npc.coffin == null and not (npc.buried and Rules.buried_rise):
			# 還封在棺材裡就等；不是封棺倒下（或埋了但這個玩法埋了不會出來）才在家醒來；
			# 埋了會出來的玩法：跟鎮民一樣，由墓園讓他變回人從墳裡出來
			_dead_wait -= delta
			if _dead_wait <= 0.0:
				npc.revive(home_door)
				_cooldown = monster_cooldown
				_end()
		return
	if activity == "dead":
		# 從墳裡變回人出來了（Graveyard 讓他復活）：重新過日子
		_cooldown = monster_cooldown
		_end()
	_cooldown = maxf(0.0, _cooldown - delta)
	_calm_t = maxf(0.0, _calm_t - delta)
	_ignore_t = maxf(0.0, _ignore_t - delta)
	if is_monster() and not npc.away and _reverts():
		_monster_left -= delta
	if role == "friend":
		_hidden_change(delta)
	if npc.is_transforming() or npc.is_stunned() or npc.is_frozen() or npc.is_knocked():
		npc.ai_move = Vector2.ZERO
		return
	if not is_monster() and react and activity not in ["flee", "hide"]:
		_check_danger()
	match activity:
		"cafe", "join":
			_tick_cafe(delta)
		"home":
			_tick_home(delta)
		"visit":
			_tick_visit(delta)
		"play":
			_tick_play(delta)
		"landmark":
			_tick_landmark(delta)
		"prowl":
			_tick_prowl(delta)
		"chase":
			_tick_chase(delta)
		"retreat":
			_tick_retreat(delta)
		"revert":
			_tick_revert(delta)
		"lost":
			_tick_lost(delta)
		"bury":
			_tick_bury(delta)
		"peek":
			_tick_peek(delta)
		"wait":
			npc.ai_move = Vector2.ZERO
			_timer -= delta
			if _timer <= 0.0:
				_end()
		"flee":
			_tick_flee(delta)
		"hide":
			_tick_hide(delta)
		_:
			_choose_next()
	if debug_draw or (npc.away and step == "sleep"):
		queue_redraw()


func _choose_next() -> void:
	if is_monster():
		_start("prowl")
		return
	var acts: Array = (ACTIVITIES if role == "friend" else TOWN_ACTIVITIES).duplicate()
	var weights: Array = (WEIGHTS if role == "friend" else TOWN_WEIGHTS).duplicate()
	if _open_coffin() != null:
		acts.append("bury")
		weights.append(BURY_WEIGHT * (1.0 - curiosity))
		acts.append("peek")
		weights.append(PEEK_WEIGHT * curiosity)
	var total := 0.0
	for w in weights:
		total += w
	var roll := _rng.randf() * total
	for i in range(acts.size()):
		roll -= weights[i]
		if roll <= 0.0:
			_start(acts[i])
			return
	_start("play")


func _start(what: String) -> void:
	activity = what
	step = "go"
	_path.clear()
	_timer = 0.0
	_replan_t = 0.0
	_stuck_t = 0.0
	_stuck_pos = npc.global_position
	_strikes = 0
	_nudge_t = 0.0
	_chase_t = 0.0
	_goal_seat = null
	npc.ai_move = Vector2.ZERO
	if what != "hide":
		npc.ai_hold_breath = false
	if what != "bury":
		npc.stop_drag()
	match what:
		"home", "revert":
			_go(home_door)
		"landmark":
			_go(CHURCH_SPOT if _rng.randf() < 0.5 else TEMPLE_SPOT)
		"play":
			_waypoints_left = 3
			_go(_random_street_point())
		"prowl":
			_go(_random_street_point())
	activity_changed.emit(what)


func _end() -> void:
	_clear_pose()
	npc.ai_move = Vector2.ZERO
	npc.ai_hold_breath = false
	npc.stop_drag()
	activity = ""
	step = ""


func _clear_pose() -> void:
	if npc != null:
		npc.pose_override = ""


# ─────────────────────────── 人類活動 ───────────────────────────

func _tick_cafe(delta: float) -> void:
	match step:
		"go":
			if _goal_seat == null or not _goal_seat.is_free():
				_goal_seat = _pick_seat()
				if _goal_seat == null:
					_end()
					return
				_go(Vector2(_goal_seat.global_position.x, 98))
			if _follow(delta):
				npc.sit_on(_goal_seat)
				step = "sit"
				_timer = _rng.randf_range(sit_time.x, sit_time.y)
		"sit":
			_timer -= delta
			var p := human()
			# 一起坐的時候：你站起來它就跟著走；最多坐 30 秒
			var leave := _timer <= 0.0
			if activity == "join":
				leave = (p == null or not p.is_sitting()) or _timer <= -10.0
			if leave or not npc.is_sitting():
				if npc.is_sitting():
					npc.stand_up()
				_end()


func _tick_home(delta: float) -> void:
	match step:
		"go":
			if _follow(delta):
				npc.set_away(true)
				step = "sleep"
				_timer = _rng.randf_range(sleep_time.x, sleep_time.y)
		"sleep":
			_timer -= delta
			if _timer <= 0.0:
				# 在家裡沒人看得到：AI 朋友可能醒來就是怪物了（鎮民不會自己變，只會被感染）
				if role == "friend" and Rules.friend_secret_change and _cooldown <= 0.0 and _rng.randf() < monster_after_sleep:
					_become_monster(_random_monster())
				npc.global_position = home_door
				npc.set_away(false)
				queue_redraw()
				_end()


func _tick_visit(delta: float) -> void:
	var p := human()
	if p == null or p.away:
		_end()
		return
	match step:
		"go":
			_replan_t -= delta
			if _replan_t <= 0.0 or _path.is_empty():
				_replan_t = 1.0
				_go(_beside(p))
			_follow(delta)
			if npc.global_position.distance_to(p.global_position) < 22.0:
				npc.ai_move = Vector2.ZERO
				step = "greet"
				_timer = 2.0
				npc.pose_override = "wave"
		"greet":
			_face(p.global_position)
			_timer -= delta
			if _timer <= 0.0:
				_clear_pose()
				var seat := _seat_next_to(p)
				if seat != null:
					activity = "join"
					step = "go"
					_goal_seat = seat
					_go(Vector2(seat.global_position.x, 98))
					_timer = 0.0
				else:
					step = "hang"
					_timer = _rng.randf_range(hang_time.x, hang_time.y)
		"hang":
			_timer -= delta
			var d := npc.global_position.distance_to(p.global_position)
			if d > 30.0:
				_replan_t -= delta
				if _replan_t <= 0.0 or _path.is_empty():
					_replan_t = 0.8
					_go(_beside(p))
				_follow(delta)
			else:
				npc.ai_move = Vector2.ZERO
				_face(p.global_position)
			if _timer <= 0.0:
				_end()


func _tick_play(delta: float) -> void:
	match step:
		"go":
			if _follow(delta):
				step = "pause"
				_timer = _rng.randf_range(0.8, 2.0)
				if _rng.randf() < 0.35:
					npc.pose_override = "cheer" if _rng.randf() < 0.5 else "wave"
		"pause":
			_timer -= delta
			if _timer <= 0.0:
				_clear_pose()
				_waypoints_left -= 1
				if _waypoints_left <= 0:
					_end()
				else:
					step = "go"
					_go(_random_street_point())


func _tick_landmark(delta: float) -> void:
	match step:
		"go":
			if _follow(delta):
				step = "look"
				npc.facing = Vector2.UP
				_timer = _rng.randf_range(3.0, 5.0)
		"look":
			npc.ai_move = Vector2.ZERO
			npc.facing = Vector2.UP
			_timer -= delta
			if _timer <= 0.0:
				_end()


# ─────────────────────────── 怪物 ───────────────────────────

func _hidden_change(delta: float) -> void:
	if is_monster() or npc.away or npc.is_sitting():
		return
	if _pending_monster >= 0:
		if not is_on_screen():
			_become_monster(Player.Form.values()[_pending_monster])
			_pending_monster = -1
			_start("prowl")
		return
	_roll_t -= delta
	if _roll_t > 0.0:
		return
	_roll_t = offscreen_roll_every
	if not Rules.friend_secret_change:
		return
	if _cooldown <= 0.0 and not is_on_screen() and _rng.randf() < offscreen_change_chance:
		_become_monster(_random_monster())
		_start("prowl")


func _become_monster(f: Player.Form) -> void:
	_clear_pose()
	npc.set_form(f)
	_monster_left = _rng.randf_range(monster_time.x, monster_time.y)


func _random_monster() -> Player.Form:
	return Player.Form.JIANGSHI if _rng.randf() < 0.5 else Player.Form.WEREWOLF


## 怪物感覺得到的人：活著、在外面、是人（普通人、道士、醉拳師傅）；殭屍感覺不到正在憋氣的人。
func _senses(p: Player) -> bool:
	if p == null or p == npc or p.away or p.dead:
		return false
	if not p.is_person():
		return false
	if npc.form == Player.Form.JIANGSHI and p.holding_breath:
		return false
	return not (p == _ignore and _ignore_t > 0.0)


## 最近的獵物（看得到的範圍內）。
func _prey() -> Player:
	if _calm_t > 0.0:
		return null
	var best: Player = null
	var best_d := sight
	for p in _camera.players():
		if not _senses(p):
			continue
		var d := npc.global_position.distance_to(p.global_position)
		if d < best_d:
			best = p
			best_d = d
	return best


func _tick_prowl(delta: float) -> void:
	if _reverts() and _monster_left <= 0.0:
		_start("revert")
		return
	var prey := _prey()
	if prey != null:
		_start("chase")
		_target = prey
		return
	if _follow(delta):
		_go(_random_street_point())


func _tick_chase(delta: float) -> void:
	var p := _target
	if p == null or p.away or p.dead or p.form == Player.Form.JIANGSHI or p.form == Player.Form.WEREWOLF:
		_start("prowl")
		return
	if npc.form == Player.Form.JIANGSHI and p.holding_breath:
		# 對方憋住氣：殭屍感覺不到了，停在旁邊一陣子，然後繞開
		_start("lost")
		_target = p
		_timer = _rng.randf_range(1.5, 4.0)
		return
	_chase_t += delta
	if _chase_t > chase_give_up or (_reverts() and _monster_left <= 0.0):
		_calm_t = 3.0
		_start("prowl")
		return
	var to := p.global_position - npc.global_position
	if to.length() < 10.0:
		_catch(p)
		_start("retreat")
		_target = p
		_timer = 2.5
		return
	# 先直接衝過去；卡住了就沿路網繞過去
	if _path.is_empty():
		npc.ai_move = to.normalized()
		_check_stuck(delta, true)
	else:
		_follow(delta)
		_replan_t -= delta
		if _replan_t <= 0.0:
			_path.clear()
	if npc.form == Player.Form.WEREWOLF:
		npc.ai_move *= werewolf_chase_scale


## 抓到人：彈開＋嚇住；殭屍碰到普通人還會感染（醉拳師傅要咬三下；真人玩家要看 Rules.players_get_infected）。
func _catch(p: Player) -> void:
	var was := p.form
	p.stun(npc.global_position, npc)
	if npc.form == Player.Form.JIANGSHI and (was == Player.Form.HUMAN or was == Player.Form.FIGHTER):
		p.infect()


## 獵物憋住氣：站在旁邊發愣一下，然後走開，暫時不再理它。
func _tick_lost(delta: float) -> void:
	npc.ai_move = Vector2.ZERO
	if _target != null:
		_face(_target.global_position)
	_timer -= delta
	if _timer <= 0.0:
		_ignore = _target
		_ignore_t = _rng.randf_range(4.0, 8.0)
		_start("prowl")


func _tick_retreat(delta: float) -> void:
	var p := _target
	_timer -= delta
	if p != null:
		var away_dir := npc.global_position - p.global_position
		npc.ai_move = away_dir.normalized() * 0.7 if away_dir.length() > 0.1 else Vector2.ZERO
	if _timer <= 0.0:
		# 抓到人之後給對方一點時間逃開
		_calm_t = after_catch_calm
		_start("prowl")


func _tick_revert(delta: float) -> void:
	match step:
		"go":
			if _follow(delta):
				npc.set_away(true)
				npc.set_form(Player.Form.HUMAN)
				step = "sleep"
				_timer = 6.0
		"sleep":
			_timer -= delta
			if _timer <= 0.0:
				_cooldown = monster_cooldown
				npc.global_position = home_door
				npc.set_away(false)
				queue_redraw()
				_end()


# ─────────────────────────── 棺材：抬去埋、掀開看 ───────────────────────────

## 最近、還可以加入抬的棺材。
func _open_coffin() -> Coffin:
	var best: Coffin = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("coffins"):
		var c := node as Coffin
		if c == null or not c.can_join():
			continue
		var d := npc.global_position.distance_to(c.global_position)
		if d < best_d:
			best = c
			best_d = d
	return best


func _graveyard() -> Graveyard:
	return get_tree().get_first_node_in_group("graveyard") as Graveyard


## 抬棺：走到棺材旁 → 抬起來 → 帶頭的人抬去墓園最近的空墓穴埋掉；後加入的人跟在棺材旁邊幫忙。
func _tick_bury(delta: float) -> void:
	if _coffin == null or not is_instance_valid(_coffin):
		_coffin = _open_coffin()
		if _coffin == null:
			_end()
			return
		_go(_coffin.global_position + Vector2(0, 4))
	var g := _graveyard()
	match step:
		"go":
			if not _coffin.can_join() and npc.dragging != _coffin:
				_coffin = null
				return
			_replan_t -= delta
			if _replan_t <= 0.0:
				_replan_t = 1.0
				_go(_coffin.global_position + Vector2(0, 4))
			_follow(delta)
			if npc.global_position.distance_to(_coffin.global_position) < 14.0:
				npc.start_drag(_coffin)
				step = "carry"
				_path.clear()
		"carry":
			if npc.dragging != _coffin or g == null:
				_coffin = null
				_end()
				return
			if _coffin.dragger == npc:
				# 帶頭：抬去最近的空墓穴
				var i := g.any_free_plot(npc.global_position)
				if i < 0:
					_end()
					return
				var spot := g.plot_global(i) + Vector2(0, 14)
				if _path.is_empty() or _goal.distance_to(spot) > 1.0:
					_go(spot)
				_follow(delta)
				if g.nearest_free_plot(_coffin.global_position) >= 0 or npc.global_position.distance_to(spot) < 6.0:
					npc.try_bury()
					_coffin = null
					_end()
			else:
				# 幫忙抬：走在棺材旁邊
				var side := Vector2(0, 7) if (npc.player_index % 2 == 0) else Vector2(0, -6)
				var to := _coffin.global_position + side - npc.global_position
				npc.ai_move = to.normalized() if to.length() > 3.0 else Vector2.ZERO


## 好奇去掀棺材：封得夠久就會放出殭屍（自己嚇得快逃），不然看一眼就走。
func _tick_peek(delta: float) -> void:
	match step:
		"go":
			if _coffin == null or not is_instance_valid(_coffin) or not _coffin.is_free():
				_coffin = _open_coffin()
				if _coffin == null or not _coffin.is_free():
					_end()
					return
				_go(_coffin.global_position + Vector2(-14, 2))
			if _follow(delta) or npc.global_position.distance_to(_coffin.global_position) < 16.0:
				_face(_coffin.global_position)
				var out := _coffin.open_by(npc)
				_coffin = null
				if out:
					_threat = _nearest_monster(40.0)
					_start("flee")
					_timer = 3.5
				else:
					step = "look"
					_timer = 1.5
					npc.pose_override = "scared"
		"look":
			npc.ai_move = Vector2.ZERO
			_timer -= delta
			if _timer <= 0.0:
				_end()


# ─────────────────────────── 普通人：感染、逃跑、憋氣 ───────────────────────────

## 最近、而且看得到自己的怪物（被定住、倒下的不算）。
func _nearest_monster(within: float) -> Player:
	var best: Player = null
	var best_d := within
	for p in _camera.players():
		if p == npc or p.away or p.dead or p.is_frozen() or p.is_knocked():
			continue
		if p.form != Player.Form.JIANGSHI and p.form != Player.Form.WEREWOLF:
			continue
		var d := npc.global_position.distance_to(p.global_position)
		if d < best_d:
			best = p
			best_d = d
	return best


func _check_danger() -> void:
	if npc.away:
		return
	var m := _nearest_monster(60.0)
	if m == null:
		return
	if npc.is_sitting():
		npc.stand_up()
	_clear_pose()
	_threat = m
	if m.form == Player.Form.JIANGSHI and npc.breath > 2.0 and _rng.randf() < hold_breath_chance:
		_start("hide")
	else:
		_start("flee")
		_timer = _rng.randf_range(3.0, 4.5)


func _tick_flee(delta: float) -> void:
	_timer -= delta
	if _threat != null and not _threat.dead:
		var away_dir := npc.global_position - _threat.global_position
		if away_dir.length() < 0.1:
			away_dir = Vector2.DOWN
		if _nudge_t > 0.0:
			_nudge_t -= delta
			npc.ai_move = _nudge_dir
		else:
			npc.ai_move = away_dir.normalized()
			_check_stuck(delta, true)
	if _timer <= 0.0:
		npc.ai_move = Vector2.ZERO
		_end()


func _tick_hide(_delta: float) -> void:
	npc.ai_move = Vector2.ZERO
	var near := _threat != null and not _threat.dead and _threat.form == Player.Form.JIANGSHI \
		and npc.global_position.distance_to(_threat.global_position) < 80.0
	if near and npc.breath > 0.05 and not npc.is_gasping():
		npc.ai_hold_breath = true
		return
	npc.ai_hold_breath = false
	if near:
		# 憋不住了，殭屍還在旁邊：快逃
		_start("flee")
		_timer = 3.0
	else:
		_end()


# ─────────────────────────── 走路 ───────────────────────────

func _build_graph() -> void:
	_graph.clear()
	for i in range(ROAD_X.size()):
		var n := Vector2(ROAD_X[i], ROAD_Y)
		_link(n, n)
		if i > 0:
			_link(n, Vector2(ROAD_X[i - 1], ROAD_Y))
	for x in SPUR_X:
		_link(Vector2(x, WALK_Y), Vector2(x, ROAD_Y))
	_link(CAFE_IN, Vector2(540, WALK_Y))
	_link(GRAVE_IN, Vector2(1188, WALK_Y))


func _link(a: Vector2, b: Vector2) -> void:
	if not _graph.has(a):
		_graph[a] = []
	if not _graph.has(b):
		_graph[b] = []
	if a != b:
		(_graph[a] as Array).append(b)
		(_graph[b] as Array).append(a)


func _nearest(p: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var best_d := INF
	for n: Vector2 in _graph:
		var d := p.distance_to(n)
		if d < best_d:
			best = n
			best_d = d
	return best


func _bfs(a: Vector2, b: Vector2) -> Array[Vector2]:
	var prev := {a: a}
	var queue: Array[Vector2] = [a]
	while not queue.is_empty():
		var cur: Vector2 = queue.pop_front()
		if cur == b:
			break
		for nxt: Vector2 in _graph[cur]:
			if not prev.has(nxt):
				prev[nxt] = cur
				queue.append(nxt)
	var out: Array[Vector2] = []
	if not prev.has(b):
		return out
	var c := b
	while c != a:
		out.push_front(c)
		c = prev[c]
	out.push_front(a)
	return out


## 規劃到 to 的路徑：平常走馬路中線的路網（看起來像在逛街）；
## 起點到路網、路網到終點這兩段如果被牆擋住，就改問格子地圖（NavGrid）怎麼繞。
## 不在這裡重設「卡住」的計時：追人、陪人時每秒都會重新規劃，之前一重設就永遠偵測不到卡住，
## AI 會隔著牆一直頂（例如你在咖啡廳裡貼著牆、它在外面的人行道）。
func _go(to: Vector2) -> void:
	_goal = to
	_path.clear()
	var from := npc.global_position
	if from.distance_to(to) < 40.0:
		# 很近：中間沒有牆就直接走過去，有牆就照格子地圖繞（走門）
		if _clear_line(from, to):
			_path.append(to)
		else:
			_path.append_array(_grid_path(from, to))
		return
	var nodes := _bfs(_nearest(from), _nearest(to))
	if nodes.is_empty():
		_path.append_array(_grid_path(from, to))
		return
	# 已經在馬路上、而且第二個節點比較近：不用先倒退去第一個節點
	if nodes.size() >= 2 and from.y > 172.0 and nodes[0].y == ROAD_Y and nodes[1].y == ROAD_Y \
			and from.distance_to(nodes[1]) < nodes[0].distance_to(nodes[1]):
		nodes.pop_front()
	# 不在路網上（例如逃到房子後面）：先繞回路網
	if not _clear_line(from, nodes[0]):
		var lead := _grid_path(from, nodes[0])
		if not lead.is_empty():
			lead.pop_back()
		_path.append_array(lead)
	_path.append_array(nodes)
	var last: Vector2 = nodes[nodes.size() - 1]
	if _clear_line(last, to):
		_path.append(to)
	else:
		_path.append_array(_grid_path(last, to))


## 格子地圖找到的路；找不到就退回「直接走過去」（至少會卡住、被偵測到、然後放棄）。
func _grid_path(from: Vector2, to: Vector2) -> Array[Vector2]:
	var out := _nav().path(from, to)
	if out.is_empty():
		out.append(to)
	return out


## 整個關卡共用一張格子地圖（第一次要用時才建）。
func _nav() -> NavGrid:
	var holder: Node = _level if _level != null else get_parent()
	if not holder.has_meta("nav_grid"):
		holder.set_meta("nav_grid", NavGrid.new(npc.get_world_2d(), MAP))
	return holder.get_meta("nav_grid")


## 從 a 走直線到 b，一個人的身體寬度會不會撞到牆、桌子這類不會動的東西（人不算）。
func _clear_line(a: Vector2, b: Vector2) -> bool:
	if a.distance_to(b) < 0.5:
		return true
	var box := RectangleShape2D.new()
	box.size = Vector2(8, 4)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.collision_mask = 1
	query.transform = Transform2D(0.0, a + Vector2(0, -2))
	query.motion = b - a
	var hit := npc.get_world_2d().direct_space_state.cast_motion(query)
	return hit.is_empty() or hit[0] >= 1.0


## 沿路徑走一步；到終點回傳 true。
func _follow(delta: float) -> bool:
	if _path.is_empty():
		npc.ai_move = Vector2.ZERO
		return true
	if _nudge_t > 0.0:
		# 卡住後先往旁邊讓一步再繼續
		_nudge_t -= delta
		npc.ai_move = _nudge_dir
		return false
	var to := _path[0] - npc.global_position
	var reach := 3.0 if _path.size() == 1 else 5.0
	if to.length() < reach:
		_path.pop_front()
		if _path.is_empty():
			npc.ai_move = Vector2.ZERO
			return true
		to = _path[0] - npc.global_position
	npc.ai_move = to.normalized() * (1.0 if to.length() > 8.0 else 0.6)
	_check_stuck(delta, activity == "chase")
	return false


## 一秒半沒什麼進展就算卡住：先往旁邊讓一步；第二次照格子地圖重新找路繞過去；連續卡三次才放棄這個活動。
func _check_stuck(delta: float, chasing: bool) -> void:
	_stuck_t += delta
	if _stuck_t < 1.5:
		return
	var moved := npc.global_position.distance_to(_stuck_pos)
	_stuck_t = 0.0
	_stuck_pos = npc.global_position
	if moved > 4.0:
		_strikes = 0
		return
	_strikes += 1
	var heading := npc.ai_move if npc.ai_move.length() > 0.1 else Vector2.RIGHT
	_nudge_dir = heading.orthogonal().normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
	_nudge_t = 0.45
	if chasing:
		if activity == "chase" and _target != null:
			_go(_target.global_position)
			_replan_t = 3.0
		_nudge_t = 0.45
	elif _strikes == 2 and not _path.is_empty():
		_path = _grid_path(npc.global_position, _goal)
	elif _strikes >= 3:
		stuck_count += 1
		_end()


func _random_street_point() -> Vector2:
	if roam_rect.size.x > 0.0:
		return Vector2(_rng.randf_range(roam_rect.position.x + 16.0, roam_rect.end.x - 16.0), _rng.randf_range(172.0, 204.0))
	return Vector2(_rng.randf_range(40.0, 1050.0), _rng.randf_range(178.0, 202.0))


func _beside(p: Player) -> Vector2:
	var side := -16.0 if npc.global_position.x < p.global_position.x else 16.0
	return p.global_position + Vector2(side, 2.0)


func _face(target: Vector2) -> void:
	var v := target - npc.global_position
	if v.length() < 0.5:
		return
	if absf(v.x) >= absf(v.y):
		npc.facing = Vector2.RIGHT if v.x > 0.0 else Vector2.LEFT
	else:
		npc.facing = Vector2.DOWN if v.y > 0.0 else Vector2.UP


func _pick_seat() -> Seat:
	var free: Array[Seat] = []
	for node in get_tree().get_nodes_in_group("seats"):
		var s := node as Seat
		if s != null and s.is_free():
			free.append(s)
	if free.is_empty():
		return null
	return free[_rng.randi() % free.size()]


## 你坐在咖啡廳時，同一桌還空著的椅子。
func _seat_next_to(p: Player) -> Seat:
	if not p.is_sitting() or p.seat == null or p.seat.table_id == "":
		return null
	for node in get_tree().get_nodes_in_group("seats"):
		var s := node as Seat
		if s != null and s.is_free() and s.table_id == p.seat.table_id:
			return s
	return null


# ─────────────────────────── 畫面 ───────────────────────────

func _draw() -> void:
	if npc == null:
		return
	# 睡覺時門上飄出 Z（由小到大，往上飄、慢慢變淡）
	if npc.away and step == "sleep":
		var t := Time.get_ticks_msec() / 1000.0
		for k in range(3):
			var phase := fmod(t * 0.5 + k / 3.0, 1.0)
			var size := 3 + int(phase * 3.0)
			var pos := (home_door + Vector2(10 + phase * 8.0, -34 - phase * 14.0)).floor()
			_draw_z(pos, size, 1.0 - phase * 0.8)
	if debug_draw and npc.ai_controlled:
		var label := "%s %s %s" % [npc.form_name().substr(0, 4), activity, step]
		var at := npc.global_position + Vector2(-PixelFont.text_width(label) / 2.0, -40)
		PixelFont.draw_text(self, at.floor(), label.to_upper(), Palette.MUSTARD, Palette.INK)
		for k in range(_path.size()):
			draw_rect(Rect2(_path[k] - Vector2(1, 1), Vector2(2, 2)), Palette.MUSTARD)


## 畫一個 size×size 的 Z（深色，帶淺色陰影）。
func _draw_z(pos: Vector2, size: int, alpha: float) -> void:
	for pass_i in range(2):
		var o := Vector2(1, 1) if pass_i == 0 else Vector2.ZERO
		# 牆是淺色的：Z 用深色，底下墊一層淺色描邊
		var c := Color(Palette.PAPER, 0.8 * alpha) if pass_i == 0 else Color(Palette.INK_SOFT, alpha)
		draw_rect(Rect2(pos + o, Vector2(size, 1)), c)
		draw_rect(Rect2(pos + o + Vector2(0, size - 1), Vector2(size, 1)), c)
		for i in range(1, size - 1):
			draw_rect(Rect2(pos + o + Vector2(size - 1 - i, i), Vector2(1, 1)), c)
