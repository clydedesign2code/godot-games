extends SceneTree

## 介面冒煙測試（無視窗）：載入主畫面，模擬點牌、懸停、點格子、結束回合到終局。
##   godot --headless --path games/last-train-testimony -s res://tests/ui_smoke.gd

var checks := 0
var failures: Array[String] = []


func ok(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures.append(label)


func _initialize() -> void:
	var main: Control = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var car: TrainCar = main.car
	ok(car != null and car.turn == 1, "主畫面建立一局")
	ok(main.card_row.get_child_count() == 4 + 2 + 2, "四張手牌、兩張常駐、間隔與結束鈕")
	ok(main.notes_label.text.contains("觀察筆記"), "觀察筆記有內容")
	# 懸停每一格不出錯
	for r in range(1, 8):
		for lane in 3:
			main._on_cell_hovered(Vector2i(r, lane))
	main._on_cell_hovered(Vector2i(-1, -1))
	# 每張牌都試選一次並懸停所有目標
	for id in car.playable_ids():
		main._show_card_info(id)
		if car.card_block_reason(id) == "" and not main.INSTANT_CARDS.has(id):
			main.select_card(id)
			ok(main.selected == id, "選牌 %s" % id)
			for c in car.card_targets(id):
				main._on_cell_hovered(c)
			main._on_cell_clicked(Vector2i(1, 1), MOUSE_BUTTON_RIGHT)
	# 走一步
	var moves := car.move_targets()
	if not moves.is_empty():
		main._on_cell_clicked(moves[0], MOUSE_BUTTON_LEFT)
		ok(car.player == moves[0] and car.ap == 2, "左鍵空格走一步")
	# 右鍵標記
	var p: TrainCar.Passenger = car.passengers[0]
	if car.can_see(p.pos):
		main._on_cell_clicked(p.pos, MOUSE_BUTTON_RIGHT)
		ok(p.tag == 1, "右鍵標記可疑")
	main._show_end_turn_info()
	for i in TrainCar.LAST_TURN:
		main.end_turn()
		await process_frame
		for r in range(1, 8):
			main._on_cell_hovered(Vector2i(r, 1))
	ok(car.state == TrainCar.State.LOST and main.end_panel.visible, "抵達終點顯示結算")
	if failures.is_empty():
		print("PASS last-train ui (%d checks)" % checks)
		quit(0)
	else:
		for f in failures:
			print("  FAIL ", f)
		print("FAILED last-train ui")
		quit(1)
