extends VBoxContainer
## Reusable in-game editor. The host supplies the fields and three callbacks:
## location() => {x, z, yaw}, base_values() => Dictionary, go_to(shot) => bool.
signal typing_changed(on: bool)
const Runtime := preload("area_camera.gd")
const HONEY := Color("#ffce80")
const CLOUD := Color("#bad2d7")
const JADE := Color("#76dec9")

var camera: Runtime
var location: Callable
var base_values: Callable
var go_to: Callable
var editing := -1
var _armed := -1
var _fields := {}
var _ranges := {}
var _note := LineEdit.new()
var _list := VBoxContainer.new()
var _here: Label
var _status: Label
var _save: Button
var _cancel: Button
var _reload: Button
var _title: Label
var _unit := "m"

static func label_for(text: String, size := 20, ink := CLOUD) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",ink)
	return l

static func button_for(text: String, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 42
	b.add_theme_font_size_override("font_size",20)
	for state in ["normal","hover","pressed","disabled"]:
		var box := StyleBoxFlat.new()
		var col := HONEY if primary else Color("#253d4b")
		box.bg_color = col.lightened(.14) if state=="hover" else (col if state=="normal" else col.darkened(.22))
		box.set_corner_radius_all(5)
		box.content_margin_left = 11
		box.content_margin_right = 11
		b.add_theme_stylebox_override(state,box)
		b.add_theme_color_override("font_"+("color" if state=="normal" else state+"_color"),Color("#12232d") if primary else Color("#e2eff0"))
	b.pressed.connect(action)
	return b

func setup(runtime: Runtime, fields: Array, at: Callable, base: Callable, jump: Callable,
		unit := "m", span := 1.2, fade := 1.0) -> void:
	camera = runtime
	location = at
	base_values = base
	go_to = jump
	_unit = unit
	add_theme_constant_override("separation",8)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_here = label_for("",20,JADE)
	_here.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_here)
	for field in fields:
		_fields[field[0]] = _slider(field, _preview.bind(field[0]))
	add_child(HSeparator.new())
	_title = label_for("觸發範圍",21,HONEY)
	add_child(_title)
	for item in [["left","向左",span],["right","向右",span],["fade","漸變距離",fade]]:
		var row := _slider([item[0],item[1],0.,span*5.,span/24.,unit], _range_changed.bind(item[0]))
		_ranges[item[0]] = row
		row.initial = item[2]
		_update_row(row,item[2])
	_note.placeholder_text = "鏡位名稱（可留空）"
	_note.max_length = 36
	_note.custom_minimum_size.y = 46
	_note.add_theme_font_size_override("font_size",21)
	_note.text_submitted.connect(func(_s): _note.release_focus())
	_note.focus_entered.connect(func(): typing_changed.emit(true))
	_note.focus_exited.connect(func(): typing_changed.emit(false))
	add_child(_note)
	var actions := HBoxContainer.new()
	_save = button_for("在這裡存鏡位", save_here, true)
	_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cancel = button_for("放棄調整", cancel)
	actions.add_child(_save)
	actions.add_child(_cancel)
	add_child(actions)
	_status = label_for("離開範圍後，鏡頭會漸漸回到原位。",19)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	add_child(HSeparator.new())
	var head := HBoxContainer.new()
	var title := label_for("已存鏡位",21,HONEY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_reload = button_for("重新讀取",_read_again)
	head.add_child(_reload)
	add_child(head)
	_list.add_theme_constant_override("separation",7)
	add_child(_list)
	_refresh()
	if camera.load_error != OK: _report(camera.load_error)

func _slider(field: Array, callback: Callable) -> Dictionary:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = 37
	line.add_theme_constant_override("separation",10)
	var title := label_for(field[1])
	title.custom_minimum_size.x = 115
	var s := HSlider.new()
	s.name = field[0]
	s.min_value = field[2]
	s.max_value = field[3]
	s.step = field[4]
	s.focus_mode = Control.FOCUS_NONE
	s.scrollable = false
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for state in ["slider","grabber_area","grabber_area_highlight"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(3)
		box.content_margin_top = 3
		box.content_margin_bottom = 3
		box.bg_color = Color("#334d58") if state=="slider" else JADE
		s.add_theme_stylebox_override(state,box)
	var v := label_for("",20,Color("#eef5f4"))
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.custom_minimum_size.x = 96
	line.add_child(title)
	line.add_child(s)
	line.add_child(v)
	add_child(line)
	s.value_changed.connect(callback)
	return {"slider":s,"label":v,"unit":field[5]}

func _update_row(row: Dictionary, value: float) -> void:
	row.slider.set_value_no_signal(value)
	var text: String = ("%.1f" if row.unit=="°" else "%.2f") % value + row.unit
	if row.label.text != text: row.label.text = text

func _process(_dt: float) -> void:
	if camera == null or not is_visible_in_tree(): return
	var pos: Dictionary = location.call()
	var active := camera.active_names(pos.x)
	var tag := "基本鏡位" if active.is_empty() else "、".join(active)
	_here.text = "X %.2f%s   ·   %s" % [pos.x,_unit,tag]
	_here.tooltip_text = _here.text
	var current := camera.sample(pos.x,base_values.call())
	for key in _fields:
		_update_row(_fields[key],current[key])
		_fields[key].label.modulate = HONEY if camera.preview.has(key) else Color.WHITE
	var x: float = pos.x if editing<0 else camera.library.shots[editing].x
	_title.text = "觸發範圍     %.2f  ~  %.2f %s" % [x-_ranges.left.slider.value,x+_ranges.right.slider.value,_unit]

func _range_changed(value: float, key: String) -> void:
	_update_row(_ranges[key],value)

func _preview(value: float, key: String) -> void:
	camera.preview[key] = value
	_status.text = "預覽中，關閉面板會放棄未存的調整。"

func name_rect() -> Rect2:
	return _note.get_global_rect()

func typing() -> bool:
	return _note.has_focus()

func save_here() -> void:
	var entry: Dictionary = location.call().duplicate()
	if editing >= 0: entry = camera.library.shots[editing].duplicate(true)
	entry.name = _note.text.strip_edges()
	if entry.name.is_empty(): entry.name = "鏡位 %.2f" % entry.x
	for k in _ranges: entry[k] = _ranges[k].slider.value
	# Freeze the composition at the anchor, not the in-flight transition or a story cue.
	entry.params = camera.sample(entry.x,base_values.call()).duplicate()
	var err := camera.library.put(entry,editing)
	if err != OK:
		_report(err)
		return
	cancel()
	_status.text = "已存「%s」，走回此處會自動套用。" % entry.name

func cancel() -> void:
	_note.release_focus()
	_note.clear()
	editing = -1
	_armed = -1
	camera.preview.clear()
	for row in _ranges.values(): _update_row(row,row.initial)
	_status.text = "目前使用已儲存的鏡位。"
	_refresh()

func _visit(index: int, edit: bool) -> void:
	var shot: Dictionary = camera.library.shots[index]
	if not go_to.call(shot):
		_status.text = "目前無法前往，請先結束動作或檢查座標。"
		return
	cancel()
	if not edit: return
	editing = index
	_note.text = shot.name
	camera.preview = shot.params.duplicate()
	for key in _ranges: _update_row(_ranges[key],shot[key])
	_status.text = "更新會保留原位置。"
	_refresh()
	var scroll := get_parent() as ScrollContainer
	if scroll: scroll.scroll_vertical = 0

func _delete(index: int) -> void:
	if index != _armed:
		_armed = index
		_status.text = "再按一次確認刪除。"
		_refresh()
		return
	var err := camera.library.remove(index)
	if err != OK:
		_report(err)
		return
	cancel()
	_status.text = "已刪除鏡位。"

func _read_again() -> void:
	var err := camera.reload()
	if err != OK:
		_report(err)
		return
	cancel()
	_status.text = "已重新讀取鏡位。"

func _report(err: Error) -> void:
	_status.text = "檔案有變動，請重新讀取。" if err==ERR_BUSY else "鏡位檔案錯誤　" + error_string(err)

func _refresh() -> void:
	_save.text = "在這裡存鏡位" if editing<0 else "更新鏡位"
	_cancel.text = "放棄調整" if editing<0 else "取消編輯"
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	if camera.library.shots.is_empty():
		_list.add_child(label_for("走到想取景的位置，拖曳上方滑桿。",19))
	for i in camera.library.shots.size():
		var entry: Dictionary = camera.library.shots[i]
		var line := HBoxContainer.new()
		var note := label_for("%s   ·   %.2f%s" % [entry.name,entry.x,_unit])
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		note.tooltip_text = note.text
		line.add_child(note)
		line.add_child(button_for("前往",_visit.bind(i,false)))
		line.add_child(button_for("編輯",_visit.bind(i,true)))
		line.add_child(button_for("確認刪除" if _armed==i else "刪除",_delete.bind(i)))
		_list.add_child(line)
