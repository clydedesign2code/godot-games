extends Node3D
## Small, repeatable 3D experiments. No full-screen effect, no dependency on games/.
const Brush = preload("res://addons/painted_surfaces/brush.gd")
const Court = preload("res://court.gd")
const Mill = preload("res://mill.gd")
const Props = preload("res://ink_props.gd")
const ScrollPainting = preload("res://scroll_painting.gd")
const DURATION := [2.4,1.3,2.4,2.3,2.7,5.6]
const PEAK := [1.50,1.30,1.03,.943,1.34,4.30]
const NAMES := ["試筆","柱腳","拂塵","急停","啟輪","渡口"]
const ACTIONS := ["同一路徑，比較四種用筆","在常碰到的邊角，留一小塊磨亮的木色。","灰塵散去之後，牆上的水輪圖記留下來。","車輪開始打滑時才出現，煞停後立刻收筆。","第一個輪斗起轉時帶出墨弧，轉順後消退。","順著水紋看過去。最後一筆從輪井回到渡口。"]
const STYLES := ["扁鬃乾掃","中鋒飛白","側鋒皴擦","濕底破墨"]
const START := [
	{"style":"point","tint":Color("101e26"),"opacity":1.0,"seed":507},
	{"style":"scuff","tint":Color("efca8f"),"opacity":.47,"seed":68,"water":.14,"pressure":.50,"tooth":.88},
	{"style":"side","tint":Color("fff3c9"),"opacity":.94,"seed":217,"water":.14,"pressure":.67,"speed":.74,"mirror":true},
	{"style":"point","tint":Color("663227"),"opacity":.91,"seed":507,"water":.17,"speed":.94},
	{"style":"wash","tint":Color("134348"),"opacity":.95,"seed":21,"water":.78,"damp":.82},
	{"style":"side","tint":Color("173542"),"opacity":.97,"seed":44,"water":.62,"pressure":.60}
]
const WIDTH := [1.03,.082,.186,.222,.297,.015]
const KEY_FIELDS := ["pressure","speed","water","damp","softness","opacity","size"]
const CAPTIONS := ["按壓","筆速留白","筆含水","紙面濕度","柔邊","不透明度","筆寬"]
var world: Node3D
var props: Props
var tests: Array[Brush] = []
var hero: Brush
var helpers: Array[Brush] = []
var view_id := 0
var section := 0
var brush_id := 1
var options := {}
var width := 1.0
var t := 0.0
var playing := false
var visible_ink := true
var overlay := true
var yaw := 0.0
var chart: CanvasLayer
var app
var scrub: HSlider
var scrub_value: Label
var pause_button: Button
var pending_size := false
var map: ScrollPainting
var variations := {}

func _ready() -> void:
	app = get_parent()
	build(0)

func build(which: int) -> void:
	if is_instance_valid(world):
		world.free()
	if is_instance_valid(chart):
		chart.free()
	hero = null
	props = null
	tests.clear()
	helpers.clear()
	section = which
	view_id = 0
	yaw = 0.0
	visible_ink = true
	pending_size = false
	width = 1.0
	map = null
	var config: Dictionary = START[section].duplicate()
	if section==0:
		variations = {
			0:{"water":.38},1:{"water":.06},2:{"mirror":true},3:{"damp":.09}
		}
		config.merge(variations[1],true)
	brush_id = Brush.STYLES.find(config.style)
	if section==0:
		world = Node3D.new()
		add_child(world)
		paper()
	elif section==4:
		world = Mill.new()
		add_child(world)
		world.look("ink","ink")
	else:
		world = Court.new()
		add_child(world)
		world.painter.erase(world.post,0)
		world.painter.erase(world.wall,0)
	if section==5:
		map = ScrollPainting.new()
		world.add_child(map)
		map.assemble(world)
	elif section>=2:
		props = Props.new()
		world.add_child(props)
		props.setup(world,section)
	refresh(config)
	view()
	t = PEAK[0] if section==0 else (PEAK[1] if section==1 else 0.0)
	playing = section>1
	pose(t)

