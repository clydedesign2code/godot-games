extends Node3D
## A small itinerary, painted in space on a real piece of paper. Positions describe
## the six regions of Half Moon, not the collision mesh, reveal state or a walkthrough.
const Brush = preload("res://addons/painted_surfaces/brush.gd")
const S := .001
const N := Vector3.BACK
const INK := "172f33"
const SILT := "38605b"
const MIST := "557e7c"
const OXIDE := "b5482d"
const OCHRE := "ae7741"
var strokes := []
var stamps := []
var rng := RandomNumberGenerator.new()
var frame: Node3D
var idx := 0
var font := SystemFont.new()
var route: PackedVector3Array

func assemble(yard: Node3D) -> void:
	font.font_names = PackedStringArray(["Songti TC","STSong","Noto Serif CJK TC","Times New Roman"])
	rng.seed = 45672
	position = Vector3(-.651,1.30,.079)
	frame = Node3D.new()
	add_child(frame)
	yard.box("dark",Vector3(1.314,.633,.021),Vector3(0,0,-.013),frame)
	yard.box("wood",Vector3(1.299,.621,.006),Vector3(0,0,.0),frame)
	yard.box("lamp",Vector3(1.215,.555,.008),Vector3(0,0,.002),frame)
	var sheet: MeshInstance3D = yard.box("paper",Vector3(1.197,.54,.007),Vector3(0,0,.004),frame,{"strength":.29})
	var mat: ShaderMaterial = sheet.get_surface_override_material(0)
	mat.set_shader_parameter("shade_rgb",Vector3(.774,.677,.527))
	mat.set_shader_parameter("sun_rgb",Vector3(.985,.939,.831))
	for side in [-1,1]:
		var x: float = .656*side
		yard.cyl("timber",.023,.023,.683,Vector3(x,0.,0.),18,frame)
		for y in [-.344,.344]:
			yard.cyl("metal",.026,.026,.034,Vector3(x,y,0.),18,frame)
			yard.cyl("lamp",.027,.027,.009,Vector3(x,y*.965,0.),18,frame)
		yard.stick("dark",Vector3(x,.3,-.011),Vector3(x,.32,-.076),.009,frame)
	inkscape()
	village()
	grove()
	aqueduct()
	bell_tower()
	mirror_pools()
	wheel()
	letter("半\n月\n渡",65,122,42,INK,.12)
	letter("水\n路",105,106,18,OXIDE,.6)
	letter("泉林",145,274,20,INK,1.04)
	letter("懸渠",559,64,20,INK,1.45)
	letter("鳴風樓",1081,102,20,INK,2.1)
	letter("渡口",501,193,20,INK,1.14)
	letter("鹽鏡灘",352,481,20,INK,2.93)
	letter("大輪井",805,463,20,INK,3.04)
	seal(70,224,1.01)
	seal(1110,459,3.25)
	route = sampled([[775,377],[708,354],[625,336],[582,333],[564,327],[563,313],[561,293]],.023)
	# Faint footpaths are on the support. The last, short return is drawn separately.
	pen([[543,290],[408,293],[307,286],[232,256],[201,181],[292,126],[425,126]],7,"side",OXIDE,.55,1.25,1.04,.66)
	pen([[404,124],[679,128],[866,146],[952,170]],7,"side",OXIDE,.56,2.15,.42,.71)
	pen([[967,170],[998,211],[1014,282],[995,320],[950,342]],8,"side",OXIDE,.73,2.51,.50,.61)
	pen([[953,341],[920,351],[891,365],[840,376],[812,387]],6,"side",OXIDE,.8,2.96,.28,.58)
	# The trapdoor and short ladder indicate the vertical part of the shortcut.
	for i in 4:
		line(560,300+i*8,578,300+i*8,2.7,INK,.77,4.14-i*.036)
	line(577,330,577,299,2.8,INK,.85,3.98)
	pen([[742,357],[654,340],[617,338],[570,335]],5.,"side",SILT,.67,3.74,.44,.67)
	line(564,294,583,280,6.,INK,.90,4.18)

