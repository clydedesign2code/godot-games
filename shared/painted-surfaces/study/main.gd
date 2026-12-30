extends Node3D
const Sheet = preload("res://sheet.gd")
const Court = preload("res://court.gd")
const Remapped := {"brush_throw": KEY_SPACE, "brush_freeze":KEY_P, "brush_layer":KEY_A,
	"brush_lens":KEY_V, "brush_slow":KEY_S, "brush_corner":KEY_K}
var menu
const Ink = preload("res://ink_study.gd")
const Mill = preload("res://mill.gd")
const TOOLS := ["bristle","round","flat","mop"]
const NAMES := ["硬毛刷","圓筆","扁刷","飽水大筆"]
const COLOURS := ["gold","rose","blue","ink","source"]
const TITLES := ["金霧","玫霞","藍暮","墨色","原色"]
const MEDIA := ["veil","watercolour","oil","knife","ink","plain"]
const LABELS := ["薄染","水彩","鬃筆","畫刀","水墨","素面"]
const INK := Color("19383c")
const SEAL := Color("ab4e34")
const PAPER := Color("fbf6eb")
var content: Node3D
var hub: CanvasLayer
var font := SystemFont.new()
var serif := SystemFont.new()
var selected := 1
var mode := 0
var show_ui := true
var accents := true
var marks := true
var angle := 0.0
var clock := 0.0
var paused := false
var cam_id := 0
var power := 0.52
var density := 1.0
var width_scale := 1.0
var stains := 0
var job: Court.Paint.Spatter.Impression
var finishing := []
var spec := {}
const TABS := [0,1,2,4,5,3,6]
var damp := 0.18
var liquid := 0.72
var reach := 0.50
var opacity := 0.73
var last_seed := 71
var medium := 0
var palette := 0
var running := false
var windup := 0.0
var fired := false
var hold_frame := false
var controls := {}
var record_mode := false
var replay_speed := 1.0
var redraw_after := 0

func _ready() -> void:
	font.font_names = PackedStringArray(["PingFang TC","Microsoft JhengHei","Noto Sans CJK TC","Arial"])
	serif.font_names = PackedStringArray(["Songti TC","STSong","Noto Serif CJK TC","Times New Roman"])
	hub = CanvasLayer.new()
	hub.layer = 5
	add_child(hub)
	var args := OS.get_cmdline_user_args()
	record_mode = "--verify" in args or "--movie" in args or "--sizing" in args or "--ink-verify" in args or "--ink-film" in args
	if not record_mode:
		menu = preload("res://menu.gd").new()
		menu.layer = 100
		add_child(menu)
		menu.resumed.connect(draw_ui)
	switch(0)
	if record_mode:
		var recorder = preload("res://record.gd").new()
		add_child(recorder)
		recorder.call_deferred("run",self,args)

func switch(next: int) -> void:
	cancel_shot()
	if is_instance_valid(content):
		content.free()
	mode = next
	angle = 0.0
	cam_id = 0
	show_ui = true
	running = false
	fired = false
	paused = false
	hold_frame = false
	clock = 0.0
	match mode:
		0: content = Court.new()
		1,2,4,5:
			content = Sheet.new()
			content.wet_compare = mode==2
			content.dense_compare = mode==4
			content.width_compare = mode==5
		3: content = Mill.new()
		6: content = Ink.new()
	add_child(content)
	if mode == 0:
		content.tool(TOOLS[selected],width_scale)
		if stains>0:
			content.static_marks(Sheet.DENSITIES[stains],1.0)
	if mode == 3:
		content.look(COLOURS[palette],MEDIA[medium])
	if mode in [0,3]:
		content.painter.set_marks(marks if mode==3 else true)
		content.painter.set_accents(accents)
	lens()
	draw_ui()

func lens() -> void:
	if mode==6:
		content.overlay = show_ui and not record_mode
		content.view()
	if mode in [0,3]:
		content.view(cam_id,angle)
		if show_ui and not record_mode:
			# Leave the lower strip clear for the controls.
			content.cam.v_offset = -content.cam.size * (0.088 if mode==0 else 0.065)
			content.cam.size *= 1.15 if mode == 0 else 1.18
		else:
			content.cam.v_offset = 0.0

