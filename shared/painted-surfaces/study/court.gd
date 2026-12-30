extends Node3D
## A small courtyard. No GLB, images, fonts or external game dependencies.
const Paint = preload("res://addons/painted_surfaces/paint.gd")
const STUDY := {
	"wall":["aa7970","f9d59f"], "wood":["295155","518d82"],
	"dark":["1b303a","375050"], "timber":["5e3a38","b66840"],
	"metal":["393944","937762"], "accent":["9a4331","eb8e46"],
	"roof":["893b34","e47842"], "lamp":["995935","eebd61"],
	"leaf":["204942","819547"], "deck":["835443","eba66b"],
	"ground":["ac8173","f1c89d"], "frost":["8c9587","d4cfad"],
	"stone":["625054","c79a74"], "signal":["752d22","c14820"],
	"paper":["bd9676","fff1c6"],
}
var painter := Paint.new()
var wall: MeshInstance3D
var post: MeshInstance3D
var spray_origin := Vector3(0.1,0.64,0.52)
var target := Vector3(-0.88,0.74,0.0)
var brush: Node3D
var tips := {}
var tip_name := "round"
var flick_strength := 0.52
var rest := 0.0
var active: Node
var cam: Camera3D
var sun: DirectionalLight3D
var rng := RandomNumberGenerator.new()
var stocks := {}
var aabb_min := Vector3.INF
var center := Vector3(-0.10,1.08,0.1)
var eye := 17.0
var pitch := 10.0
var zoom := 2.52

func _ready() -> void:
	rng.seed = 477
	painter.define_palette(STUDY)
	painter.select("custom","watercolour",{"brush_alpha":0.55,"feather":0.33,"stroke_size":0.8})
	sun = DirectionalLight3D.new()
	add_child(sun)
	sun.position = Vector3(3.35,5.1,6.0)
	sun.look_at(Vector3.ZERO,Vector3.UP)
	sun.light_energy = 1.0
	sun.shadow_opacity = 0.76
	sun.shadow_enabled = true
	painter.set_key(sun)
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 0.42
	sun.directional_shadow_max_distance = 23.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	cam = Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.3
	cam.far = 18.0
	view(0)
	yard()
	window()
	pail()
	green()
	dapple()
	static_marks()

func view(which: int, yaw := 0.0) -> void:
	match which:
		0:
			center = Vector3(-0.09,1.10,0.22)
			zoom = 2.64
			eye = 15.0
			pitch = 12.0
		1:
			center = Vector3(-0.93,0.65,0.20)
			zoom = 1.36
			eye = 8.0
			pitch = 8.0
		2:
			center = Vector3(-0.9,0.678,0.13)
			zoom = 0.94
			eye = 26.0
			pitch = 12.0
		3:
			center = Vector3(-0.67,0.67,0.16)
			zoom = 1.66
			eye = 38.0
			pitch = 19.0
		4:
			center = Vector3(-1.61,0.593,0.52)
			zoom = 0.73
			eye = 12.0
			pitch = 7.0
		5:
			center = Vector3(-1.11,0.425,0.03)
			zoom = 0.620
			eye = 8.0
			pitch = 7.0
		6:
			center = Vector3(-0.9,0.70,0.0)
			zoom = 1.54
			eye = 0.0
			pitch = 0.0
	swing(yaw)

func swing(yaw: float) -> void:
	cam.position = center+Vector3.BACK.rotated(Vector3.RIGHT,-deg_to_rad(pitch)).rotated(Vector3.UP,deg_to_rad(eye+yaw))*8.0
	cam.look_at(center, Vector3.UP)
	cam.size = zoom
	cam.current = true

func assign(mesh: Mesh, role: String, pos: Vector3, parent: Node = self, mapping := "local", settings := {}) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	parent.add_child(n)
	n.position = pos
	if not stocks.has(role):
		var base := StandardMaterial3D.new()
		base.albedo_color = Color(STUDY[role][1])
		base.resource_name = "finish_" + role
		stocks[role] = base
	n.set_surface_override_material(0,stocks[role])
	if not painter.attach(n,role,0,{"offset":rng.randf_range(0,20)}.merged(settings,true),mapping):
		push_error("Cannot bind " + role)
	return n

func box(role: String, size: Vector3, pos: Vector3, parent: Node = self, settings := {}) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return assign(m,role,pos,parent,"auto",settings)

func cyl(role: String, radius: float, base: float, h: float, pos: Vector3, count:=18, parent: Node = self) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.height = h
	m.top_radius = radius
	m.bottom_radius = base
	m.radial_segments = count
	m.rings = 1
	return assign(m,role,pos,parent)

