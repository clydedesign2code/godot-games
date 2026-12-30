extends Node3D
## Motion sources for the experiments. Positions are metres. Positive z faces the viewer.
const Brush = preload("res://addons/painted_surfaces/brush.gd")
const GLYPH = preload("res://wheel_sign.gdshader")
const START_X := -.58
const SKID_LENGTH := .86
const BRAKE := .64
const STOP := 1.17
const AXLE := .306
const RADIUS := .164
const LANE := 1.72
const START_RAD := PI
const SWEEP := 2.07
var court
var whisk: Node3D
var bristles: Node3D
var marking: ShaderMaterial
var cart: Node3D
var body: Node3D
var wheels := []
var cord: Node3D
var flakes: MultiMeshInstance3D
var mote_data := []
var width_scale := 1.0

func setup(room: Node3D, section: int) -> void:
	court = room
	if section==2:
		inscription()
		duster()
		motes()
	if section==3:
		trolley()
		motes()

func branch(parent: Node3D, pos:=Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = pos
	return n

# A faded waterwheel with eight paddles above two shallow waves.
func inscription() -> void:
	var badge := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(.82015,.349)
	badge.mesh = quad
	badge.position = Vector3(-.704,.967,.0012)
	marking = ShaderMaterial.new()
	marking.shader = GLYPH
	marking.set_shader_parameter("fibres",Brush.FIELD)
	badge.material_override = marking
	badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(badge)

func duster() -> void:
	whisk = branch(self)
	bristles = branch(whisk)
	# Tufts meet the wall at z = 0. The socket and bamboo grip tilt away.
	court.stick("timber", Vector3(.055,-.008,.111),Vector3(.34,-.065,.51),.019,whisk)
	for i in [0.,.061,.12,.89]:
		var a := Vector3(.055,-.008,.111).lerp(Vector3(.34,-.065,.51),i)
		var d := Vector3(.019,-.004,.026)
		court.stick("metal" if i!=.061 else "deck",a,a+d,.0245,whisk)
	court.stick("lamp",Vector3(.34,-.065,.51),Vector3(.352,-.067,.526),.023,whisk)
	var rng := RandomNumberGenerator.new()
	rng.seed = 110
	for i in 19:
		var u := (float(i)-9.)/9.
		var a := Vector3(.067,.030*u,.109)
		var b := Vector3(.012,.065*u,.038)
		var c := Vector3(-.024+.014*u*u+rng.randf_range(-.008,.004),.090*u,.004)
		var tone: String = ["ground","paper","ground","paper","frost","paper"][i%6]
		court.stick(tone,a,b,.011,bristles)
		court.stick(tone,b,c,.0065,bristles)
	court.box("dark",Vector3(.052,.090,.037),Vector3(.064,0,.112),bristles).rotation.y = .59
	court.box("signal",Vector3(.061,.098,.014),Vector3(.069,0,.122),bristles).rotation.y = .59

func motes() -> void:
	var chip := SphereMesh.new()
	chip.radius = .5
	chip.height = 1.0
	chip.radial_segments = 5
	chip.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	chip.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = chip
	batch.instance_count = 45
	flakes = MultiMeshInstance3D.new()
	flakes.multimesh = batch
	flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flakes)
	var rng := RandomNumberGenerator.new()
	rng.seed = 813
	for i in batch.instance_count:
		var f := rng.randf_range(.27,.96)
		if cart!=null:
			mote_data.append([BRAKE+.38*f,0.0,0.0,rng.randf_range(.135,.39),
				Vector3(rng.randf_range(-1.3,-.24),rng.randf_range(.43,1.77),rng.randf_range(.008,.22)),
				rng.randf_range(.004,.023)])
			batch.set_instance_color(i,Color(["7f4532","995338","f1bb73","603527"][i%4]))
			continue
		mote_data.append([.28+.965*f,smoothstep(0.,1.,f),rng.randf_range(-.081,.075),
			rng.randf_range(.14,.55),Vector3(rng.randf_range(.18,.37),rng.randf_range(-.13,.53),rng.randf_range(.10,.52)),
			rng.randf_range(.003,.010)])
		batch.set_instance_color(i,Color(["b46c46","fcdd9f","fff2c9","c38357"][i%4]))

