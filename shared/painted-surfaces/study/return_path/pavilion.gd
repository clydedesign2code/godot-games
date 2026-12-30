extends "res://court.gd"
## A hand-turned winch in a shaded ferry pavilion. Coordinates are metres.
const Mechanism=preload("res://return_path/mechanism.gd")
const Scenic=preload("res://return_path/mural.gd")
const Chart=preload("res://scroll_painting.gd")
const Props=preload("res://ink_props.gd")
const Brush=preload("res://addons/painted_surfaces/brush.gd")
const Mill=preload("res://mill.gd")
const Imprint=preload("res://return_path/imprint.gdshader")
const CENTRE := Vector3(-.71,1.11,.24)
const WHEEL_X := 1.33
const WHEEL_SCALE := .57
const INK_SCALE := 1.32
const CLUE := Vector3(-.819,1.151,.24)
const ROPE_Y := 2.47
const ROPE_Z := .20
const ROLL_R := .053
const FERRY := {
	"wall":["aa7970","f6d69d"], "wood":["234547","41776f"],
	"dark":["1b302f","374c49"], "timber":["673c35","ae603c"],
	"metal":["383137","7d604e"], "accent":["993829","ea8540"],
	"roof":["742e29","c45333"], "lamp":["af6a26","f2be68"],
	"leaf":["233a35","829344"], "deck":["8d5c41","c28c57"],
	"ground":["956d5e","e3bc8b"], "frost":["8c9587","d4cfad"],
	"stone":["5e5457","a38269"], "signal":["962c20","e95025"],
	"paper":["bc966d","fff1c7"],
}
var panel:Node3D
var sheet:Chart
var landscape:Scenic
var dust:Props
var spindle:Node3D
var rotor:MeshInstance3D
var clutch:Node3D
var pulleys:Array[Node3D]=[]
var lead:MeshInstance3D
var gem:Node3D
var cord_tabs:Array[Node3D]=[]
var scuff:Brush
var sweep:Brush
var route:Brush
var wheel_arc:Brush
var dry_arc:Brush
var arc_anchor:Node3D
var axle:Vector3
var map_visible:=false
var last_map:=-1.
var last_bearing:=-1
var last_sweep:=-1.
var last_clock:=-1.
var births:=PackedFloat64Array()
var show_fx:=true

func _ready() -> void:
	rng.seed=4017
	painter.define_palette(FERRY)
	painter.select("custom","watercolour",{"brush_alpha":.51,"feather":.4,"stroke_size":.78,"contrast":.85})
	sun=DirectionalLight3D.new()
	add_child(sun)
	sun.position=Vector3(3.35,5.1,6.)
	sun.look_at(Vector3.ZERO,Vector3.UP)
	sun.light_energy=1.
	sun.shadow_opacity=.74
	sun.shadow_enabled=true
	painter.set_key(sun)
	sun.shadow_bias=.015
	sun.shadow_normal_bias=.34
	sun.directional_shadow_max_distance=18.
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	cam=Camera3D.new()
	add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.near=.20
	cam.far=19.
	cam.current=true
	pavilion()
	painting()
	winch()
	rigging()
	dapple()

func group_at(parent:Node3D,p:Vector3)->Node3D:
	var g:=Node3D.new()
	parent.add_child(g)
	g.position=p
	return g

func disk(role:String,p:Vector3,r:float,h:float,onto:Node3D)->MeshInstance3D:
	var n:=cyl(role,r,r,h,p,24,onto)
	n.rotation.x=PI*.5
	return n