func stick(role: String, a: Vector3, b: Vector3, radius:=0.01, parent: Node = self) -> MeshInstance3D:
	var rod := cyl(role,radius,radius,a.distance_to(b),(a+b)*0.5,8,parent)
	rod.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	return rod

func yard() -> void:
	wall = box("wall", Vector3(6.6,4.0,0.22),Vector3(0.62,1.91,-0.11),self,{"strength":0.62})
	wall.name = "ApricotLime"
	box("wall",Vector3(0.20,4.0,4.0),Vector3(-2.39,1.91,1.9))
	box("dark",Vector3(0.77,3.8,0.32),Vector3(-2.0,1.89,0.16))
	for i in 6:
		box("wood",Vector3(0.105,3.8,0.048),Vector3(-2.24+i*0.111,1.89,0.33))
	post = box("wood",Vector3(0.445,3.62,0.46),Vector3(-1.63,1.95,0.28))
	post.name = "TealPier"
	box("dark",Vector3(0.475,0.045,0.492),Vector3(-1.63,0.272,0.28))
	box("stone",Vector3(0.54,0.205,0.60),Vector3(-1.63,0.103,0.28))
	box("frost",Vector3(0.50,0.042,0.559),Vector3(-1.63,0.224,0.28))
	box("deck",Vector3(0.466,0.035,0.48),Vector3(-1.63,2.16,0.28))
	box("timber",Vector3(0.49,0.068,0.51),Vector3(-1.63,2.21,0.28))
	box("stone",Vector3(5.5,0.098,0.09),Vector3(1.34,0.052,0.038))
	box("ground",Vector3(5.5,0.032,0.12),Vector3(1.34,0.119,0.041))
	box("stone",Vector3(9.2,0.25,4.0),Vector3(0,-0.15,1.9))
	for j in 5:
		for i in 8:
			var n := box(["ground","ground","stone","ground","frost","ground","stone"][(i+j*3)%7],
				Vector3(0.993,0.112,0.64), Vector3(-3.73+i+0.38*(j%2),-0.056,0.291+j*0.65))
			n.rotation.y = rng.randf_range(-0.004,0.004)
	box("timber",Vector3(5.4,0.15,0.28),Vector3(1.3,2.72,0.10))
	for i in 7:
		box("dark",Vector3(0.095,0.162,0.61),Vector3(-1.14+i*0.66,2.85,0.25))

func window() -> void:
	box("dark",Vector3(2.16,1.60,0.074),Vector3(1.215,1.705,0.038))
	box("metal",Vector3(1.14,1.39,0.09),Vector3(1.50,1.70,0.056))
	for i in 2:
		for j in 3:
			box("wood",Vector3(0.42,0.401,0.034),Vector3(1.175+i*0.48,1.235+j*0.453,0.102))
	for x in [0.19,1.0,2.245]:
		box("wood",Vector3(0.096,1.58,0.175),Vector3(x,1.705,0.109))
	for y in [0.959,2.448]:
		box("wood",Vector3(2.23,0.100,0.179),Vector3(1.21,y,0.111))
	box("timber",Vector3(2.385,0.115,0.524),Vector3(1.21,0.846,0.257))
	box("deck",Vector3(2.44,0.047,0.558),Vector3(1.21,0.924,0.274))
	for x in [0.34,2.08]:
		box("timber",Vector3(0.10,0.246,0.142),Vector3(x,0.69,0.062))
		stick("timber",Vector3(x,0.607,0.13),Vector3(x,0.822,0.278),0.041)
	for x in [0.217,0.931,1.969]:
		box("dark",Vector3(0.071,1.309,0.115),Vector3(x,1.714,0.223))
	for i in 12:
		var s := box("wood",Vector3(0.663,0.091,0.058),Vector3(0.578,1.102+i*0.1085,0.211))
		s.rotation.x = deg_to_rad(-22)
	for y in [1.12,2.197]:
		box("metal",Vector3(0.20,0.049,0.049),Vector3(0.231,y,0.258))
	box("dark",Vector3(0.032,1.352,0.083),Vector3(1.466,1.714,0.185))
	for y in [1.46,1.911]:
		box("dark",Vector3(1.029,0.029,0.079),Vector3(1.457,y,0.185))

