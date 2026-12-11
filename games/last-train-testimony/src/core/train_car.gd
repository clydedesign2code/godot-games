class_name TrainCar
extends RefCounted

## 《末班車證詞》灰盒的全部規則。純資料，不碰任何節點，測試可以直接 new 一台。
## 座標 Vector2i(排, 列)：排 1（車頭）～7（車尾），列 0 左窗、1 走道、2 右窗。

const ROWS := 7
const AISLE := 1
const LAST_TURN := 6
## 這些回合在隧道裡：回合開始時怪異在黑暗中移動，整回合視野只剩身邊一格。
const TUNNEL_TURNS: Array[int] = [2, 4]
const AP_PER_TURN := 3
const HAND_SIZE := 4
const START_CREDIBILITY := 2
## 一般乘客在隧道裡隨手換位的機率（雜訊，讓怪異的移動不會一眼就看穿）。
const NOISE_MOVE_CHANCE := 0.4
const DECK_IDS: Array[String] = ["swap", "push", "blind", "dash", "lighter", "ticket", "eavesdrop", "glance", "salt", "beckon"]
const FIXED_IDS: Array[String] = ["accuse", "door"]
const NAMES: Array[String] = ["A", "B", "C", "D", "E", "F"]
const HINTS: Array[String] = [
	"聽說它從不坐雙數排。",
	"進隧道時，它總往車頭方向挪兩排。",
	"它怕火光，一照就往車尾縮。",
]
const LANE_NAMES: Array[String] = ["左窗", "走道", "右窗"]
const NOWHERE := Vector2i(-1, -1)

enum State { PLAYING, WON, LOST }

class Passenger:
	var id := ""
	var pos := Vector2i.ZERO
	var is_anomaly := false
	var has_mark := false
	var testimony := ""
	var heard := false
	## -1 還沒看過，0 沒有印記，1 有印記
	var mark_seen := -1
	var revealed := false
	var wronged := false
	var reactions: Array[String] = []
	## 每回合開始時「你看得到的」位置；看不到記 NOWHERE。
	var history: Array[Vector2i] = []
	## 玩家自己的標記：0 未標、1 可疑、2 排除
	var tag := 0

var rng := RandomNumberGenerator.new()
var run_seed := 0
var turn := 1
var ap := AP_PER_TURN
var credibility := START_CREDIBILITY
var state := State.PLAYING
var end_reason := ""
var player := Vector2i(ROWS, AISLE)
var passengers: Array[Passenger] = []
var salted: Dictionary = {}
var lit: Dictionary = {}
var deck: Array[String] = []
var discard: Array[String] = []
var hand: Array[String] = []
var cards: Dictionary = {}
## 上一次隧道裡的移動：[{id, from, to}]
var last_moves: Array[Dictionary] = []
## 目前畫面上要畫出來的移動箭頭（你親眼看到的，或回頭張望想起的）
var shown_moves: Array[Dictionary] = []
var log_lines: Array[String] = []
## 隧道裡親眼看到的移動，等回合標題寫進紀錄後再補上。
var _pending_lines: Array[String] = []


func _init(seed_value: int = -1) -> void:
	if seed_value < 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	run_seed = rng.seed
	for id in DECK_IDS + FIXED_IDS:
		cards[id] = load("res://src/cards/%s.tres" % id)
	_setup()
	_start_turn()


# ---------- 開局 ----------