func view() -> void:
	if section==0:
		chart.visible = true
		return
	if section==4:
		world.focal = [Vector3(-.84,1.69,.06),Vector3(-2.01,2.56,.06),Vector3(-.08,1.46,0.)][view_id]
		world.cam.size = [4.57,2.10,5.17][view_id]
		world.tilt = [10.,7.,16.][view_id]
		world.angle = [8.,-23.,27.][view_id]
		world.swing(yaw)
	else:
		if section==1:
			world.view([4,1,0][view_id],yaw)
		if section==2:
			world.center = Vector3(-.708,.925,.05)
			world.zoom = [1.08,.72,2.43][view_id]
			world.pitch = [6.,3.,11.][view_id]
			world.eye = [7.,-4.,8.][view_id]
			world.swing(yaw)
		if section==5:
			world.center = Vector3([-.651,-.34,-.6][view_id],[1.30,1.25,1.22][view_id],.11)
			world.zoom = [1.01,.50,2.46][view_id]
			world.pitch = [2.,5.,8.][view_id]
			world.eye = [2.,-7.,14.][view_id]
			world.swing(yaw)
		if section==3:
			world.center = Vector3([.22,.04,.05][view_id],[.43,.17,.73][view_id],1.61)
			world.zoom = [1.58,.81,2.55][view_id]
			world.pitch = [10.,11.,16.][view_id]
			world.eye = [-8.,-19.,12.][view_id]
			world.swing(yaw)
	world.cam.v_offset = -world.cam.size*.071 if overlay else 0.0
	if overlay: world.cam.size *= 1.27

func reset_pen() -> void:
	width = 1.0
	if section==0:
		variations[brush_id] = {}
		refresh(reference(brush_id))
		return
	brush_id = Brush.STYLES.find(START[section].style)
	refresh(START[section])

func change_pen() -> void:
	brush_id = (brush_id+1)%4
	var o := {"style":Brush.STYLES[brush_id],"tint":options.tint,"opacity":options.opacity,"seed":options.seed}
	if section==0:
		o = variant_ink(brush_id)
		width = 1.0
	refresh(o)

func make(path: PackedVector3Array, normal: Vector3, w:float, config: Dictionary) -> Brush:
	var stroke := Brush.new()
	if not stroke.ribbon(world,path,normal,w,config):
		push_error("Gesture geometry "+str(section))
	return stroke

func refresh(config: Dictionary) -> void:
	pending_size = false
	if hero!=null:
		hero.clear()
	for h in helpers: h.clear()
	helpers.clear()
	var w: float = WIDTH[section]*width
	match section:
		0:
			hero = make(curve(brush_id,1),Vector3.BACK,w,config)
			# Only the selected row is editable. Each other row shows one deliberate change.
			for i in 4:
				if tests.size() < 8: break
				if tests[i+4]!=null and tests[i+4]!=hero: tests[i+4].clear()
				tests[i+4] = hero if brush_id==i else make(curve(i,1),Vector3.BACK,WIDTH[0],variant_ink(i))
		1:
			hero = world.painter.stroke(world.post,0,Vector3(.171,-1.617,.23),Vector3(.195,-1.395,.23),
				Vector3.BACK,w,config,-.007)
		2:
			hero = world.painter.stroke(world.wall,0,Vector3(-1.806,-1.067,.11),Vector3(-.85,-.918,.11),
				Vector3.BACK,w,config,.083)
			props.set_size(width)
		3:
			hero = Brush.new()
			if not hero.ribbon(props.cart,props.kick(),Vector3.BACK,w,config,props.toe()):
				push_error("Cannot build kick")
			helpers.append(make(props.skim(),Vector3.UP,w*.62,{"style":"scuff","tint":Color("633225"),"seed":82,"opacity":.68,"speed":.80}))
		4:
			hero = make(props.ring(1.682,.405),Vector3.BACK,w,config)
			helpers.append(make(props.ring(1.885,.403),Vector3.BACK,maxf(.099,w*.37),{"style":"point","tint":Color("374443"),"water":.08,"seed":23}))
		5:
			hero = map.brush_route(w,config)
	if hero==null:
		push_error("No impression")
		return
	options = hero.parameters()
	if section==0: paint_labels()
	pose(t)

func pose(seconds: float) -> void:
	t = clampf(seconds,0.,DURATION[section])
	var visible_value := 1.0 if visible_ink else 0.0
	if is_instance_valid(scrub):
		scrub.set_value_no_signal(t)
		scrub.get_node("Thumb").position.x = t / DURATION[section] * (scrub.size.x-14)
		scrub_value.text = "%.2f s"%t
	match section:
		0,1:
			var u := clampf(t/.86,0.,1.)
			var bloom := smoothstep(.49,1.28,t)
			hero.seek(u,bloom,visible_value)
		2:
			var u := smoothstep(.28,1.245,t)
			props.dust(t,u)
			hero.seek(u,smoothstep(.57,1.13,t),visible_value*(1.-smoothstep(1.08,1.52,t)),smoothstep(.75,1.63,t))
		3:
			var skid: float = props.skid(t)
			var thrust := smoothstep(.64,.94,t)
			hero.seek(thrust,smoothstep(.81,1.19,t),visible_value*(1.-smoothstep(.95,1.23,t)),smoothstep(.98,1.25,t))
			props.grit(t,visible_value*options.opacity)
			helpers[0].seek(skid,0.,visible_value*options.opacity*(1.-smoothstep(1.08,1.48,t)))
		4:
			var front: float = props.turn(t)
			hero.seek(front,smoothstep(.61,1.49,t),visible_value*(1.-smoothstep(1.47,1.90,t)),smoothstep(1.23,1.96,t))
			helpers[0].seek(front,0.0,visible_value*options.opacity*(1.-smoothstep(1.31,1.7,t)),smoothstep(1.11,1.71,t))

		5:
			map.pose(t,hero,visible_value)