func pavilion()->void:
	box("wall",Vector3(10,4.7,.18),Vector3(0,1.79,-.172),self,{"strength":.55})
	for i in 12:
		box("ground" if i%4!=0 else "deck",Vector3(9.8,.12,.34),Vector3(0,-.06,.092+.345*i),self,{"strength":.48})
	box("dark",Vector3(10,.12,4.35),Vector3(0,-.18,2.))
	for y in [.08,.493,2.67]:
		box("timber",Vector3(9.7,.13,.172),Vector3(0,y,-.021))
	for j in 3:
		box("wood",Vector3(9.69,.097,.088),Vector3(0,.193+.102*j,-.028))
	for i in 10:
		var x:float=-3.85+.80*i
		box("wood",Vector3(.080,.36,.10),Vector3(x,.282,.001))
		box("wood",Vector3(.114,.27,.25),Vector3(x,2.8,.12))
	box("deck",Vector3(10,.05,.22),Vector3(0,.584,.016))
	box("dark",Vector3(10,.126,.52),Vector3(0,2.827,.06))
	for x in [-2.27,2.56,-4.24,4.34]:
		var pier:=box("wood",Vector3(.356,3.8,.426),Vector3(x,1.92,.1))
		for y in [.225,2.40]:
			box("timber",Vector3(.394,.082,.444),Vector3(x,y,.10))
			box("deck",Vector3(.397,.022,.447),Vector3(x,y+.048,.10))
		box("stone",Vector3(.477,.195,.518),Vector3(x,.098,.1))
		if x==-2.27:
			post=pier
			scuff=painter.stroke(pier,0,Vector3(.113,-1.62,.213),Vector3(.129,-1.39,.213),
				Vector3.BACK,.072,{"style":"scuff","water":.14,"pressure":.50,"tooth":.88,
				"tint":Color("efca8f"),"opacity":.47,"seed":68},-.007)
			scuff.seek(1.)
	for side in [-1,1]:
		var xx:float=-3.31 if side<0 else 3.40
		box("dark",Vector3(1.46,1.65,.06),Vector3(xx,1.50,-.017))
		for j in 8:
			box("wood",Vector3(.095,1.58,.11),Vector3(xx-.66+j*.19,1.5,.04))
	plant(Vector3(-2.01,0,.60),1.31)
	plant(Vector3(-1.59,0,.59),.74)
	plant(Vector3(2.42,0,.676),.70)
	for x in [-1.745,.325]:
		box("dark",Vector3(.127,1.961,.191),Vector3(x,1.517,.037))
		box("wood",Vector3(.101,1.91,.132),Vector3(x,1.538,.112))
		box("lamp",Vector3(.012,1.718,.009),Vector3(x-.045*signf(x),1.548,.18))
	box("dark",Vector3(2.18,.075,.29),Vector3(CENTRE.x,.629,.103))
	box("deck",Vector3(2.19,.041,.305),Vector3(CENTRE.x,.683,.111))

func painting()->void:
	sheet=Chart.new()
	add_child(sheet)
	sheet.assemble(self)
	sheet.position=Vector3(CENTRE.x,1.11,.035)
	sheet.scale=Vector3.ONE*1.16
	route=sheet.brush_route(.016,{"style":"side","tint":Color("173542"),"opacity":.97,"seed":44,"water":.62,"pressure":.60})
	sheet.pose(3.43,route,0.)
	sheet.hide()
	panel=group_at(self,CENTRE)
	wall=box("wall",Vector3(1.921,.782,.079),Vector3(0.,0.,-.0395),panel,{"strength":.73})
	for side in [-1,1]:
		var x:=float(side)*.952
		box("timber",Vector3(.052,.798,.108),Vector3(x,0.,-.037),panel)
		box("wood",Vector3(.019,.758,.013),Vector3(x*.963,0.,.004),panel)
		var y:=float(side)*.384
		box("wood",Vector3(1.948,.041,.108),Vector3(0.,y,-.035),panel)
		box("lamp",Vector3(1.846,.007,.012),Vector3(0.,y*.935,.002),panel)
		for edge in [-.912,.912]:
			disk("lamp",Vector3(edge,y,.025),.012,.018,panel)
	landscape=Scenic.new()
	panel.add_child(landscape)
	landscape.decorate(group_at(panel,Vector3(0,0,.001)))
	landscape.frame.scale=Vector3.ONE*1.485
	dust=Props.new()
	panel.add_child(dust)
	dust.position=CLUE-CENTRE-Vector3(-.704,.967,0)*INK_SCALE
	dust.scale=Vector3.ONE*INK_SCALE
	dust.setup(self,2)
	dust.marking.shader=Imprint
	dust.marking.set_shader_parameter("fibres",Brush.FIELD)
	dust.marking.render_priority=116
	dust.set_size(1.)
	var a:=dust.position+dust.tip(0.)*INK_SCALE
	var b:=dust.position+dust.tip(1.)*INK_SCALE
	sweep=painter.stroke(wall,0,a-wall.position,b-wall.position,Vector3.BACK,.188*INK_SCALE,
		{"style":"side","tint":Color("fff3c9"),"opacity":.94,"seed":217,"water":.14,
		"pressure":.67,"speed":.74,"mirror":true},.083*INK_SCALE)