func _setup() -> void:
	var seats: Array[Vector2i] = []
	for r in range(1, ROWS + 1):
		for lane in [0, 2]:
			seats.append(Vector2i(r, lane))
	var anomaly_pos := Vector2i([3, 5][rng.randi_range(0, 1)], [0, 2][rng.randi_range(0, 1)])
	seats.erase(anomaly_pos)
	_shuffle(seats)
	# 至少兩個一般乘客也坐單數排，單看座位排不出它。
	var positions: Array[Vector2i] = [anomaly_pos]
	for s in seats.duplicate():
		if positions.size() >= 3:
			break
		if s.x % 2 == 1:
			positions.append(s)
			seats.erase(s)
	while positions.size() < NAMES.size():
		positions.append(seats.pop_back())
	var names := NAMES.duplicate()
	_shuffle(names)
	for i in NAMES.size():
		var p := Passenger.new()
		p.id = names[i]
		p.pos = positions[i]
		p.is_anomaly = i == 0
		passengers.append(p)
	passengers.sort_custom(func(a: Passenger, b: Passenger) -> bool: return a.id < b.id)
	var anomaly := get_anomaly()
	anomaly.has_mark = true
	var normals := passengers.filter(func(p: Passenger) -> bool: return not p.is_anomaly)
	_shuffle(normals)
	normals[0].has_mark = true  # 誘餌：有印記的不一定是它
	_assign_testimony(anomaly, normals)
	deck = DECK_IDS.duplicate()
	_shuffle(deck)
	_log("末班車開出月台。車廂裡混進了一個「它」，第 %d 回合結束就到終點站。" % LAST_TURN)
	_log("老車掌的叮嚀：它說的話全是假的，其他乘客都說真話。要趕它下車，得趁車燈閃爍，在車廂一端拉開緊急門把。")


## 怪異說的都是假話；一般乘客說的都是真話。保證可以靠證詞交叉比對解出來。
func _assign_testimony(anomaly: Passenger, normals: Array) -> void:
	var pool := normals.duplicate()
	_shuffle(pool)
	var framed: Passenger = normals[rng.randi_range(0, normals.size() - 1)]
	anomaly.testimony = "「%s 就是它，我看見了。」" % framed.id
	var witness: Passenger = pool.pop_back()
	witness.testimony = "「%s 就是它，我看見了。」" % anomaly.id
	# 必須有一個不是被誣陷者本人的人替他作證。
	var clearer: Passenger = null
	for p in pool:
		if p != framed:
			clearer = p
			break
	pool.erase(clearer)
	clearer.testimony = "「%s 不是它，我們一起上車的。」" % framed.id
	var hints := HINTS.duplicate()
	_shuffle(hints)
	for p in pool:
		if not hints.is_empty() and rng.randf() < 0.7:
			p.testimony = "「%s」" % hints.pop_back()
		else:
			var others := normals.filter(func(o: Passenger) -> bool: return o != p)
			var other: Passenger = others[rng.randi_range(0, others.size() - 1)]
			p.testimony = "「%s 不是它，他一直在打瞌睡。」" % other.id


# ---------- 回合流程：PLAYER_TURN → ENEMY_ACT → TUNNEL_EVENT ----------

func _start_turn() -> void:
	ap = AP_PER_TURN
	lit.clear()
	for p in passengers:
		p.history.append(p.pos if can_see(p.pos) else NOWHERE)
	_draw_hand()
	if is_dark():
		_log("第 %d 回合：列車駛入隧道，你只看得見身邊一格。" % turn)
	elif is_flicker():
		_log("第 %d 回合：出隧道了，車燈一陣閃爍。緊急門把現在拉得動。" % turn)
	else:
		_log("第 %d 回合。" % turn)
	for line in _pending_lines:
		_log(line)
	_pending_lines.clear()


func end_turn() -> void:
	if state != State.PLAYING:
		return
	# ENEMY_ACT：灰盒階段一般時候大家都坐著不動，怪異只在隧道裡行動。
	var next := turn + 1
	if next > LAST_TURN:
		_lose("列車抵達終點站，它混在人群裡下車了。")
		return
	shown_moves.clear()
	if TUNNEL_TURNS.has(next):
		turn = next
		_tunnel_event()
	else:
		turn = next
	_start_turn()


func _tunnel_event() -> void:
	last_moves.clear()
	var anomaly := get_anomaly()
	var from := anomaly.pos
	var dest := _first_allowed(anomaly, _forward_cells(anomaly.pos, -2))
	if dest != NOWHERE:
		anomaly.pos = dest
		last_moves.append({"id": anomaly.id, "from": from, "to": dest})
	for p in passengers:
		if p.is_anomaly or rng.randf() >= NOISE_MOVE_CHANCE:
			continue
		var options := _neighbors(p.pos).filter(func(c: Vector2i) -> bool: return is_empty(c))
		if options.is_empty():
			continue
		var start := p.pos
		p.pos = options[rng.randi_range(0, options.size() - 1)]
		last_moves.append({"id": p.id, "from": start, "to": p.pos})
	for m in last_moves:
		if _chebyshev(m.from, player) <= 1 or _chebyshev(m.to, player) <= 1:
			shown_moves.append(m)
			_pending_lines.append("黑暗中，你看見 %s 從%s挪到%s。" % [m.id, cell_name(m.from), cell_name(m.to)])