func pail() -> void:
	var kettle := Vector3(0.078,0.0,0.567)
	cyl("accent",0.185,0.145,0.302,kettle+Vector3.UP*0.162,24)
	cyl("signal",0.191,0.187,0.022,kettle+Vector3.UP*0.296,24)
	cyl("dark",0.181,0.180,0.011,kettle+Vector3.UP*0.316,24)
	cyl("wood",0.166,0.166,0.009,kettle+Vector3.UP*0.322,24)
	cyl("metal",0.151,0.15,0.025,kettle+Vector3.UP*0.018,24)
	for i in 10:
		var a := PI*i/10.0
		var b := PI*(i+1)/10.0
		stick("dark",kettle+Vector3(cos(a)*0.193,0.233+sin(a)*0.204,-0.04*sin(a)),
			kettle+Vector3(cos(b)*0.193,0.233+sin(b)*0.204,-0.04*sin(b)),0.006)
	brush = Node3D.new()
	add_child(brush)
	brush.position = kettle+Vector3(-0.063,0.33,0.015)
	brush.rotation.z = 0.46
	rest = brush.rotation.z
	cyl("deck",0.011,0.015,0.246,Vector3(0,0.087,0),12,brush)
	for kind in ["bristle","round","flat","mop"]:
		var tip := Node3D.new()
		tip.name = kind
		brush.add_child(tip)
		tips[kind] = tip
		match kind:
			"round":
				cyl("metal",0.023,0.016,0.066,Vector3(0,0.222,0),14,tip)
				cyl("paper",0.023,0.021,0.051,Vector3(0,0.278,0),14,tip)
				cyl("wood",0.003,0.023,0.042,Vector3(0,0.321,0),14,tip)
			"bristle":
				box("deck",Vector3(0.030,0.152,0.031),Vector3(0,0.257,0),tip)
				for k in 6:
					box("paper",Vector3(0.044,0.011,0.024),Vector3(-0.032,0.252+0.014*k,0),tip)
					box("wood",Vector3(0.014,0.011,0.024),Vector3(-0.057,0.252+0.014*k,0),tip)
			"flat":
				box("metal",Vector3(0.071,0.062,0.018),Vector3(0,0.219,0),tip)
				box("paper",Vector3(0.068,0.054,0.016),Vector3(0,0.277,0),tip)
				for k in 5:
					var dy := 0.004*sin(k*2.7)
					box("wood",Vector3(0.013,0.029+dy,0.016),Vector3(0.014*(k-2),0.317+dy/2.0,0),tip)
			"mop":
				cyl("metal",0.032,0.012,0.052,Vector3(0,0.219,0),14,tip)
				cyl("paper",0.041,0.030,0.064,Vector3(0,0.27,0),14,tip)
				cyl("wood",0.028,0.041,0.036,Vector3(0,0.316,0),14,tip)
				cyl("wood",0.009,0.028,0.015,Vector3(0,0.3395,0),14,tip)
	tool("round")
	stick("timber",kettle+Vector3(0.05,0.25,-0.088),kettle+Vector3(0.183,0.74,-0.082),0.013)

func tool(which: String, width_scale:=1.0) -> void:
	tip_name = which
	for k in tips:
		tips[k].visible = k==which
	var tip: Node3D = tips[which]
	if which=="bristle":
		tip.scale = Vector3(1,width_scale,1)
		tip.position.y = 0.181*(1-width_scale)
		# Keep the root of the brush attached to its handle.
	elif which=="flat":
		tip.scale = Vector3(width_scale,1,1)
	else:
		tip.scale = Vector3(width_scale,1,width_scale)

func plant(pos: Vector3, scale_m: float) -> void:
	var pot := Node3D.new()
	add_child(pot)
	pot.position = pos
	pot.scale = Vector3.ONE*scale_m
	cyl("roof",0.161,0.108,0.223,Vector3(0,0.118,0),14,pot)
	cyl("accent",0.173,0.171,0.041,Vector3(0,0.215,0),14,pot)
	cyl("dark",0.147,0.142,0.014,Vector3(0,0.235,0),14,pot)
	for i in 10:
		var a := i*2.39
		var h := rng.randf_range(0.16,0.42)
		var d := rng.randf_range(0.06,0.22)
		var base := Vector3(0,0.228,0)
		var end := Vector3(d*cos(a),0.23+h,d*sin(a))
		var leaf := SphereMesh.new()
		leaf.radius = 0.038
		leaf.height = base.distance_to(end)
		leaf.radial_segments = 6
		leaf.rings = 3
		var blade := assign(leaf, "leaf" if i%4!=0 else "wood", (base+end)*0.5,pot)
		blade.quaternion = Quaternion(Vector3.UP,(end-base).normalized())

func green() -> void:
	plant(Vector3(0.675,0.948,0.39),0.86)
	plant(Vector3(1.715,0.947,0.337),0.68)
	plant(Vector3(1.462,0,0.389),1.53)
	plant(Vector3(1.951,0,0.461),1.02)
	for i in 11:
		var pebble := SphereMesh.new()
		pebble.radius = rng.randf_range(0.011,0.032)
		pebble.height = pebble.radius*1.05
		pebble.radial_segments = 6
		pebble.rings = 2
		assign(pebble,"stone",Vector3(rng.randf_range(-1.37,-0.96),0.002,rng.randf_range(0.10,0.22)))