func winch()->void:
	spindle=Mill.WHEEL.instantiate()
	add_child(spindle)
	spindle.position=Vector3(WHEEL_X,0.,.67)
	spindle.scale=Vector3.ONE*WHEEL_SCALE
	rotor=spindle.find_child("Rotor",true,false) as MeshInstance3D
	painter.bind_tree(spindle,Mill.FAMILY)
	axle=rotor.global_position
	axle=to_local(axle)
	# The hand wheel engages the rear cable drum by pushing the handle in.
	disk("metal",Vector3(axle.x,axle.y,.296),.045,.506,self)
	disk("timber",Vector3(axle.x,axle.y,ROPE_Z),Mechanism.RADIUS,.106,self)
	for z in [ROPE_Z-.052,ROPE_Z+.052]:
		disk("dark",Vector3(axle.x,axle.y,z),Mechanism.RADIUS+.022,.011,self)
	clutch=group_at(self,axle)
	box("signal",Vector3(.699,.085,.044),Vector3(.372,0.,.423),clutch,{"local_glow":.35})
	box("deck",Vector3(.498,.012,.008),Vector3(.349,.011,.448),clutch)
	disk("metal",Vector3(0.,0.,.417),.102,.062,clutch)
	disk("lamp",Vector3(0.,0.,.452),.052,.024,clutch)
	gem=group_at(clutch,Vector3(.703,0.,.428))
	gem.rotation.z=PI*.25
	box("signal",Vector3(.217,.217,.078),Vector3.ZERO,gem,{"local_glow":.35})
	box("paper",Vector3(.107,.107,.018),Vector3(0,0,.043),gem,{"local_glow":.58})
	disk("metal",Vector3(0.,0.,.108),.026,.117,gem)
	disk("deck",Vector3(0.,0.,.174),.036,.129,gem)
	disk("lamp",Vector3(0.,0.,.251),.035,.029,gem)
	for i in 8:
		var theta:=float(i)*Mechanism.SLOT
		var m:=group_at(rotor,Vector3.ZERO)
		m.rotation.z=theta
		box("paper",Vector3(.074,.023,.013),Vector3(1.31,0.,.372),m,{"local_glow":.49})
	arc_anchor=group_at(self,axle+Vector3.BACK*.226)
	wheel_arc=arc(1.55,.269,{"style":"wash","tint":Color("174849"),"opacity":.79,"seed":21,"water":.68,"damp":.8})
	dry_arc=arc(1.712,.099,{"style":"point","tint":Color("244840"),"opacity":.80,"water":.07,"seed":323})
	wheel_arc.mesh_node().material_override.render_priority=11
	dry_arc.mesh_node().material_override.render_priority=12

func arc(radius:float,width:float,options:Dictionary)->Brush:
	var brush:=Brush.new()
	var path:=PackedVector3Array()
	for i in 72:
		var a:=-2.07*float(i)/71.
		path.append(Vector3(cos(a),sin(a),0.)*radius*WHEEL_SCALE)
	if not brush.ribbon(arc_anchor,path,Vector3.BACK,width*WHEEL_SCALE,options):
		push_error("Cannot build turning brush.")
	return brush

func rigging()->void:
	var x0:=CENTRE.x+ROLL_R
	var x1:=axle.x+Mechanism.RADIUS-ROLL_R
	var y:=ROPE_Y
	var z:=ROPE_Z
	for x in [x0,x1]:
		stick("dark",Vector3(x,y-.07,-.04),Vector3(x,y+.12,-.04),.038)
		stick("metal",Vector3(x,y,-.079),Vector3(x,y,z),.033)
		var pin:=group_at(self,Vector3(x,y,z))
		pulleys.append(pin)
		disk("deck",Vector3.ZERO,ROLL_R,.05,pin)
		disk("dark",Vector3(0.,0.,.024),ROLL_R+.017,.01,pin)
		disk("lamp",Vector3(0.,0.,.03),.023,.022,pin)
		box("timber",Vector3(.019,.084,.013),Vector3(0.,0.,.032),pin)
		var start:=PI if x==x0 else PI*.5
		for i in 8:
			var a:=start-PI*.5*i/8.
			var b:=a-PI/16.
			stick("timber",pin.position+Vector3(cos(a),sin(a),0.)*ROLL_R,pin.position+Vector3(cos(b),sin(b),0.)*ROLL_R,.012)
	var a:=Vector3(x0,y+ROLL_R,z)
	var b:=Vector3(x1,y+ROLL_R,z)
	var c:=Vector3(x1+ROLL_R,y,z)
	stick("timber",a,b,.012)
	stick("timber",c,Vector3(c.x,axle.y,z),.012)
	lead=cyl("timber",.012,.012,1.,Vector3.ZERO,10)
	for i in 3:
		var band=group_at(self,a.lerp(b,(i+1)*.208))
		disk("signal",Vector3.ZERO,.023,.036,band)
		box("lamp",Vector3(.012,.036,.014),Vector3(0.,0.,.018),band)
		cord_tabs.append(band)
	disk("metal",Vector3(0.,.393,-.040),.033,.135,panel)
	box("timber",Vector3(.164,.04,.031),Vector3(0.,.382,.022),panel)
	box("deck",Vector3(2.15,.095,.189),Vector3(CENTRE.x,2.597,.015))
	# Top crossbar and bearing.
	box("wood",Vector3(.41,.084,.24),Vector3(WHEEL_X,2.572,.043))
	disk("lamp",Vector3(WHEEL_X,2.562,.151),.03,.024,self)