func flat(col: Color, radius:=10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = col
	style.set_corner_radius_all(radius)
	return style

func background(rect: Rect2, col: Color, radius:=10) -> void:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel",flat(col,radius))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hub.add_child(p)

func label_at(title: String, x: int, y: int, sz: int, tone:=INK, big:=false) -> Label:
	var tag := Label.new()
	tag.text = title
	tag.position = Vector2(x,y)
	tag.add_theme_font_override("font",serif if big else font)
	tag.add_theme_font_size_override("font_size",sz)
	tag.add_theme_color_override("font_color",tone)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hub.add_child(tag)
	return tag

func button(title: String, x: int, y: int, w: int, code: int, active:=false, red:=false) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.position = Vector2(x,y)
	btn.size = Vector2(w,43)
	btn.add_theme_font_override("font",font)
	btn.add_theme_font_size_override("font_size",19)
	btn.add_theme_stylebox_override("normal",flat(SEAL if red else (INK if active else Color("e9e9dc")),8))
	btn.add_theme_stylebox_override("hover",flat(Color("d16f45") if red else Color("356965"),8))
	btn.add_theme_stylebox_override("pressed",flat(Color("aa5034"),8))
	btn.add_theme_color_override("font_color",PAPER if red or active else INK)
	btn.add_theme_color_override("font_hover_color",PAPER)
	btn.add_theme_color_override("font_pressed_color",PAPER)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(func():command.call_deferred(code))
	hub.add_child(btn)
	return btn

func value_text(field: String, value: float) -> String:
	if field == "width_scale":
		return "%d mm"%roundi(Court.Paint.Spatter.NOMINAL_MM[TOOLS[selected]]*value)
	if field == "density":
		return "%.1f ×"%value
	return "%.2f"%value

func slide(caption: String, field: String, x: int, val: float,
		low:=0.0, high:=1.0, step:=0.01) -> void:
	label_at(caption,x,900,17)
	var v := label_at(value_text(field,val),x+116,900,16,SEAL)
	var bar := rail(x,929,177,low,high,step,val)
	bar.value_changed.connect(func(value):
		set(field,value)
		v.text = value_text(field,value)
		if hold_frame:
			redraw_after = Time.get_ticks_msec()+210
		if field == "width_scale" and (not running or fired):
			content.tool(TOOLS[selected],value)
	)
	controls[field] = bar

func rail(x: int,y: int,width: int,low: float,high: float,step: float,val: float) -> HSlider:
	var bar := HSlider.new()
	bar.position = Vector2(x,y)
	bar.size = Vector2(width,29)
	bar.min_value = low
	bar.max_value = high
	bar.step = step
	bar.value = val
	bar.focus_mode = Control.FOCUS_NONE
	var style := flat(Color("d1cec0"),3)
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	bar.add_theme_stylebox_override("slider",style)
	bar.add_theme_stylebox_override("grabber_area",flat(Color("487874"),3))
	bar.add_theme_stylebox_override("grabber_area_highlight",flat(SEAL,3))
	var handle := Panel.new()
	handle.name = "Thumb"
	handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	handle.size = Vector2(14,14)
	handle.add_theme_stylebox_override("panel",flat(INK,7))
	bar.add_child(handle)
	var clear := Image.create(14,14,false,Image.FORMAT_RGBA8)
	clear.fill(Color.TRANSPARENT)
	var blank := ImageTexture.create_from_image(clear)
	bar.add_theme_icon_override("grabber",blank)
	bar.add_theme_icon_override("grabber_highlight",blank)
	handle.position = Vector2(inverse_lerp(low,high,val)*(width-14),7.5)
	bar.value_changed.connect(func(value):handle.position.x = inverse_lerp(low,high,value)*(width-14))
	hub.add_child(bar)
	return bar

func draw_ui() -> void:
	for child in hub.get_children(): child.free()
	hub.visible = show_ui and not record_mode
	controls.clear()
	if mode==6:
		if hub.visible:content.ui()
		elif content.section==0:content.paint_labels()
		return
	if not hub.visible:return
	if mode in [1,2,4,5]:
		# Use the free space in the card header. No overlay on samples.
		button("庭院",893,61,66,KEY_C)
		button("力道",965,61,66,KEY_T,mode==1)
		button("乾濕",1037,61,66,KEY_W,mode==2)
		button("密度",1109,61,66,KEY_D,mode==4)
		button("筆寬",1181,61,66,KEY_G,mode==5)
		button("水墨",1253,61,66,KEY_I,false,true)
		return
	background(Rect2(35,25,811,62),PAPER)
	button("庭院試筆",45,34,136,KEY_C,mode==0)
	button("力道",187,34,104,KEY_T)
	button("乾濕",297,34,104,KEY_W)
	button("密度",407,34,86,KEY_D)
	button("筆寬",499,34,86,KEY_G)
	button("水車與長椅",591,34,125,KEY_M,mode==3)
	button("水墨   I",722,34,114,KEY_I,false,true)
	if mode == 0:
		background(Rect2(35,811,1530,161),PAPER,16)
		label_at("局部噴濺",66,834,27,INK,true)
		var xx := 252
		for i in 4:
			button(str(i+1)+"  "+NAMES[i],xx,833,139,KEY_1+i,i==selected)
			xx += 147
		button("鏡位  "+hint(KEY_V,"V"),873,833,119,KEY_V)
		button("舊漬與飛滴  "+hint(KEY_A,"A"),1003,833,181,KEY_A,accents)
		button("停在落點  "+hint(KEY_P,"P"),1196,833,149,KEY_P,hold_frame)
		button("甩筆  "+hint(KEY_SPACE,"Space"),1356,833,177,KEY_SPACE,false,true)
		slide("力道  Q/E","power",66,power)
		slide("密度","density",280,density,1.0,8.0,0.1)
		slide("筆頭寬度","width_scale",494,width_scale,0.35,1.80,0.01)
		slide("含液量","liquid",708,liquid)
		slide("底面濕度","damp",922,damp)
		slide("散布距離","reach",1136,reach)
		slide("不透明度","opacity",1350,opacity)
		background(Rect2(856,25,709,62),PAPER)
		button("牆角  %d×   "%Sheet.DENSITIES[stains]+hint(KEY_K,"K"),866,34,150,KEY_K,stains>0)
		button("慢放   "+hint(KEY_S,"S"),1022,34,112,KEY_S,replay_speed<1.0)
		button("換落點   R",1140,34,128,KEY_R)
		button("歸渡   J",1283,34,144,KEY_J,false,true)
		button("選單 Esc",1445,34,110,KEY_ESCAPE)
	else:
		background(Rect2(35,872,1530,100),PAPER,16)
		label_at("配色",65,905,23,INK,true)
		button(TITLES[palette]+"   B",135,901,138,KEY_B,true)
		label_at("媒材",315,905,23,INK,true)
		button(LABELS[medium]+"   F",389,901,143,KEY_F,true)
		button("筆觸  "+hint(KEY_A,"A"),553,901,141,KEY_A,marks)
		button("鏡位  "+hint(KEY_V,"V"),709,901,141,KEY_V)
		button(("繼續  " if paused else "暫停  ")+hint(KEY_SPACE,"Space"),865,901,192,KEY_SPACE,false,true)
		label_at("← →  轉鏡      H  隱藏      Tab  回庭院",1117,910,18)

func cancel_shot() -> void:
	redraw_after = 0
	if job != null:
		finishing.append(job)
		job = null
	if is_instance_valid(content) and mode == 0:
		content.painter.stop_spray(content.wall,0)
		content.brush.rotation.z = content.rest
	running = false

func _exit_tree() -> void:
	if job != null:
		job.finish()
	for pending in finishing:
		pending.finish()

func begin() -> void:
	if not is_instance_valid(content) or mode != 0:return
	if not accents:
		accents = true
		content.painter.set_accents(true)
	cancel_shot()
	windup = -0.31
	fired = false
	running = true
	content.flick_strength = power
	content.tool(TOOLS[selected],width_scale)
	spec = content.ink_spec(TOOLS[selected],power,damp,last_seed,liquid,reach,opacity,density,width_scale)
	job = content.painter.prepare(content.PATCH,spec)
	content.pose(-0.31)
	draw_ui()

func hint(key:int, fallback:String) -> String:
	if not is_instance_valid(menu) or menu.prefs == null:
		return fallback
	var keyname: String = Remapped.find_key(key)
	var events := InputMap.action_get_events(keyname)
	if events.is_empty() or not events[0] is InputEventKey:
		return fallback
	var action: InputEventKey = events[0]
	return fallback if action.physical_keycode==key else OS.get_keycode_string(action.physical_keycode).left(4)

func command(key: int) -> void:
	if record_mode:return
	if mode==6 and content.take_key(key):
		lens()
		draw_ui()
		return
	match key:
		KEY_J:
			get_tree().call_deferred("change_scene_to_file","res://return_path/return_path.tscn")
			return
		KEY_I: switch(6)
		KEY_ESCAPE:
			menu.open()
			return
		KEY_TAB: switch(TABS[(TABS.find(mode)+1)%TABS.size()])
		KEY_D: switch(4)
		KEY_G: switch(5)
		KEY_K:
			if mode==0:
				if not accents:
					accents = true
					content.painter.set_accents(true)
				stains = (stains+1)%3
				content.static_marks(Sheet.DENSITIES[stains],1.0)
		KEY_T: switch(1)
		KEY_W: switch(2)
		KEY_M: switch(3)
		KEY_C:
			switch(0)
		KEY_H:
			show_ui = not show_ui
			lens()
		KEY_V:
			if mode in [0,3]:
				cam_id = (cam_id+1) % (6 if mode==0 else 4)
				angle = 0.0
				lens()
		KEY_A:
			if mode==0:
				accents = not accents
				content.painter.set_accents(accents)
			elif mode==3:
				marks = not marks
				content.painter.set_marks(marks)
		KEY_1,KEY_2,KEY_3,KEY_4:
			if mode==0:
				cancel_shot()
				selected = key-KEY_1
				content.tool(TOOLS[selected],width_scale)
				if hold_frame:begin()
		KEY_Q,KEY_E:
			power = clampf(power+(-0.1 if key==KEY_Q else 0.1),0.0,1.0)
			if mode==0 and hold_frame:begin()
		KEY_S:
			replay_speed = 0.30 if replay_speed==1.0 else 1.0
		KEY_R:
			last_seed = (last_seed * 97 + 31)%100000
			if mode==0:begin()
		KEY_P:
			if mode==0:
				hold_frame = not hold_frame
				if not hold_frame: redraw_after = 0
				elif not running:begin()
		KEY_SPACE:
			if mode==0:begin()
			if mode==3:paused = not paused
		KEY_B,KEY_F:
			if mode==3:
				if key==KEY_B:palette = (palette+1)%COLOURS.size()
				else:medium = (medium+1)%MEDIA.size()
				content.look(COLOURS[palette],MEDIA[medium])
		_: return
	draw_ui()

func _unhandled_input(event: InputEvent) -> void:
	if record_mode or get_tree().paused or not event.is_pressed() or event.is_echo():
		return
	for action in Remapped:
		if event.is_action_pressed(action):
			command(Remapped[action])
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and not event.keycode in Remapped.values():
		command(event.keycode)

func _process(delta: float) -> void:
	if record_mode:return
	for i in range(finishing.size()-1,-1,-1):
		if finishing[i].ready():
			finishing[i].finish()
			finishing.remove_at(i)
	if mode in [0,3]:
		var move := Input.get_axis("ui_left","ui_right")
		if move != 0.0:
			angle = clampf(angle+delta*move*22.0,-29.0,29.0)
			lens()
	if mode==6:
		if content.section!=0:
			var move := Input.get_axis("ui_left","ui_right")
			if move!=0.0:
				content.yaw = clampf(content.yaw+delta*move*22.,-28.,28.)
				content.view()
		content.advance(delta)
	if mode==3 and not paused:
		clock += delta
		content.set_time(clock)
	if mode==0 and redraw_after>0 and Time.get_ticks_msec()>=redraw_after:
		begin()
	if mode==0 and running:
		windup += minf(delta,0.05)*replay_speed
		if not fired and windup>=0.0:
			if job == null:
				cancel_shot()
				return
			if not job.ready():
				windup = -0.001
				content.pose(windup)
				return
			content.launch(spec,true,job)
			content.tool(TOOLS[selected],width_scale)
			job.finish()
			job = null
			fired = true
		if hold_frame and fired:
			windup = minf(windup,0.61)
		content.pose(windup)
		if fired and (not is_instance_valid(content.active) or windup > content.active.total()):
			cancel_shot()
			content.tool(TOOLS[selected],width_scale)