func tip(u: float) -> Vector3:
	return Vector3(-1.186+.956*u,.843+.149*u+.083*4.*u*(1.-u),0.)

func set_size(scale_m: float) -> void:
	width_scale = scale_m
	bristles.scale.y = scale_m
	marking.set_shader_parameter("width",scale_m)

func dust(t: float, u: float) -> void:
	var down := smoothstep(.015,.28,t)
	var lift := smoothstep(1.245,1.66,t)
	var h := 1.-down+lift
	whisk.position = tip(u) + Vector3(.012+.23*lift-.13*(1.-down),-.32*h,.28*h+.006)
	whisk.rotation.z = -.56+.31*sin(u*PI)+.17*lift
	whisk.visible = t>.01 and t<1.78
	whisk.scale = Vector3.ONE*maxf(.001,smoothstep(.01,.21,t)*(1.-smoothstep(1.43,1.78,t)))
	marking.set_shader_parameter("wipe",u)
	marking.set_shader_parameter("hold",smoothstep(1.16,1.59,t))
	for i in mote_data.size():
		var m: Array = mote_data[i]
		var elapsed: float = t-m[0]
		var life: float = elapsed/m[3]
		var size: float = .00001
		var point := tip(m[1])+Vector3(0.,m[2]*width_scale,.008)
		if life>0. and life<1.:
			point += m[4]*elapsed + Vector3.DOWN*elapsed*elapsed*.89
			size = maxf(.00001,m[5]*sin(life*PI))
		flakes.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*size),point))

func disk(parent: Node3D, tone: String, radius: float, depth: float, pos:=Vector3.ZERO) -> void:
	court.cyl(tone,radius,radius,depth,pos,24,parent).rotation.x = PI*.5

func trolley() -> void:
	cart = branch(self)
	body = branch(cart,Vector3(0.,.285,0.))
	for k in [-1,1]:
		for side in [-1,1]:
			var wheel := branch(cart,Vector3(AXLE*k,RADIUS,.217*side))
			wheels.append(wheel)
			disk(wheel,"dark",RADIUS,.068)
			disk(wheel,"deck",.14,.074)
			disk(wheel,"timber",.111,.079)
			for i in 4:
				court.box("deck",Vector3(.241,.023,.084),Vector3.ZERO,wheel).rotation.z = i*PI*.25
			disk(wheel,"metal",.062,.096)
			disk(wheel,"lamp",.027,.105)
			court.box("dark",Vector3(.092,.17,.036),Vector3(.302*k,-.079,.217*side),body)
	court.box("wood",Vector3(.974,.062,.51),Vector3(0.,.012,0.),body)
	court.box("dark",Vector3(.94,.036,.530),Vector3(0.,.055,0.),body)
	court.box("timber",Vector3(1.021,.031,.532),Vector3(0.,.089,0.),body)
	for k in [-1,1]:
		court.stick("timber",Vector3(-.432,.036,k*.206),Vector3(-.721,.449,k*.206),.026,body)
		court.stick("metal",Vector3(-.667,.375,k*.206),Vector3(-.692,.410,k*.206),.032,body)
		court.box("lamp",Vector3(.056,.076,.02),Vector3(k*.412,.021,.263),body)
	court.stick("wood",Vector3(-.723,.451,-.256),Vector3(-.723,.451,.256),.035,body)
	parcel(Vector3(-.198,.291,-.011),Vector3(.475,.374,.405),"wood","paper")
	parcel(Vector3(.232,.244,.017),Vector3(.332,.281,.368),"ground","signal")
	parcel(Vector3(-.143,.571,-.01),Vector3(.333,.183,.324),"signal","ground")
	# Wax seal, handle and a small tag swing with the load.
	disk(body,"lamp",.036,.022,Vector3(-.143,.571,.162))
	cord = branch(body,Vector3(.224,.331,.218))
	court.stick("dark",Vector3.ZERO,Vector3(0.,-.080,.008),.006,cord)
	court.box("paper",Vector3(.064,.087,.013),Vector3(0.,-.100,.013),cord)
	disk(cord,"signal",.013,.018,Vector3(0.,-.091,.017))