func coord(x: float, y: float, depth: float) -> Vector3:
	return Vector3((x-600.)*S,(273.-y)*S,depth)

func sampled(points: Array, depth: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in points.size()-1:
		var a: Array = points[maxi(i-1,0)]
		var b: Array = points[i]
		var c: Array = points[i+1]
		var d: Array = points[mini(i+2,points.size()-1)]
		var v := Vector2(b[0],b[1])
		var w := Vector2(c[0],c[1])
		for j in 8:
			var p := v.cubic_interpolate(w,Vector2(a[0],a[1]),Vector2(d[0],d[1]),j/8.)
			pts.append(coord(p.x,p.y,depth))
	pts.append(coord(points[-1][0],points[-1][1],depth))
	return pts

func pen(points: Array, width: float, style: String, pigment: String, strength: float, start: float, duration:=.48, wet:=-1.) -> void:
	var brush := Brush.new()
	var path := sampled(points,.009+.000032*idx)
	var len := 0.
	for i in range(1,path.size()):len += path[i].distance_to(path[i-1])
	var options := {"style":style,"tint":Color(pigment),"opacity":strength,"seed":idx*72+78}
	if wet>=0: options.water = wet
	if not brush.ribbon(frame,path,N,clampf(width*S,len/37.,len*.75),options):
		push_error("Bad painted path "+str(points))
		return
	brush.mesh_node().material_override.render_priority = mini(105,-98+idx)
	strokes.append([brush,start,duration,-1])
	idx+=1

func line(x1:float,y1:float,x2:float,y2:float,w:float,tone:String,alpha:float,begin:float) -> void:
	pen([[x1,y1],[x2,y2]],w,"point",tone,alpha,begin,.34,.63)

func letter(s:String,x:float,y:float,size_px:int,tone:String,begin:float) -> void:
	var word := Label3D.new()
	word.text = s
	word.font = font
	word.font_size = size_px*3
	word.pixel_size = S/3.
	word.line_spacing = -4
	word.outline_size = 0
	word.position = coord(x,y,.026)
	word.modulate = Color(tone)
	word.shaded = false
	word.render_priority = 124
	word.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.add_child(word)
	stamps.append([word,begin])

func seal(x: float,y: float,begin: float) -> void:
	pen([[x-18,y],[x+18,y]],30,"scuff",OXIDE,1.,begin,.17,.89)
	letter("渡",x,y,19,"fff0c8",begin+.10)

func inkscape() -> void:
	# Several hill shoulders receding behind the aqueduct. Keep the centre light.
	for j in 6:
		var x := 167.+j*146.+sin(j*3.71)*28.
		var y := 117.+sin(j*2.7+.3)*46.
		pen([[x-22,y+76],[x+53,y+6],[x+98,y-5],[x+164,y+54]],
			73.,"wash",MIST,.18+.025*(j%3),.15+.09*j,.85)
		pen([[x+68,y-23],[x+56,y+8],[x+38,y+34],[x+11,y+74]],
			32.,"side",SILT,.17,.26+.093*j,.7)
		pen([[x+71,y-22],[x+87,y-13],[x+103,y+28],[x+143,y+49]],12.,"scuff",SILT,.37,.31+.084*j,.6,.35)
	# A broken bank and its cool underside.
	pen([[66,383],[235,440],[315,415],[456,388],[598,402],[743,415],[938,391],[1108,340]],
		113.,"wash",MIST,.33,0.,1.76)
	pen([[81,388],[249,430],[422,401],[619,408],[794,423],[1023,367],[1120,357]],34.,"side",SILT,.25,.3,1.46)
	pen([[95,376],[245,398],[375,371],[575,371],[701,389],[866,395],[1055,351]],26.,"wash",MIST,.21,.56,1.58)
	for i in 16:
		var x := rng.randf_range(105.,998.)
		var y := rng.randf_range(365.,466.)
		line(x,y,x+rng.randf_range(31.,139.),y+rng.randf_range(-4.,3.),rng.randf_range(1.,6.),MIST,rng.randf_range(.24,.57),.47+i*.10)
	for j in 4:
		var x := 690.+j*26.
		var y := 52.+11.*sin(j*3.8)
		line(x-9,y-3,x+1,y+3,3.,INK,.68,.69+j*.05)
		line(x,y+3,x+8,y-5,2.,INK,.78,.72+j*.05)

func village() -> void:
	pen([[363,279],[425,256],[510,265],[570,257],[652,290]],58.,"wash",OCHRE,.43,.50,.96)
	pen([[329,277],[438,271],[537,286],[620,275],[669,294]],14.,"side",INK,.63,.95,.8)
	for i in 3:
		var x: float = [440.,489.,537.][i]
		var y := 258.+cos(2.4*i)*10.
		var t := .61+i*.12
		line(x-18,y+20,x-18,y-16,6.,INK,.92,t)
		line(x+13,y-14,x+12,y+23,4.,INK,.72,t)
		line(x-16,y-10,x+12,y-11,4.,INK,.88,t+.12)
		pen([[x-30,y-8],[x-8,y-25],[x+24,y-11]],11.,"side",INK,.97,t+.07,.25,.61)
		pen([[x-6,y-3],[x+5,y+15]],12.,"side",OXIDE,.94,t+.22)
	pen([[508,314],[549,320],[586,313]],10.,"side",INK,.88,1.14)
	line(548,318,548,272,4.,INK,.91,1.24)
	pen([[553,278],[570,303]],22.,"side",OXIDE,.79,1.37)
	for i in 3:line(468.+i*17,325.+i*6,557.+14*i,327.+i*6,3.,MIST,.75,1.37+i*.06)

func grove() -> void:
	pen([[133,253],[179,196],[199,198],[246,174],[324,227]],84.,"wash",SILT,.62,.48,.60)
	pen([[141,254],[186,190],[263,173],[311,209]],31.,"side",INK,.61,.71,.42)
	for i in 8:
		var x := 157.+i*18.
		var y := 199.+18.*cos(i*1.1)
		var h := rng.randf_range(61.,129.)
		var t := .47+.068*i
		pen([[x,y+32],[x+2,y-h*.47],[x-10,y-h]],7.,"point",INK,.88,t,.39,.39)
		for j in 3:
			var f := 1.-.24*j
			var w := rng.randf_range(14.,21.)+j*5.
			pen([[x-8,y-h*f],[x-w,y-h*f+23.+sin(i*1.65+j)*8.]],14.,"side",INK,.74,t+.06*j,.19)
			pen([[x-9,y-h*f],[x+w*.8,y-h*f+25]],14.,"side",SILT,.91,t+.07*j,.22)
	for i in 10:
		var x := 173.+rng.randf_range(-32.,62.)
		var h := rng.randf_range(18.,77.)
		pen([[x,200],[x+5,213],[x-3,210+h]],3.5,"point",SILT,.65,1.03+.03*i,.30,.57)
	pen([[111,300],[186,279],[266,295],[342,278]],19.,"scuff",SILT,.65,1.36)

func aqueduct() -> void:
	pen([[253,162],[393,113],[600,116],[766,135],[897,141],[952,156]],19.,"side",SILT,.8,1.18,.88,.53)
	pen([[273,146],[403,102],[584,106],[786,117],[947,149]],9.,"point",INK,.86,1.24,1.07,.58)
	for i in 8:
		var x := 343.+81.*i
		var y := 111.+pow((x-495.)/427.,2.)*37.
		line(x,y-6,x-3,y+75.+9.*(i%3),8.,SILT,.72,1.38+.08*i)
		line(x-6,y+58.+7*(i%3),x+1,y+7,4.,INK,.48,1.48+.08*i)
		pen([[x-2,y+52],[x+23,y+16],[x+56,y+15],[x+80,y+54]],7.,"side",SILT,.67,1.4+.08*i,.37,.45)

func bell_tower() -> void:
	pen([[870,288],[928,209],[1020,204],[1116,274]],107.,"wash",MIST,.29,1.28,.63)
	pen([[1133,329],[1037,281],[966,291],[892,327]],65.,"side",SILT,.55,1.73,.58)
	for i in 3:
		var y := 136.+47.*i
		var w := 44.+i*12.
		var t := 1.86-i*.15
		line(955.-w*.6,y+49,955.-w*.58,y,10.,INK,.89,t)
		line(955.+w*.6,y+46,955.+w*.6,y,10.,INK,.88,t)
		pen([[955.-w-12,y-8],[955.-w*.60,y-8],[955.,y-20],[955.+w*.60,y-8],[955.+w+16,y-11]],16.,"side",INK,.98,t+.08,.28,.59)
		line(955.-w-.8,y+5,955.+w,y+5,6.,OXIDE,.93,t+.18)
		pen([[955.-w*.6,y+44],[955.-w*.62,y-8]],6.,"side",INK,.87,t+.09)
		pen([[955.+w*.6,y+44],[955.+w*.59,y-8]],6.,"side",INK,.89,t+.1)
		pen([[953,y+9],[951,y+35]],23.,"side",OCHRE,.82,t+.05)
	line(955,134,955,74,7.,INK,1.,2.05)
	pen([[1034,287],[1056,206],[1096,164],[1126,216],[1155,290]],33.,"scuff",INK,.53,2.08)

func mirror_pools() -> void:
	for i in 4:
		var x := 210.+110.*i
		var y := 406.+13.*cos(i*2.7)
		pen([[x-12,y+7],[x+97,y+10]],21.,"side",MIST,.43,2.38+.1*i)
		pen([[x-4,y],[x+48,y-21],[x+91,y+1]],10.,"side",SILT,.62,2.45+.12*i)
		line(x+47,y-22,x+97,y+5,7.,OCHRE,.7,2.46+.1*i)
		line(x-7,y+16,x+111,y+17,4.,MIST,.79,2.63+.1*i)

func wheel() -> void:
	pen([[728,370],[775,412],[883,373]],45.,"wash",INK,.74,2.34)
	line(733,408,864,407,10.,INK,.88,2.53)
	for k in 2:
		var points := []
		for i in 14:
			var a := PI-.18+i/12.*TAU
			var r := 79.-k*12.
			points.append([802.+r*cos(a),333.+r*sin(a)])
		pen(points,10.-k*4.,"side",INK,.99,2.42+k*.09,.60,.65)
	for i in 8:
		var a := TAU*i/8.
		var x := cos(a)
		var y := sin(a)
		var t := 2.45+.033*i
		line(802,333,802+75*x,333+75*y,8.,INK,.93,t)
		pen([[802+75*x,333+75*y],[802+95*x,333+95*y]],14.,"scuff",OXIDE,.94,t+.13,.27,.68)
	pen([[790,332],[819,333]],18.,"side",OXIDE,.98,2.9)
	pen([[667,366],[730,350],[808,371],[893,360]],9.,"side",SILT,.91,2.74)
	pen([[733,387],[789,382],[865,391]],7.,"point",SILT,.80,2.81)

func brush_route(width: float, config: Dictionary) -> Brush:
	var brush := Brush.new()
	if not brush.ribbon(frame,route,N,width,config):
		push_error("Return stroke")
	brush.mesh_node().material_override.render_priority = 118
	return brush

func pose(t: float, brush: Brush, visibility: float) -> void:
	for item in strokes:
		var u:float = (t-item[1])/item[2]
		var phase := 0 if u<=0. else (2 if u>=1.7 else 1)
		if phase==1 or item[3]!=phase:
			item[0].seek(clampf(u,0.,1.),smoothstep(.15,1.7,u))
			item[3] = phase
	for pair in stamps:
		pair[0].modulate.a = smoothstep(pair[1],pair[1]+.28,t)
	brush.seek(smoothstep(3.43,4.27,t),smoothstep(3.74,4.61,t),visibility)
