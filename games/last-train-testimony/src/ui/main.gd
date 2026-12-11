extends Control

## 灰盒主畫面：狀態列、車廂、懸停預覽、觀察筆記、手牌。
## 介面全部用程式建立，方便灰盒階段快速改版面。

const BoardView := preload("res://src/ui/board_view.gd")
const NOWHERE := Vector2i(-1, -1)
## 點了就直接生效、不用再選格子的牌。
const INSTANT_CARDS: Array[String] = ["lighter", "glance", "door"]
const CATEGORY_COLORS: Array[Color] = [Color("#3d5a73"), Color("#6b5a2e"), Color("#6e3434")]

var car: TrainCar
var board: Control
var status_label: Label
var preview_label: RichTextLabel
var notes_label: RichTextLabel
var log_label: RichTextLabel
var card_row: HBoxContainer
var end_turn_button: Button
var end_panel: PanelContainer
var end_label: Label
var selected := ""
var hover_cell := NOWHERE


func _ready() -> void:
	var seed_env := OS.get_environment("LTT_SEED")
	car = TrainCar.new(int(seed_env) if seed_env.is_valid_int() else -1)
	theme = _make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_refresh()


func _make_theme() -> Theme:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang TC", "Microsoft JhengHei", "Noto Sans CJK TC", "sans-serif"])
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 14
	return t


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#14161b")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	status_label = Label.new()
	status_label.position = Vector2(16, 8)
	status_label.size = Vector2(928, 24)
	status_label.add_theme_font_size_override("font_size", 16)
	add_child(status_label)

	board = BoardView.new()
	board.car = car
	board.position = Vector2(16, 40)
	board.cell_hovered.connect(_on_cell_hovered)
	board.cell_clicked.connect(_on_cell_clicked)
	add_child(board)

	log_label = _rich(Vector2(16, 294), Vector2(484, 100))
	log_label.scroll_following = true
	preview_label = _rich(Vector2(516, 40), Vector2(428, 104))
	notes_label = _rich(Vector2(516, 152), Vector2(428, 242))

	card_row = HBoxContainer.new()
	card_row.position = Vector2(16, 404)
	card_row.size = Vector2(928, 94)
	card_row.add_theme_constant_override("separation", 6)
	add_child(card_row)

	var help := Label.new()
	help.position = Vector2(16, 508)
	help.size = Vector2(928, 24)
	help.add_theme_font_size_override("font_size", 12)
	help.modulate = Color("#8c93a0")
	help.text = "左鍵：走一格／聆聽（各 1 點）　右鍵乘客：標記 可疑→排除→清除　右鍵空格：取消選牌　Esc：系統選單"
	add_child(help)

	end_panel = PanelContainer.new()
	end_panel.position = Vector2(230, 170)
	end_panel.size = Vector2(500, 180)
	end_panel.visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	end_panel.add_child(box)
	end_label = Label.new()
	end_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	end_label.custom_minimum_size = Vector2(470, 100)
	end_label.add_theme_font_size_override("font_size", 17)
	box.add_child(end_label)
	var again := Button.new()
	again.text = "再搭一班（新的一局）"
	again.pressed.connect(func() -> void: get_tree().reload_current_scene())
	box.add_child(again)
	add_child(end_panel)


func _rich(pos: Vector2, sz: Vector2) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.position = pos
	r.size = sz
	r.scroll_following = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1d2027")
	sb.set_content_margin_all(8)
	r.add_theme_stylebox_override("normal", sb)
	add_child(r)
	return r


# ---------- 互動 ----------

func select_card(id: String) -> void:
	if selected == id or car.card_block_reason(id) != "":
		selected = ""
	elif INSTANT_CARDS.has(id):
		_play(id, car.card_targets(id)[0])
		return
	else:
		selected = id
	_refresh()


func _on_cell_hovered(cell: Vector2i) -> void:
	hover_cell = cell
	_update_preview()


func _on_cell_clicked(cell: Vector2i, button: int) -> void:
	if car.state != TrainCar.State.PLAYING:
		return
	var p := car.passenger_at(cell)
	var visible_p := p != null and car.can_see(cell)
	if button == MOUSE_BUTTON_RIGHT:
		if visible_p:
			car.toggle_tag(p)
		else:
			selected = ""
		_refresh()
		return
	if button != MOUSE_BUTTON_LEFT:
		return
	if selected != "":
		if car.card_targets(selected).has(cell):
			_play(selected, cell)
		else:
			_say("《%s》不能用在%s。" % [car.card(selected).title, car.cell_name(cell)])
		return
	if visible_p:
		var reason := car.listen_block_reason(p)
		_say(reason if reason != "" else car.listen(p))
		_refresh(reason == "")
	elif car.move_targets().has(cell):
		car.move_to(cell)
		_refresh()