func parcel(center: Vector3, dims: Vector3, tone: String, band: String) -> void:
	court.box(tone,dims,center,body)
	court.box(band,Vector3(.037,dims.y+.006,dims.z+.010),center,body)
	court.box(band,Vector3(dims.x+.005,.022,dims.z+.006),center+Vector3.UP*.021,body)

func kick() -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in 49:
		var u:=i/48.
		pts.append(Vector3(-AXLE-u*SKID_LENGTH,.017+.404*pow(u,1.48),.247))
	return pts

func toe() -> PackedFloat32Array:
	var weights := PackedFloat32Array()
	for i in 49:
		var u:=i/48.
		weights.append(.070+.930*smoothstep(.17,.79,u))
	return weights

func grit(t: float, alpha: float) -> void:
	flakes.visible = alpha>0.0 and t>BRAKE and t<STOP+.28
	if not flakes.visible:return
	for i in mote_data.size():
		var m: Array = mote_data[i]
		var start := clampf((m[0]-BRAKE)/(STOP-BRAKE),0.,1.)
		var elapsed: float = t-m[0]
		var life: float = elapsed/m[3]
		var size := .00001
		var point := Vector3(START_X+SKID_LENGTH*start*(2.-start),.012,LANE+.248)
		if life>0. and life<1.:
			point += m[4]*elapsed+Vector3.DOWN*elapsed*elapsed*4.8
			size = maxf(.00001,m[5]*sin(life*PI)*alpha)
			if point.y<size*.55:size = .00001
		var basis := Basis(Vector3.BACK,-.43*float(i)).scaled_local(Vector3(size*1.35,size,size*.84))
		flakes.multimesh.set_instance_transform(i,Transform3D(basis,point))

func skim() -> PackedVector3Array:
	return PackedVector3Array([Vector3(START_X,.0016,LANE+.217),Vector3(START_X+SKID_LENGTH,.0016,LANE+.217)])

func skid(t: float) -> float:
	var u := clampf((t-BRAKE)/(STOP-BRAKE),0.,1.)
	var s := u*(2.-u)
	var coasting := minf(0.,t-BRAKE)*2.0*SKID_LENGTH/(STOP-BRAKE)
	cart.position = Vector3(START_X+AXLE+SKID_LENGTH*s+coasting,0.,LANE)
	# Wheels lock after a few centimetres. The body pitches, then the paper tag follows.
	var traveled := coasting+minf(.126,SKID_LENGTH*s)
	for wheel in wheels: wheel.rotation.z = -traveled/RADIUS
	var after := maxf(0.,t-STOP)
	body.rotation.z = -.054*sin(u*PI)*smoothstep(0.,.19,u) +.024*exp(-after*9.)*sin(after*23.)
	cord.rotation.z = .67*sin(u*PI)+.36*exp(-after*5.)*sin(after*17.)
	return s

func ring(radius: float,z: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in 81:
		var a := START_RAD-SWEEP*i/80.
		pts.append(court.to_local(court.rotor.global_position)+Vector3(cos(a)*radius,sin(a)*radius,z))
	return pts

func turn(t: float) -> float:
	var dt := maxf(0.,t-.34)
	var ramp := .55
	var arc := SWEEP*(dt*dt/(2.*ramp) if dt<ramp else dt-.5*ramp)/.86
	court.rotor.rotation.z = -arc
	return clampf(arc/SWEEP,0.,1.)