func _draw_hand() -> void:
	discard.append_array(hand)
	hand.clear()
	for i in HAND_SIZE:
		if deck.is_empty():
			deck = discard.duplicate()
			discard.clear()
			_shuffle(deck)
		if deck.is_empty():
			break
		hand.append(deck.pop_back())


# ---------- 查詢 ----------

func is_dark() -> bool:
	return TUNNEL_TURNS.has(turn)


func is_flicker() -> bool:
	return TUNNEL_TURNS.has(turn - 1)


func can_see(cell: Vector2i) -> bool:
	return not is_dark() or _chebyshev(cell, player) <= 1 or lit.has(cell)


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 1 and cell.x <= ROWS and cell.y >= 0 and cell.y <= 2


func passenger_at(cell: Vector2i) -> Passenger:
	for p in passengers:
		if p.pos == cell:
			return p
	return null


func get_passenger(id: String) -> Passenger:
	for p in passengers:
		if p.id == id:
			return p
	return null


func get_anomaly() -> Passenger:
	for p in passengers:
		if p.is_anomaly:
			return p
	return null


func is_empty(cell: Vector2i) -> bool:
	return in_bounds(cell) and cell != player and passenger_at(cell) == null


## 怪異的禁忌：不進雙數排，也不踩鹽。一般乘客只要是空位就能去。
func allowed(p: Passenger, cell: Vector2i) -> bool:
	if not is_empty(cell):
		return false
	if p.is_anomaly:
		return cell.x % 2 == 1 and not salted.has(cell)
	return true


func cell_name(cell: Vector2i) -> String:
	return "第%d排%s" % [cell.x, LANE_NAMES[cell.y]]


func is_window(cell: Vector2i) -> bool:
	return cell.y != AISLE


func card(id: String) -> CardData:
	return cards[id]


func playable_ids() -> Array[String]:
	var ids: Array[String] = hand.duplicate()
	ids.append_array(FIXED_IDS)
	return ids


# ---------- 基本動作：走一步、聆聽 ----------

func move_targets() -> Array[Vector2i]:
	if state != State.PLAYING or ap < 1:
		return []
	return _neighbors(player).filter(func(c: Vector2i) -> bool: return is_empty(c))


func move_to(cell: Vector2i) -> String:
	if not move_targets().has(cell):
		return ""
	ap -= 1
	player = cell
	return "你走到%s。" % cell_name(cell)


## 回傳空字串代表可以聽；否則是聽不到的理由（給懸停預覽用）。
func listen_block_reason(p: Passenger, ignore_rain := false) -> String:
	if state != State.PLAYING:
		return "這局已經結束。"
	if not can_see(p.pos):
		return "太暗了，看不見那裡。"
	if p.heard:
		return "你已經聽過 %s 的低語。" % p.id
	if ignore_rain:
		return "" if _manhattan(p.pos, player) <= 2 else "要在兩步之內。"
	if ap < 1:
		return "行動點不夠。"
	if is_window(p.pos):
		var opposite := Vector2i(p.pos.x, 2 - p.pos.y)
		if player != opposite:
			return "窗邊雨聲太大，旁邊聽不清。坐到正對面（%s）才聽得到，或用《側耳傾聽》。" % cell_name(opposite)
		return ""
	if _chebyshev(p.pos, player) > 1:
		return "走道上的人要在你身邊一格才聽得到。"
	return ""


func listen(p: Passenger) -> String:
	if listen_block_reason(p) != "":
		return ""
	ap -= 1
	return _hear(p)


func _hear(p: Passenger) -> String:
	p.heard = true
	return "%s 低聲說：%s" % [p.id, p.testimony]