func _play(id: String, cell: Vector2i) -> void:
	car.play(id, cell)
	selected = ""
	_refresh()


func _say(line: String) -> void:
	if line != "":
		car.log_lines.append(line)
	_refresh(false)


func end_turn() -> void:
	selected = ""
	car.end_turn()
	_refresh()


# ---------- 畫面更新 ----------

func _refresh(_unused := true) -> void:
	var phase := "隧道中：視野只剩身邊一格" if car.is_dark() else ("車燈閃爍：緊急門把拉得動" if car.is_flicker() else "雨夜行駛中")
	var next_tunnel := ""
	for t in TrainCar.TUNNEL_TURNS:
		if t > car.turn:
			next_tunnel = "　下一個隧道：第 %d 回合" % t
			break
	status_label.text = "第 %d／%d 回合　%s　行動點 %s　證詞信用 %s%s" % [
		car.turn, TrainCar.LAST_TURN, phase,
		"●".repeat(car.ap) + "○".repeat(maxi(0, TrainCar.AP_PER_TURN - car.ap)),
		"◆".repeat(car.credibility) + "◇".repeat(maxi(0, TrainCar.START_CREDIBILITY - car.credibility)),
		next_tunnel]
	_build_cards()
	board.targets = car.card_targets(selected) if selected != "" else ([] as Array[Vector2i])
	board.move_cells = car.move_targets() if selected == "" else ([] as Array[Vector2i])
	_update_notes()
	var tail := car.log_lines.slice(maxi(0, car.log_lines.size() - 12))
	log_label.text = "\n".join(tail)
	log_label.scroll_to_line(log_label.get_line_count() - 1)
	_update_preview()
	if car.state != TrainCar.State.PLAYING:
		var a := car.get_anomaly()
		a.revealed = true
		end_label.text = ("【驅逐成功】\n" if car.state == TrainCar.State.WON else "【失敗】\n") + car.end_reason + "\n\n它是 %s。（本局種子 %d）" % [a.id, car.run_seed]
		end_panel.visible = true


