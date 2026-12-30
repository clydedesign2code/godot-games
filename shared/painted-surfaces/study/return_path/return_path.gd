extends Node3D
## A self-contained, reversible ink study. Progress belongs to the winch, not the ink.
const Mechanism=preload("res://return_path/mechanism.gd")
const Pavilion=preload("res://return_path/pavilion.gd")
const Phase=Mechanism.Phase
const PAPER:=Color("fff3d4")
const OXIDE:=Color("ad4225")
const INK:=Color("153b3a")
const PALE:=Color("cee1cd")
const FerryMenu=preload("res://return_path/ferry_menu.gd")
var system:=FerryMenu.new()
var settings_path:="user://ferry.cfg"
var state:=Mechanism.new()
var room:=Pavilion.new()
var manual:=false
var menu:=false
var hints:=true
var pad:=false
var wide:=false
var orbit:=0.
var number:=0
var contacts:={}
var hud:=CanvasLayer.new()
var font:=SystemFont.new()
var serif:=SystemFont.new()
var step_text:Label
var tags:Label
var line:Label
var help:Label
var card:Panel
var detail_note:Panel
var detail_text:Label
var header:Panel
var pref:Panel
var last_msg:=""

func _ready()->void:
	add_child(room)
	create_ui()
	system.layer=100
	add_child(system)
	restart(0)
	Input.joy_connection_changed.connect(controller_update)

func controller_update(_device:int,connected:bool)->void:
	if not connected and pad:
		pad=false
		set_menu(true)

func restart(index:int)->void:
	contacts.clear()
	menu=false
	number=posmod(index,8)
	state=Mechanism.new(number)
	wide=false
	orbit=0.
	room.set_fx(room.show_fx)
	room.apply_state(state)
	frame(0.,true)
	caption()

func set_menu(value:bool)->void:
	if value:system.open()
	else:system.resume()

func menu_changed(value:bool)->void:
	state.cancel_input()
	contacts.clear()
	menu=value
	caption()

func _notification(what:int)->void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not manual:
		# macOS may change focus on launch while creating the window.
		# Nothing is in motion yet. Never leave a press latched after play starts.
		if state.held or state.wipe>0. or not contacts.is_empty():
			set_menu(true)

func back()->void:
	state.cancel_input()
	get_tree().call_deferred("change_scene_to_file","res://main.tscn")

func _input(event:InputEvent)->void:
	if menu or event.is_echo():return
	var key:=0
	var token:=0
	if event is InputEventKey:
		key=event.keycode
		token=event.physical_keycode if event.physical_keycode!=0 else key
		if event.pressed:pad=false
	elif event is InputEventJoypadButton:
		token=-1-32*event.device-int(event.button_index)
		if event.button_index==JOY_BUTTON_B:key=KEY_ESCAPE
		if event.button_index==JOY_BUTTON_RIGHT_SHOULDER:key=KEY_R
		if event.pressed:pad=true
	else:return
	if not event.pressed:
		if contacts.has(token):
			contacts.erase(token)
			if contacts.is_empty():state.release()
			get_viewport().set_input_as_handled()
			caption()
		return
	var fixed:=key in [KEY_ESCAPE,KEY_R,KEY_C,KEY_KP_ENTER,KEY_ENTER,KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_BACKSLASH]
	if not fixed:
		key=0
		for action in FerryMenu.KEYS:
			if event.is_action_pressed(action):
				key=FerryMenu.KEYS[action][0]
				break
	if key!=0 and perform(key,token):
		get_viewport().set_input_as_handled()

func perform(key:int,token:int)->bool:
	if key==KEY_ESCAPE:
		set_menu(true)
		return true
	if key==KEY_C:
		if state.phase==Phase.READ or state.wipe==0.:back()
		else:system.leave()
		return true
	if key==KEY_R and state.phase==Phase.READ:
		restart(number+1)
		return true
	match key:
		KEY_H:hints=not hints
		KEY_V:
			if state.phase==Phase.ALIGN:state.show_clue=not state.show_clue
			else:wide=not wide
		KEY_A:
			room.set_fx(not room.show_fx)
		KEY_LEFT,KEY_RIGHT:
			if state.phase!=Phase.ALIGN:return false
			wide=false
			state.aim(1 if key==KEY_RIGHT else -1)
		KEY_SPACE,KEY_ENTER,KEY_KP_ENTER:
			contacts[token]=true
			if state.phase==Phase.ALIGN:
				state.show_clue=false
				wide=false
			state.depress()
		KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
			orbit=clampf(orbit+(-7.5 if key==KEY_BRACKETLEFT else 7.5),-22.5,22.5)
		KEY_BACKSLASH: orbit=0.
		_:return false
	room.apply_state(state)
	caption()
	return true

func _process(delta:float)->void:
	if not manual:tick(delta)

func tick(dt:float)->void:
	if menu:return
	var previous:=state.phase
	state.update(dt)
	if previous!=state.phase:
		wide=false
		orbit=0.
	room.apply_state(state)
	frame(dt)
	caption()