func advance(delta: float) -> void:
	if pending_size:
		refresh(options)
		pending_size = false
	if not playing:return
	pose(t+minf(delta,.05)*app.replay_speed)
	if t>=DURATION[section]:
		playing = false
		show_pause()

func show_pause() -> void:
	if is_instance_valid(pause_button):
		pause_button.text = ("暫停" if playing else "繼續")+"   "+app.hint(KEY_P,"P")

func take_key(key: int) -> bool:
	match key:
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:
			build(key-KEY_1)
		KEY_ENTER:
			if section!=2 or t<1.38:return false
			build(5)
		KEY_B: change_pen()
		KEY_R: reset_pen()
		KEY_N:
			options.seed = (options.seed*113+27)%100000
			hero.configure(options)
		KEY_A:
			visible_ink = not visible_ink
			pose(t)
		KEY_V:
			if section!=0:
				view_id = (view_id+1)%3
				yaw = 0.0
				view()
		KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
			playing = false
			pose(t+(1.0 if key==KEY_BRACKETRIGHT else -1.0)/30.0)
		KEY_F:
			playing = false
			pose(PEAK[section])
		KEY_SPACE:
			pose(0.0)
			playing = true
		KEY_P:
			if not playing and t>=DURATION[section]:
				pose(0.0)
			playing = not playing
		_:return false
	return true

func variant_ink(i: int) -> Dictionary:
	return reference(i).merged(variations[i],true)

func reference(i: int) -> Dictionary:
	return {"style":Brush.STYLES[i],"tint":Color("101e26"),"opacity":1.0,"seed":507}