# ---------- 卡牌 ----------

## 全域限制（不看目標）。空字串代表可以出。
func card_block_reason(id: String) -> String:
	if state != State.PLAYING:
		return "這局已經結束。"
	if not playable_ids().has(id):
		return "不在手上。"
	var c := card(id)
	if ap < c.cost:
		return "行動點不夠（要 %d 點）。" % c.cost
	match id:
		"lighter":
			if player.x <= 1:
				return "你前面已經是車頭，沒有東西可照。"
		"glance":
			if not _has_tunnel_passed():
				return "還沒進過隧道。"
		"door":
			var a := get_anomaly()
			if not is_flicker():
				return "門把卡死了。只有出隧道、車燈閃爍的那一回合拉得動。"
			if not a.revealed:
				return "還沒有人被你指認出來。先用《指認》。"
			if player.x != 1 and player.x != ROWS:
				return "緊急門在車廂兩端。走到第 1 或第 %d 排。" % ROWS
			if a.pos.x != player.x:
				return "它不在你這一端（它在%s）。" % cell_name(a.pos)
	if card_targets(id).is_empty():
		return "現在沒有可以用的目標。"
	return ""


func card_targets(id: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	match id:
		"swap", "push", "beckon", "ticket", "eavesdrop", "accuse", "blind":
			for p in passengers:
				if _valid_passenger_target(id, p):
					out.append(p.pos)
		"dash":
			out = _reachable(2)
		"lighter":
			if player.x > 1:
				for lane in 3:
					out.append(Vector2i(player.x - 1, lane))
		"glance", "door":
			out.append(player)
		"salt":
			for c in _ring(player):
				if is_empty(c) and not salted.has(c):
					out.append(c)
	return out


func _valid_passenger_target(id: String, p: Passenger) -> bool:
	if not can_see(p.pos):
		return false
	var d := _manhattan(p.pos, player)
	match id:
		"swap":
			return d == 1
		"push":
			return d == 1 and is_empty(p.pos + (p.pos - player))
		"beckon":
			return d >= 2 and d <= 3 and _step_toward_player(p) != NOWHERE
		"ticket":
			return _chebyshev(p.pos, player) <= 1 and p.mark_seen == -1
		"eavesdrop":
			return listen_block_reason(p, true) == ""
		"accuse":
			return d <= 2 and not p.revealed and not p.wronged
		"blind":
			return is_window(p.pos) and absi(p.pos.x - player.x) <= 1 and _nearest_cell(p, false) != NOWHERE
	return false


## 懸停預覽：只說「一般乘客」會怎樣，不洩漏誰是它。
func preview(id: String, cell: Vector2i) -> Dictionary:
	var text := ""
	var arrows: Array = []
	var p := passenger_at(cell)
	match id:
		"swap":
			text = "你和 %s 交換：你到%s，%s 到%s。" % [p.id, cell_name(cell), p.id, cell_name(player)]
			arrows = [[cell, player], [player, cell]]
		"push":
			var dest := cell + (cell - player)
			text = "%s 會被推到%s。" % [p.id, cell_name(dest)]
			arrows = [[cell, dest]]
		"blind":
			var dest := _nearest_cell(p, false)
			text = "一般乘客會躲到最近的空位：%s。" % cell_name(dest)
			arrows = [[cell, dest]]
		"beckon":
			var dest := _step_toward_player(p)
			text = "%s 會往你靠近一格，到%s。" % [p.id, cell_name(dest)]
			arrows = [[cell, dest]]
		"dash":
			text = "免費走到%s。" % cell_name(cell)
			arrows = [[player, cell]]
		"lighter":
			text = "照亮第 %d 排三格，看清那裡每個人的反應。" % (player.x - 1)
		"ticket":
			text = "看 %s 的後頸。注意：有印記的不只它一個。" % p.id
		"eavesdrop":
			text = "不管雨聲，聽清 %s 的低語。" % p.id
		"glance":
			text = "畫出上一次隧道裡每個人的移動。"
		"salt":
			text = "在%s撒鹽。它之後走不進這格（隧道裡的移動也會被擋住）。" % cell_name(cell)
		"accuse":
			text = "指認 %s。錯了證詞信用 -1（剩 %d），歸零就輸。" % [p.id, credibility]
		"door":
			text = "把它推出車外。"
	return {"text": text, "arrows": arrows}


func play(id: String, cell: Vector2i) -> String:
	if card_block_reason(id) != "" or not card_targets(id).has(cell):
		return ""
	var c := card(id)
	ap -= c.cost
	if not c.fixed:
		hand.erase(id)
		discard.append(id)
	var p := passenger_at(cell)
	var msg := ""
	match id:
		"swap":
			if not _swap_allowed(p, player):
				msg = "%s 抓緊扶手，怎樣都不肯換到%s。" % [p.id, cell_name(player)]
				_react(p, "第%d回合：不肯換到%s" % [turn, cell_name(player)])
			else:
				p.pos = player
				player = cell
				msg = "你和 %s 換了位子。" % p.id
		"push":
			var dest := cell + (cell - player)
			if allowed(p, dest):
				p.pos = dest
				msg = "%s 被你擠到%s。" % [p.id, cell_name(dest)]
			else:
				msg = "%s 像釘在地上，推不動。" % p.id
				_react(p, "第%d回合：推不到%s" % [turn, cell_name(dest)])
		"blind":
			var dest := _nearest_cell(p, true)
			if dest == NOWHERE:
				msg = "%s 縮在陰影裡，無處可去。" % p.id
				_react(p, "第%d回合：遮陽簾下沒動" % turn)
			else:
				var normal_dest := _nearest_cell(p, false)
				p.pos = dest
				msg = "%s 起身換到%s。" % [p.id, cell_name(dest)]
				if dest != normal_dest:
					_react(p, "第%d回合：繞過近的空位，躲到%s" % [turn, cell_name(dest)])
		"beckon":
			var dest := _step_toward_player(p)
			if allowed(p, dest):
				p.pos = dest
				msg = "%s 往你這邊挪到%s。" % [p.id, cell_name(dest)]
			else:
				msg = "%s 抬頭看了你一眼，沒有動。" % p.id
				_react(p, "第%d回合：叫它也不過來（%s）" % [turn, cell_name(dest)])
		"dash":
			player = cell
			msg = "你快步走到%s。" % cell_name(cell)
		"lighter":
			msg = _light_row(player.x - 1)
		"ticket":
			p.mark_seen = 1 if p.has_mark else 0
			msg = "%s 彎腰撿票：後頸%s。" % [p.id, "有一塊黑色印記" if p.has_mark else "什麼都沒有"]
		"eavesdrop":
			msg = _hear(p)
		"glance":
			shown_moves = last_moves.duplicate()
			if last_moves.is_empty():
				msg = "上次隧道裡沒有人移動。"
			else:
				var parts: Array[String] = []
				for m in last_moves:
					parts.append("%s：%s→%s" % [m.id, cell_name(m.from), cell_name(m.to)])
					_react(get_passenger(m.id), "隧道中：%s→%s" % [cell_name(m.from), cell_name(m.to)])
				msg = "你回想隧道裡的動靜。" + "、".join(parts)
		"salt":
			salted[cell] = true
			msg = "你在%s撒了一把鹽。" % cell_name(cell)
		"accuse":
			if p.is_anomaly:
				p.revealed = true
				p.tag = 1
				msg = "「就是你。」%s 的臉在燈下扭曲了一瞬。它藏不住了。趁車燈閃爍，把它逼到車廂一端，拉開緊急門把。" % p.id
			else:
				p.wronged = true
				p.tag = 2
				credibility -= 1
				msg = "%s 一臉錯愕。你認錯人了，證詞信用剩 %d。" % [p.id, credibility]
				if credibility <= 0:
					_lose("你連續冤枉了好人，再也沒有人相信你的證詞。")
		"door":
			var a := get_anomaly()
			state = State.WON
			end_reason = "車燈閃爍的一瞬間，你拉開緊急門把，把 %s 推進雨夜裡。" % a.id
			msg = end_reason
	if msg != "":
		_log(msg)
	return msg


## 借過時，它要換到的格子是玩家正站著的地方，所以不能用 is_empty 判斷，只看禁忌。
func _swap_allowed(p: Passenger, cell: Vector2i) -> bool:
	if not p.is_anomaly:
		return true
	return cell.x % 2 == 1 and not salted.has(cell)


func _light_row(row: int) -> String:
	var parts: Array[String] = []
	for lane in 3:
		var c := Vector2i(row, lane)
		lit[c] = true
	for lane in 3:
		var p := passenger_at(Vector2i(row, lane))
		if p == null:
			continue
		if p.is_anomaly:
			var dest := _first_allowed(p, _forward_cells(p.pos, 2))
			if dest != NOWHERE:
				p.pos = dest
				parts.append("%s 猛地往車尾縮到%s" % [p.id, cell_name(dest)])
				_react(p, "第%d回合：火光下往車尾縮到%s" % [turn, cell_name(dest)])
			else:
				parts.append("%s 別過臉，用手擋住光" % p.id)
				_react(p, "第%d回合：火光下別過臉" % turn)
		else:
			parts.append("%s 瞇起眼睛" % p.id)
			_react(p, "第%d回合：火光下瞇眼" % turn)
	if parts.is_empty():
		return "火光照亮第 %d 排，那裡沒有人。" % row
	return "火光照亮第 %d 排：%s。" % [row, "、".join(parts)]


func toggle_tag(p: Passenger) -> void:
	p.tag = (p.tag + 1) % 3


# ---------- 內部工具 ----------

func _lose(reason: String) -> void:
	state = State.LOST
	end_reason = reason
	_log(reason)


func _react(p: Passenger, note: String) -> void:
	if not p.reactions.has(note):
		p.reactions.append(note)


func _log(line: String) -> void:
	log_lines.append(line)


func _has_tunnel_passed() -> bool:
	for t in TUNNEL_TURNS:
		if t <= turn:
			return true
	return false


## 同列優先，再依離原列遠近：往前／往後 delta 排的候選格。
func _forward_cells(from: Vector2i, delta: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var row := from.x + delta
	if row < 1 or row > ROWS:
		return out
	var lanes := [from.y, 1, 0, 2]
	for lane in lanes:
		var c := Vector2i(row, lane)
		if not out.has(c):
			out.append(c)
	return out


func _first_allowed(p: Passenger, cells: Array[Vector2i]) -> Vector2i:
	for c in cells:
		if allowed(p, c):
			return c
	return NOWHERE


## 最近的空位（曼哈頓距離，同距離取排小、列小）。obey_rules 為 true 時套用怪異的禁忌。
func _nearest_cell(p: Passenger, obey_rules: bool) -> Vector2i:
	var best := NOWHERE
	var best_d := 999
	for r in range(1, ROWS + 1):
		for lane in 3:
			var c := Vector2i(r, lane)
			if c == p.pos:
				continue
			var ok := allowed(p, c) if obey_rules else is_empty(c)
			if not ok:
				continue
			var d := _manhattan(c, p.pos)
			if d < best_d:
				best = c
				best_d = d
	return best


func _step_toward_player(p: Passenger) -> Vector2i:
	var best := NOWHERE
	var best_d := _manhattan(p.pos, player)
	for c in _neighbors(p.pos):
		if not is_empty(c):
			continue
		var d := _manhattan(c, player)
		if d < best_d:
			best = c
			best_d = d
	return best


func _reachable(steps: int) -> Array[Vector2i]:
	var seen := {player: 0}
	var frontier: Array[Vector2i] = [player]
	var out: Array[Vector2i] = []
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_front()
		if seen[c] >= steps:
			continue
		for n in _neighbors(c):
			if seen.has(n) or not is_empty(n):
				continue
			seen[n] = seen[c] + 1
			out.append(n)
			frontier.append(n)
	return out


func _neighbors(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		if in_bounds(c + d):
			out.append(c + d)
	return out


func _ring(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var n := c + Vector2i(dx, dy)
			if n != c and in_bounds(n):
				out.append(n)
	return out


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


static func _chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))