func set_fx(enabled:bool)->void:
	show_fx=enabled
	painter.set_accents(show_fx)
	dust.flakes.visible=show_fx

func apply_state(s:Mechanism)->void:
	if s.target!=last_bearing:
		last_bearing=s.target
		dust.marking.set_shader_parameter("bearing",float(last_bearing)*Mechanism.SLOT)
	var h:=s.height()
	panel.position.y=CENTRE.y+h
	var start:=panel.position.y+.407
	lead.scale.y=ROPE_Y-start
	lead.position=Vector3(CENTRE.x,.5*(ROPE_Y+start),ROPE_Z)
	for pulley in pulleys:
		pulley.rotation.z=-h/ROLL_R
	for i in cord_tabs.size():
		cord_tabs[i].position.x=CENTRE.x+ROLL_R+(i+1)*.303+h
	var angle:=s.display_angle()
	clutch.rotation.z=angle
	rotor.rotation.z=angle
	clutch.position.z=axle.z-.014*smoothstep(.04,.21,s.mode_clock)*(1. if s.phase>=Mechanism.Phase.HOIST else 0.)
	var u:=s.wipe
	var hand:=smoothstep(.0,1.,s.hand)
	lift_dust(s)
	dust.marking.set_shader_parameter("wipe",u)
	dust.whisk.visible=hand>.002
	dust.whisk.position=dust.tip(u)+Vector3(.012,.0,.006)+Vector3(.17,-.46,.318)*(1.-hand)
	dust.whisk.rotation.z=-.56+.31*sin(u*PI)+.17*(1.-hand)
	dust.whisk.scale=Vector3.ONE*maxf(.001,smoothstep(.0,.49,hand))
	dust.marking.set_shader_parameter("hold",smoothstep(.0,.45,s.reveal))
	var fade:=smoothstep(.03,.41,s.sweep_age)
	sweep.seek(u,.15,1.-fade,lerpf(maxf(0.,u-.252)*.8,1.,fade))
	# Start at the upper-left paddle, whichever spoke the detachable handle is on.
	arc_anchor.rotation.z=3.*Mechanism.SLOT
	var state:=s.ink_arc()
	wheel_arc.seek(state.x,state.y,state.z if show_fx else 0.,state.w)
	dry_arc.seek(state.x,0.,state.z if show_fx else 0.,state.w)
	var visible_chart:=h>.007
	if visible_chart!=map_visible:
		map_visible=visible_chart
		sheet.visible=map_visible
	if last_map!=s.sketch:
		last_map=s.sketch
		sheet.pose(3.43+1.83*s.sketch,route,1.)
	# The return path and the marker are information. Neither is erased by A.

func lift_dust(s:Mechanism)->void:
	# The brush may be lifted between any two tufts. A grain is born only
	# as the contact point crosses it. A stopped clock cannot generate dust.
	if s.age<last_clock or s.wipe<last_sweep or births.is_empty():
		births.resize(dust.mote_data.size())
		births.fill(-10.)
		last_sweep=0.
		last_clock=0.
	if last_clock==s.age and last_clock>0.:return
	for i in dust.mote_data.size():
		var m:Array=dust.mote_data[i]
		var threshold:=maxf(.00001,m[1])
		if last_sweep<threshold and s.wipe>=threshold:
			births[i]=lerpf(last_clock,s.age,(threshold-last_sweep)/(s.wipe-last_sweep))
		var t:=s.age-births[i]
		var f:float=t/m[3]
		if f>=1. and last_clock>0. and last_clock-births[i]>=m[3]:continue
		var point:=dust.tip(m[1])+Vector3(0.,m[2],.008)
		var radius:=.00001
		if f>0. and f<1.:
			point+=m[4]*t+Vector3.DOWN*t*t*.89
			radius=maxf(.00001,m[5]*sin(f*PI))
		dust.flakes.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*radius),point))
	last_clock=s.age
	last_sweep=s.wipe
