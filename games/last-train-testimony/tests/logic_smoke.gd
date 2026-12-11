extends SceneTree

## 規則冒煙測試（無視窗）：
##   godot --headless --path games/last-train-testimony -s res://tests/logic_smoke.gd
## 全部通過時印出 "PASS last-train logic"，失敗回傳 1。

var checks := 0
var failures: Array[String] = []


func _init() -> void:
	_test_setup_invariants()
	_test_determinism()
	_test_rain_and_listen()
	_test_tunnel_rule()
	_test_darkness()
	_test_refusal_clue()
	_test_lighter_recoil()
	_test_salt_blocks_tunnel()
	_test_win_path()
	_test_door_blocked_reasons()
	_test_wrong_accusations_lose()
	_test_terminal_lose()
	_test_testimony_solvable()
	_test_random_bots()
	if failures.is_empty():
		print("PASS last-train logic (%d checks)" % checks)
		quit(0)
	else:
		for f in failures:
			print("  FAIL ", f)
		print("FAILED last-train logic: %d of %d" % [failures.size(), checks])
		quit(1)


func ok(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures.append(label)


func _clear_board(car: TrainCar) -> void:
	# 把所有乘客搬到車廂外，讓測試自己擺位置。
	var i := 0
	for p in car.passengers:
		p.pos = Vector2i(100 + i, 100)
		i += 1


func _normal(car: TrainCar) -> TrainCar.Passenger:
	for p in car.passengers:
		if not p.is_anomaly:
			return p
	return null


func _test_setup_invariants() -> void:
	for s in 300:
		var car := TrainCar.new(s)
		var cells := {}
		var marks := 0
		for p in car.passengers:
			cells[p.pos] = true
			marks += int(p.has_mark)
			ok(car.in_bounds(p.pos) and p.pos != car.player, "seed %d: %s 位置合法" % [s, p.id])
		ok(cells.size() == 6, "seed %d: 六人不重疊" % s)
		ok(marks == 2, "seed %d: 恰好兩個有印記（它與誘餌）" % s)
		var a := car.get_anomaly()
		ok(a.pos.x % 2 == 1 and (a.pos.x == 3 or a.pos.x == 5), "seed %d: 它開局坐第 3 或第 5 排" % s)
		var odd_normals := car.passengers.filter(func(p) -> bool: return not p.is_anomaly and p.pos.x % 2 == 1)
		ok(odd_normals.size() >= 2, "seed %d: 至少兩個一般乘客也坐單數排" % s)
		ok(car.hand.size() == TrainCar.HAND_SIZE, "seed %d: 起手四張" % s)
		ok(car.ap == TrainCar.AP_PER_TURN, "seed %d: 三點行動力" % s)


func _test_determinism() -> void:
	var a := TrainCar.new(42)
	var b := TrainCar.new(42)
	ok(a.get_anomaly().id == b.get_anomaly().id and a.get_anomaly().pos == b.get_anomaly().pos, "同種子同一局")
	ok(a.hand == b.hand, "同種子同手牌")


func _test_rain_and_listen() -> void:
	var car := TrainCar.new(1)
	_clear_board(car)
	var p := _normal(car)
	p.pos = Vector2i(4, 0)
	car.player = Vector2i(4, 1)
	ok(car.listen_block_reason(p).contains("雨聲"), "鄰格聽不到窗邊低語")
	ok(car.listen(p) == "" and car.ap == 3, "聽不到時不扣行動點")
	car.player = Vector2i(4, 2)
	ok(car.listen_block_reason(p) == "", "坐正對面聽得到")
	ok(car.listen(p) != "" and p.heard and car.ap == 2, "聆聽花 1 點並記下")
	var q := car.passengers[1] if car.passengers[0] == p else car.passengers[0]
	q.pos = Vector2i(3, 1)
	car.player = Vector2i(4, 0)
	ok(car.listen_block_reason(q) == "", "走道上的人在身邊一格聽得到")
	q.pos = Vector2i(2, 1)
	ok(car.listen_block_reason(q) != "", "走道上的人太遠聽不到")
	q.heard = false
	q.pos = Vector2i(5, 2)
	car.player = Vector2i(4, 1)
	ok(car.listen_block_reason(q, true) == "", "側耳傾聽無視雨聲")


func _test_tunnel_rule() -> void:
	for s in 50:
		var car := TrainCar.new(s)
		_clear_board(car)
		var a := car.get_anomaly()
		a.pos = Vector2i(5, 2)
		car.player = Vector2i(7, 1)
		car.end_turn()  # 第 1 → 2 回合，進隧道
		ok(car.turn == 2 and car.is_dark(), "seed %d: 第 2 回合在隧道裡" % s)
		ok(a.pos == Vector2i(3, 2), "seed %d: 它往車頭挪兩排、同側優先（實際 %s）" % [s, a.pos])
		car.end_turn()
		ok(car.is_flicker() and not car.is_dark(), "seed %d: 第 3 回合車燈閃爍" % s)
		ok(a.pos == Vector2i(3, 2), "seed %d: 不在隧道就不動" % s)
		car.end_turn()
		ok(a.pos == Vector2i(1, 2), "seed %d: 第二次隧道到第 1 排" % s)
	# 同側被擋住時改走道
	var car2 := TrainCar.new(3)
	_clear_board(car2)
	var a2 := car2.get_anomaly()
	var n := _normal(car2)
	a2.pos = Vector2i(5, 0)
	n.pos = Vector2i(3, 0)
	car2.end_turn()
	ok(a2.pos == Vector2i(3, 1) or n.pos != Vector2i(3, 0), "同側被擋就換到走道")


func _test_darkness() -> void:
	var car := TrainCar.new(5)
	car.end_turn()
	ok(car.is_dark(), "第 2 回合黑暗")
	ok(not car.can_see(car.player + Vector2i(-3, 0)), "隧道裡三排外看不見")
	ok(car.can_see(car.player + Vector2i(-1, 0)), "隧道裡身邊一格看得見")


func _test_refusal_clue() -> void:
	var car := TrainCar.new(8)
	_clear_board(car)
	var a := car.get_anomaly()
	a.pos = Vector2i(3, 0)
	car.player = Vector2i(3, 1)
	# 推擠：往左窗外推出界不行，改用借過：它要換到玩家所在的第 3 排 → 單數排，可以
	car.hand = ["swap", "push"] as Array[String]
	car.player = Vector2i(4, 0)
	var msg := car.play("swap", a.pos)
	ok(msg.contains("不肯"), "它拒絕借過到雙數排")
	ok(a.pos == Vector2i(3, 0) and car.player == Vector2i(4, 0), "拒絕時兩人都沒動")
	ok(a.reactions.size() == 1, "拒絕寫進觀察筆記")
	ok(car.ap == 2, "拒絕仍花掉行動點（試探的代價）")
	var n := _normal(car)
	n.pos = Vector2i(5, 0)
	car.hand = ["swap"] as Array[String]
	ok(car.play("swap", n.pos).contains("換了位子") and n.pos == Vector2i(4, 0), "一般乘客願意換到雙數排")


func _test_lighter_recoil() -> void:
	var car := TrainCar.new(9)
	_clear_board(car)
	var a := car.get_anomaly()
	var n := _normal(car)
	a.pos = Vector2i(3, 0)
	n.pos = Vector2i(3, 2)
	car.player = Vector2i(4, 1)
	car.hand = ["lighter"] as Array[String]
	var msg := car.play("lighter", Vector2i(3, 1))
	ok(a.pos == Vector2i(5, 0), "火光下它往車尾縮兩排（實際 %s）" % a.pos)
	ok(n.pos == Vector2i(3, 2), "一般乘客只會瞇眼")
	ok(msg.contains("瞇起眼睛") and msg.contains("縮"), "訊息區分兩種反應")


func _test_salt_blocks_tunnel() -> void:
	var car := TrainCar.new(11)
	_clear_board(car)
	var a := car.get_anomaly()
	a.pos = Vector2i(5, 1)
	car.player = Vector2i(4, 2)
	car.salted = {Vector2i(3, 1): true, Vector2i(3, 0): true, Vector2i(3, 2): true}
	car.end_turn()
	ok(a.pos == Vector2i(5, 1), "第 3 排全撒鹽時它過不去")


func _test_win_path() -> void:
	var car := TrainCar.new(12)
	_clear_board(car)
	var a := car.get_anomaly()
	a.pos = Vector2i(3, 0)
	car.player = Vector2i(1, 1)
	car.end_turn()  # 進隧道，它到第 1 排左窗
	ok(a.pos == Vector2i(1, 0), "它被隧道帶到車頭")
	car.player = Vector2i(2, 1)
	ok(car.card_block_reason("door").contains("閃爍"), "隧道裡門把拉不動")
	ok(car.play("accuse", a.pos) != "" and a.revealed, "指認正確")
	car.end_turn()  # 第 3 回合閃爍
	ok(car.card_block_reason("door").contains("第 1 或第"), "要站到車廂一端")
	car.player = Vector2i(1, 1)
	ok(car.card_block_reason("door") == "", "條件齊全可以拉門把")
	car.play("door", car.player)
	ok(car.state == TrainCar.State.WON, "驅逐成功")


func _test_door_blocked_reasons() -> void:
	var car := TrainCar.new(13)
	car.end_turn()
	car.end_turn()
	ok(car.is_flicker(), "第 3 回合閃爍")
	ok(car.card_block_reason("door").contains("指認"), "沒指認前門把無效")


func _test_wrong_accusations_lose() -> void:
	var car := TrainCar.new(14)
	_clear_board(car)
	car.player = Vector2i(4, 1)
	var wrong: Array = car.passengers.filter(func(p) -> bool: return not p.is_anomaly)
	wrong[0].pos = Vector2i(3, 1)
	wrong[1].pos = Vector2i(5, 1)
	car.play("accuse", wrong[0].pos)
	ok(car.credibility == 1 and car.state == TrainCar.State.PLAYING, "第一次認錯只扣信用")
	car.play("accuse", wrong[1].pos)
	ok(car.state == TrainCar.State.LOST, "信用歸零就輸")


func _test_terminal_lose() -> void:
	var car := TrainCar.new(15)
	for i in TrainCar.LAST_TURN:
		car.end_turn()
	ok(car.state == TrainCar.State.LOST and car.end_reason.contains("終點站"), "第 6 回合結束抵達終點")


## 只靠證詞（它說謊、其他人說真話），所有證詞都聽到時必能唯一解出它。
func _test_testimony_solvable() -> void:
	var accuse_re := RegEx.create_from_string("「(\\w) 就是它")
	var clear_re := RegEx.create_from_string("「(\\w) 不是它")
	for s in 500:
		var car := TrainCar.new(s)
		var candidates: Array[String] = []
		for x in car.passengers:
			var consistent := true
			for speaker in car.passengers:
				var truth := true
				var m := accuse_re.search(speaker.testimony)
				if m:
					truth = m.get_string(1) == x.id
				m = clear_re.search(speaker.testimony)
				if m:
					truth = m.get_string(1) != x.id
				if truth == (speaker == x):
					consistent = false
					break
			if consistent:
				candidates.append(x.id)
		ok(candidates.size() == 1 and candidates[0] == car.get_anomaly().id, "seed %d: 證詞唯一解（候選 %s）" % [s, candidates])


## 亂玩 300 局：不應出現腳本錯誤，它永遠不在雙數排、不踩鹽，格子不重疊。
func _test_random_bots() -> void:
	var finished := 0
	for s in 300:
		var car := TrainCar.new(s)
		var bot := RandomNumberGenerator.new()
		bot.seed = s * 7 + 1
		var guard := 0
		while car.state == TrainCar.State.PLAYING and guard < 200:
			guard += 1
			var options: Array = []
			for c in car.move_targets():
				options.append(["move", c])
			for p in car.passengers:
				if car.listen_block_reason(p) == "":
					options.append(["listen", p])
			for id in car.playable_ids():
				if id == "accuse" and bot.randf() < 0.8:
					continue
				if car.card_block_reason(id) == "":
					for c in car.card_targets(id):
						car.preview(id, c)
						options.append(["card", id, c])
			if options.is_empty() or bot.randf() < 0.2:
				car.end_turn()
			else:
				var o: Array = options[bot.randi_range(0, options.size() - 1)]
				match o[0]:
					"move":
						car.move_to(o[1])
					"listen":
						car.listen(o[1])
					"card":
						car.play(o[1], o[2])
			var a := car.get_anomaly()
			ok(a.pos.x % 2 == 1, "bot seed %d: 它在單數排" % s)
			ok(not car.salted.has(a.pos), "bot seed %d: 它不在鹽上" % s)
			var cells := {car.player: true}
			for p in car.passengers:
				cells[p.pos] = true
			ok(cells.size() == 7, "bot seed %d: 不重疊" % s)
			ok(car.ap >= 0, "bot seed %d: 行動點不為負" % s)
		finished += int(car.state != TrainCar.State.PLAYING)
	ok(finished == 300, "每局都會結束（%d/300）" % finished)