func curve(i: int,col: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for k in 76:
		var u := k/75.0
		pts.append(Vector3(-5.03+u*5.45+5.96*col,2.403-1.58*i+.236*sin(u*5.4+.12)+u*.14,.005))
	return pts

func paper() -> void:
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.position = Vector3(0.,0.,9.)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 10.0
	for j in 2:
		for i in 4:
			tests.append(make(curve(i,j),Vector3.BACK,WIDTH[0],reference(i)))
	chart = CanvasLayer.new()
	add_child(chart)

func mark(x: int,y: int,w: int,h: int,colour: Color) -> void:
	var rect := ColorRect.new()
	rect.position = Vector2(x,y)
	rect.size = Vector2(w,h)
	rect.color = colour
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.add_child(rect)

func text_at(s: String, x: int, y: int, sz: int, colour: Color, special:=false) -> void:
	var label := Label.new()
	label.position = Vector2(x,y)
	label.text = s
	label.add_theme_font_override("font",app.serif if special else app.font)
	label.add_theme_font_size_override("font_size",sz)
	label.add_theme_color_override("font_color",colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.add_child(label)

func paint_labels() -> void:
	for child in chart.get_children(): child.free()
	var helpers_text := ["只擦到凸面，低處留底。","按下聚墨，提鋒露白。","半邊吃墨，半邊透紙。","淡底未乾，再入濃墨。"]
	var accent := Color("a6472c")
	var dim := Color("56675f")
	var sep := Color("cdbfa9")
	var dark := Color("1b3537")
	if not overlay:
		mark(54,52,7,67,accent)
		text_at("筆  勢",85,34,48,dark,true)
		text_at("I N K     /     0 1",87,96,15,accent)
		text_at("同一條弧線，試四種用筆",310,55,26,dark,true)
		text_at("形狀與露底取決於按壓、速度、含水量和紙面。",310,94,17,dim)
		text_at("GODOT   /   3D",1345,55,18,dark)
		text_at("BRUSH STUDY",1345,89,16,accent)
	mark(54,132,1492,1,sep)
	text_at("原筆",309,143,18,dim)
	text_at("調整後",898,143,18,accent)
	var changes := ["筆再濕些","減少含水","反轉鋒面","底紙偏乾"]
	for i in 4:
		var y := 247+158*i
		text_at("0"+str(i+1),63,y-25,16,accent)
		text_at(STYLES[i],105,y-36,33,dark,true)
		text_at(helpers_text[i],65,y+21,16,dim)
		if overlay and i==brush_id:
			mark(866,y-22,5,52,accent)
		text_at(row_note(i,changes[i]),1450,y-18,15,accent)
		mark(55,y+78,216,1,sep)
		mark(1482,y+78,64,1,sep)
	if not overlay:
		text_at("紙張留白的位置沒有著色，換成木面時會露出原來的木色。",65,870,20,dark)
		text_at("局部筆跡與空間動勢使用同一組筆法。這裡的滲色採程序近似。",65,914,17,dim)
		text_at("試筆庭院     ·     乾掃與水墨",1263,915,17,dim)

func row_note(i:int,default_text:String) -> String:
	if i!=brush_id:return default_text if not variations[i].is_empty() else "同原筆"
	if not is_equal_approx(width,1.0):return "自訂筆寬"
	var base := reference(i)
	var compared: Dictionary = base.merged(variations[i],true)
	var b: Array = Brush.PRESETS[Brush.STYLES[i]]
	for j in Brush.KEYS.size():
		var k: String = Brush.KEYS[j]
		if not is_equal_approx(float(options[k]),float(compared.get(k,b[j]))):return "自訂用筆"
	if not is_equal_approx(options.opacity,1.0) or options.seed!=507 or options.mirror!=compared.get("mirror",false):return "自訂用筆"
	return default_text if not variations[i].is_empty() else "同原筆"

func ui() -> void:
	if section==0:
		paint_labels()
	app.background(Rect2(35,25,1530,66),app.PAPER,12)
	app.button("回庭院   C",47,36,140,KEY_C)
	for i in 6:
		app.button(str(i+1)+"  "+NAMES[i],196+96*i,36,91,KEY_1+i,i==section)
	app.button("看落筆   F",781,36,142,KEY_F,false,true)
	app.button("墨跡   "+app.hint(KEY_A,"A"),930,36,124,KEY_A,visible_ink)
	app.button("慢放   "+app.hint(KEY_S,"S"),1061,36,122,KEY_S,app.replay_speed<1.0)
	if section==0:
		app.button("換筆毫   N",1190,36,150,KEY_N)
	else:
		app.button("鏡位   "+app.hint(KEY_V,"V"),1190,36,150,KEY_V)
	app.label_at("H  收起     Esc  選單",1365,46,16)
	if section==0:
		app.label_at("同一條弧線，試四種用筆",55,96,23,app.INK,true)
		app.label_at("B  換筆     選中那一行會跟著下方滑桿變化。",883,100,17,app.SEAL)
	else:
		app.background(Rect2(35,103,598,47),app.PAPER,8)
		app.label_at(("拂塵後按 Enter 展開渡口圖，找找同一座水輪。" if section==2 else ACTIONS[section]),56,114,18)
	app.background(Rect2(35,816,1530,159),app.PAPER,16)
	app.button(STYLES[brush_id]+"   B",61,835,192,KEY_B,true)
	app.button("重設   R",261,835,123,KEY_R)
	app.button("重播   "+app.hint(KEY_SPACE,"Space"),405,835,176,KEY_SPACE,false,true)
	pause_button = app.button("",589,835,119,KEY_P)
	show_pause()
	app.button("−",734,835,55,KEY_BRACKETLEFT)
	scrub = app.rail(809,843,505,0.,DURATION[section],.001,t)
	scrub_value = app.label_at("%.2f s"%t,1405,846,19,app.SEAL)
	app.button("＋",1332,835,55,KEY_BRACKETRIGHT)
	scrub.value_changed.connect(func(value):
		playing = false
		show_pause()
		pose(value))
	for i in KEY_FIELDS.size():
		var key: String = KEY_FIELDS[i]
		var x := 62+i*213
		app.label_at(CAPTIONS[i],x,899,17)
		var is_width := key=="size"
		var initial: float = width if is_width else options[key]
		var value_label: Label = app.label_at(reading(key,initial),x+102,899,16,app.SEAL)
		var bar: HSlider = app.rail(x,928,177,.48 if is_width else 0.,1.62 if is_width else 1.,.01,initial)
		app.controls[key] = bar
		bar.value_changed.connect(func(value):
			value_label.text = reading(key,value)
			if is_width:
				width = value
				pending_size = true
			else:
				options[key] = value
				hero.configure(options)
				if section==0:paint_labels()
			pose(PEAK[section] if t>=DURATION[section] and section>1 else t)
		)

func reading(key: String,v: float) -> String:
	if key=="size":
		return ("%.2f ×"%v) if section==0 else ("%d mm"%roundi(WIDTH[section]*1000.*v))
	return "%.2f"%v