func dapple() -> void:
	# The canopy is out of shot. Only directional shadows fall on the study.
	var cluster := MultiMeshInstance3D.new()
	cluster.multimesh = MultiMesh.new()
	cluster.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var leaf := SphereMesh.new()
	leaf.radius = 0.045
	leaf.height = 0.26
	leaf.radial_segments = 6
	leaf.rings = 3
	cluster.multimesh.mesh = leaf
	cluster.multimesh.instance_count = 164
	cluster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(cluster)
	for i in 164:
		var n := float(i)/164.0
		var p := Vector3(-1.95+n*4.12+rng.randfn(0.0,0.264),2.27+0.37*sin(n*PI*2.15+0.24)+rng.randfn(0.0,0.254),0)
		p.y = maxf(1.81,p.y)
		p += sun.position*0.39
		var b := Basis(Vector3.BACK,rng.randf_range(0.11,2.56))
		cluster.multimesh.set_instance_transform(i,Transform3D(b,p))

func static_marks(density := 1.0, post_density := -1.0) -> void:
	var fleck := painter.place(post,0,Vector3(0.028,-1.407,0.23),Vector3.BACK,Vector2(0.486,0.417),
		{"brush":"round","force":0.49,"opacity":0.62,"load":0.63,"tint":Color("eac48b"),"angle":53.0,"seed":45,"density":density if post_density<0 else post_density})
	var dust := painter.place(wall,0,Vector3(-1.745,-1.604,0.11),Vector3.BACK,Vector2(0.87,0.61),
		{"brush":"bristle","force":0.56,"opacity":0.58,"load":0.79,"tint":Color("96503b"),"angle":19.0,"seed":916,"density":density})
	print("ACCENTS ",fleck.points.size()," / ",dust.points.size())

const PATCH := Vector2(1.0,0.73)

func ink_spec(tool: String, force_value: float, damp: float, variation: int, fill: float,
		reach: float, opacity: float, density: float, width_scale: float) -> Dictionary:
	return {"brush":tool,"force":force_value,"damp":damp,"opacity":opacity,"density":density,
		"width_scale":width_scale,"load":fill,"reach":reach,"angle":158.0,
		"tint":Color("196262"),"seed":variation}

func flick(tool: String, force_value: float, damp: float, manual:=false, variation:=74,
		fill:=0.72, reach:=0.5, opacity:=0.73, density:=1.0, width_scale:=1.0) -> void:
	launch(ink_spec(tool,force_value,damp,variation,fill,reach,opacity,density,width_scale),manual)

func launch(options: Dictionary, manual:=true, prepared: Paint.Spatter.Impression=null) -> void:
	var tool_name: String = options.brush
	var force_value: float = options.force
	tool(tool_name,options.width_scale)
	flick_strength = force_value
	brush.rotation.z = rest+0.32+0.45*force_value
	# Use the actual scaled brush head. A flat edge emits across its face.
	# A pointed round releases close to its tip, even with a wide belly.
	var head: Node3D = tips[tool_name]
	var lip: Vector3 = {"bristle":Vector3(-0.064,0.287,0),"round":Vector3(0,0.342,0),
		"flat":Vector3(0,0.331,0),"mop":Vector3(0,0.341,0)}[tool_name]
	var chord: Vector3 = {"bristle":Vector3(0,0.081,0),"round":Vector3(0.006,0,0),
		"flat":Vector3(0.069,0,0),"mop":Vector3(0.029,0,0)}[tool_name]
	spray_origin = head.to_global(lip)
	var source := wall.to_local(spray_origin)
	var span := wall.to_local(head.to_global(lip+chord))-source
	active = painter.spray(wall,0,source,wall.to_local(target),Vector3.BACK,PATCH,
		options,manual,0.66,0.72,prepared,span)
	if active == null:
		push_error("Cannot launch")

func pose(t: float) -> void:
	var power := 0.32+0.45*flick_strength
	if t < 0:
		brush.rotation.z = rest-0.22*smoothstep(-0.32,-0.16,t)+(0.22+power)*smoothstep(-0.16,0.0,t)
	else:
		brush.rotation.z = rest+power*(1.0-smoothstep(0.0,0.36,t))+0.047*sin(t*24.0)*exp(-6.0*t)
		if t >= 0.60:
			brush.rotation.z = rest
	if is_instance_valid(active):
		active.sample(maxf(t,0.0))