func _build_cards() -> void:
	for c in card_row.get_children():
		c.queue_free()
	for id in car.playable_ids():
		var data := car.card(id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(124, 94)
		b.toggle_mode = true
		b.button_pressed = id == selected
		b.clip_text = true
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.text = "%s\n%d 點%s" % [data.title, data.cost, "　常駐" if data.fixed else ""]
		var reason := car.card_block_reason(id)
		b.disabled = reason != ""
		var sb := StyleBoxFlat.new()
		sb.bg_color = CATEGORY_COLORS[data.category]
		sb.set_corner_radius_all(4)
		b.add_theme_stylebox_override("normal", sb)
		var sb_sel := sb.duplicate()
		sb_sel.border_color = Color("#7ee0a1")
		sb_sel.set_border_width_all(3)
		b.add_theme_stylebox_override("pressed", sb_sel)
		b.add_theme_stylebox_override("hover_pressed", sb_sel)
		var sb_off := sb.duplicate()
		sb_off.bg_color = sb.bg_color.darkened(0.55)
		b.add_theme_stylebox_override("disabled", sb_off)
		b.pressed.connect(select_card.bind(id))
		b.mouse_entered.connect(_show_card_info.bind(id))
		b.mouse_exited.connect(_update_preview)
		card_row.add_child(b)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_row.add_child(spacer)
	end_turn_button = Button.new()
	end_turn_button.custom_minimum_size = Vector2(110, 94)
	end_turn_button.text = "結束回合"
	end_turn_button.disabled = car.state != TrainCar.State.PLAYING
	end_turn_button.pressed.connect(end_turn)
	end_turn_button.mouse_entered.connect(_show_end_turn_info)
	end_turn_button.mouse_exited.connect(_update_preview)
	card_row.add_child(end_turn_button)


func _show_card_info(id: String) -> void:
	var data := car.card(id)
	var categories := ["位移與視角", "干擾與試探", "推論與封印"]
	var text := "[b]《%s》[/b] %d 點・%s\n%s" % [data.title, data.cost, categories[data.category], data.description]
	var reason := car.card_block_reason(id)
	if reason != "":
		text += "\n[color=#e0806a]現在不能用：%s[/color]" % reason
	elif INSTANT_CARDS.has(id):
		text += "\n[color=#7ee0a1]點一下直接使用。[/color]"
		var targets := car.card_targets(id)
		board.targets = targets
		board.arrows = car.preview(id, targets[0]).arrows
		text += "\n" + car.preview(id, targets[0]).text
	else:
		text += "\n[color=#7ee0a1]點牌後，在綠框格子上點目標。[/color]"
	preview_label.text = text


func _show_end_turn_info() -> void:
	var next := car.turn + 1
	var text := "[b]結束回合[/b]\n沒用完的手牌會棄掉，下回合重抽 4 張。"
	if next > TrainCar.LAST_TURN:
		text += "\n[color=#e0806a]這是最後一回合：結束就抵達終點站。[/color]"
	elif TrainCar.TUNNEL_TURNS.has(next):
		text += "\n[color=#e0806a]下回合進隧道：燈會全滅，它會在黑暗中移動。[/color]"
	elif TrainCar.TUNNEL_TURNS.has(car.turn):
		text += "\n下回合出隧道，車燈會閃爍。"
	preview_label.text = text


func _update_preview() -> void:
	if car == null:
		return
	board.arrows = []
	board.targets = car.card_targets(selected) if selected != "" else ([] as Array[Vector2i])
	var cell := hover_cell
	var lines: Array[String] = []
	if selected != "":
		var data := car.card(selected)
		lines.append("[b]已選《%s》[/b]　右鍵空格或再點一次牌可取消。" % data.title)
		if cell != NOWHERE and car.card_targets(selected).has(cell):
			var pv := car.preview(selected, cell)
			lines.append(pv.text)
			board.arrows = pv.arrows
		elif cell != NOWHERE:
			lines.append("[color=#8c93a0]%s 不是可用目標。[/color]" % car.cell_name(cell))
		else:
			lines.append(data.description)
	elif cell == NOWHERE:
		lines.append("把滑鼠移到格子或卡牌上，看會發生什麼。")
	elif not car.can_see(cell):
		lines.append("一片漆黑，看不見%s。" % car.cell_name(cell))
	else:
		var p := car.passenger_at(cell)
		lines.append("[b]%s[/b]%s" % [car.cell_name(cell), "（窗邊，雨聲很大）" if car.is_window(cell) else "（走道）"])
		if car.salted.has(cell):
			lines.append("地上撒了鹽。")
		if p != null:
			var reason := car.listen_block_reason(p)
			if reason == "":
				lines.append("左鍵：聽 %s 的低語（1 點）。" % p.id)
			else:
				lines.append("[color=#8c93a0]%s[/color]" % reason)
			lines.append("右鍵：標記 %s 為可疑／排除。" % p.id)
		elif car.move_targets().has(cell):
			lines.append("左鍵：走過去（1 點）。")
			board.arrows = [[car.player, cell]]
		elif cell == car.player:
			lines.append("你站在這裡。")
	preview_label.text = "\n".join(lines)


func _short(cell: Vector2i) -> String:
	if cell == NOWHERE:
		return "?"
	return "%d%s" % [cell.x, ["左", "走", "右"][cell.y]]


func _update_notes() -> void:
	var out: Array[String] = ["[b]觀察筆記[/b]　（軌跡：回合→位置，?＝當時看不見）"]
	for p in car.passengers:
		var tag := ""
		match p.tag:
			1:
				tag = " [color=#f29b38]可疑[/color]"
			2:
				tag = " [color=#8c93a0]排除[/color]"
		if p.revealed:
			tag = " [color=#e0524a]被看穿[/color]"
		if p.wronged:
			tag += " [color=#8c93a0]（冤枉過）[/color]"
		var now := _short(p.pos) if car.can_see(p.pos) else "?"
		var track: Array[String] = []
		for i in p.history.size():
			track.append("%d:%s" % [i + 1, _short(p.history[i])])
		var neck := "?" if p.mark_seen == -1 else ("有印記" if p.mark_seen == 1 else "沒有")
		out.append("[b]%s[/b]%s　現在 %s　後頸 %s" % [p.id, tag, now, neck])
		out.append("　證詞：%s" % (p.testimony if p.heard else "[color=#8c93a0]（還沒聽清）[/color]"))
		out.append("　軌跡：%s" % " ".join(track))
		if not p.reactions.is_empty():
			out.append("　反應：%s" % "；".join(p.reactions))
	notes_label.text = "\n".join(out)