func frame(dt:float,snap:=false)->void:
	var focus:=Vector3(.132,1.235,.39)
	var size:=3.24
	var yaw:=8.
	var tilt:=6.0
	var k:=7.2
	if (state.phase==Phase.RUB and not wide) or (state.phase==Phase.ALIGN and (state.show_clue or state.mode_clock<.35)):
		focus=Vector3(-.710,1.068,.235)
		size=1.416
		yaw=4.
		tilt=5.
	elif state.phase==Phase.READ and state.after>.08 and not wide:
		focus=Vector3(-.71,1.073,.052)
		size=1.125
		yaw=.9
		tilt=1.1
		k=5.8
	elif state.phase==Phase.HOIST and wide:
		focus=Vector3(1.09,1.30,.81)
		size=2.19
		yaw=-10.
		tilt=6.9
	elif state.phase==Phase.HOIST or state.phase==Phase.READ or wide:
		focus=Vector3(.114,1.24,.39)
		size=3.36
		yaw=7.
		tilt=6.9
	var weight:=1. if snap else 1.-exp(-dt*k)
	room.center=room.center.lerp(focus,weight)
	room.zoom=lerpf(room.zoom,size,weight)
	room.eye=lerpf(room.eye,yaw+orbit,weight)
	room.pitch=lerpf(room.pitch,tilt,weight)
	room.swing(0.)
	# Keep the entire lower rim and both cable guides clear, including the 6 o'clock grip.
	var both:=smoothstep(1.59,2.88,room.zoom)
	card.position=Vector2(407.,852.).lerp(Vector2(50.,830.),both).round()
	header.position.y=roundf(35.-16.*both)
	pref.position.y=roundf(39.-27.*both)

func panel(parent:Node,rect:Rect2,color:Color,radius:=4)->Panel:
	var result:=Panel.new()
	var bg:=StyleBoxFlat.new()
	bg.bg_color=color
	bg.set_corner_radius_all(radius)
	result.add_theme_stylebox_override("panel",bg)
	result.position=rect.position
	result.size=rect.size
	result.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result

func label(parent:Node,title:String,rect:Rect2,size:int,col:Color,classic:=false)->Label:
	var t:=Label.new()
	t.text=title
	t.add_theme_font_override("font",serif if classic else font)
	t.add_theme_font_size_override("font_size",size)
	t.add_theme_color_override("font_color",col)
	t.position=rect.position
	t.size=rect.size
	t.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

func create_ui()->void:
	font.font_names=PackedStringArray(["PingFang TC","Microsoft JhengHei","Noto Sans CJK TC","Arial"])
	serif.font_names=PackedStringArray(["Songti TC","STSong","Noto Serif CJK TC","Times New Roman"])
	hud.layer=8
	add_child(hud)
	var title:=panel(hud,Rect2(38,35,274,65),Color("ffefd5f8"),5)
	header=title
	panel(title,Rect2(14,11,45,43),OXIDE,3)
	for i in 4:
		label(title,["水","半","路","月"][i],Rect2(18+18*(i%2),13+18*floori(i/2.),19,18),16,PAPER,true)
	label(title,"歸 渡",Rect2(69,6,92,50),31,INK,true)
	panel(title,Rect2(174,19,1,27),Color("956c5183"),0)
	step_text=label(title,"",Rect2(176,9,92,44),20,OXIDE)
	pref=panel(hud,Rect2(1130,39,430,45),Color("103331ee"),5)
	tags=label(pref,"",Rect2(4,0,422,45),18,PAPER)
	card=panel(hud,Rect2(407,852,786,115),Color("113431ed"),7)
	panel(card,Rect2(28,26,4,63),Color("e18d51"),1)
	line=label(card,"",Rect2(36,9,726,52),31,PAPER,true)
	help=label(card,"",Rect2(36,61,726,36),21,PALE)
	detail_note=panel(hud,Rect2(45,881,328,74),Color("113431ed"),5)
	detail_text=label(detail_note,"",Rect2(6,5,316,61),21,PAPER)

func caption()->void:
	hud.visible=hints and not menu
	if menu or not hints:return
	var notice:="點綴開" if room.show_fx else "點綴關"
	var keys:=system.pad_keys if pad else system.text_keys
	var action:String=keys[KEY_SPACE]
	var look:String=keys[KEY_V]
	detail_note.visible=state.phase==Phase.HOIST and wide
	detail_text.text="按住 "+action+" 搖輪　 "+look+" 退後"
	card.visible=not detail_note.visible
	tags.text="%s  %s    %s  鏡位    %s  隱藏    %s  暫停"%[keys[KEY_A],notice,look,keys[KEY_H],"B" if pad else "Esc"]
	tags.add_theme_font_size_override("font_size",15 if tags.text.length()>40 else 18)
	step_text.text=["拂灰","合榫","起卷","歸途"][state.phase]
	var main:=""
	var sub:=""
	match state.phase:
		Phase.RUB:
			main="舊畫蒙了一層灰。"
			if state.wipe>.25:main="底下還有墨跡。"
			sub="按住 "+action+" 拂灰" if state.wipe<=.012 else ("放手可停下" if state.held else "再按住 "+action+" 繼續拂灰")
		Phase.ALIGN:
			main="畫裡的輪子，倒有些眼熟。"
			if state.mistakes==1:main="對照畫上的記號，試著壓下把手。"
			if state.rattle>0.:main="榫頭沒合上。"
			elif state.mistakes>=2:main="把手的菱形，朝哪個方向？"
			sub=keys[KEY_LEFT]+"  "+keys[KEY_RIGHT]+"  轉一格　　 "+action+"  壓下把手　　 "+look+"  "+("退後" if state.show_clue else "細看")
			if state.ask_to_release:sub="先放開 "+action+"，再轉動木輪"
		Phase.HOIST:
			main="榫頭合上了。"
			if state.drum>.025:main="繩索正拉起畫板。" if state.held else "畫板停在半空。"
			if state.drum>.39:main="畫板下藏著一卷水路圖。"
			sub="按住 "+action+" 搖輪　　放手可停下" if not state.held else "放手可停下"
		Phase.READ:
			main="原來從大輪井能回到渡口。" if state.passed else "圖上還有一條小路。"
			sub=look+"  "+("細看" if wide else "退後")+"　　 "+("RB" if pad else "R")+"  換一道題　　 "+("B  暫停" if pad else "C  回庭院")
	if main!=last_msg:
		line.text=main
		last_msg=main
	if sub!=help.text:help.text=sub
