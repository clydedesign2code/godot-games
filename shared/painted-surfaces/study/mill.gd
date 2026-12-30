extends Node3D
const Paint = preload("res://addons/painted_surfaces/paint.gd")
const WHEEL = preload("res://models/wheel.glb")
const BENCH = preload("res://models/bench.glb")
const FAMILY := {
	"Oak":"wood", "Rim":"dark", "Iron":"metal", "Paddle":"deck", "Pin":"accent",
	"Stone":"stone", "Brass":"lamp", "Timber":"timber", "Sunlit":"deck", "Enamel":"roof",
}
const PAPER := {"gold":"ffdda1","rose":"f9b9b8","blue":"83dae0","ink":"efecdc","source":"d5d9d2"}
var painter := Paint.new()
var wheel: Node3D
var bench: Node3D
var rotor: MeshInstance3D
var sun: DirectionalLight3D
var cam: Camera3D
var env: WorldEnvironment
var total := 0
var blocks: Array[MeshInstance3D] = []
var focal := Vector3.ZERO
var angle := 0.0
var tilt := 0.0

func _ready() -> void:
	env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c9d2d7")
	env.environment.ambient_light_energy = 0.74
	add_child(env)
	sun = DirectionalLight3D.new()
	add_child(sun)
	sun.position = Vector3(3.35,5.1,4.0)
	sun.look_at(Vector3.ZERO,Vector3.UP)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.85
	sun.shadow_bias = 0.034
	sun.shadow_normal_bias = 0.78
	sun.directional_shadow_max_distance = 23.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.2
	cam.far = 30.0
	add_child(cam)
	wheel = WHEEL.instantiate()
	add_child(wheel)
	wheel.position = Vector3(-1.07,0.0,-0.25)
	rotor = wheel.find_child("Rotor", true, false)
	bench = BENCH.instantiate()
	add_child(bench)
	bench.position = Vector3(1.63,0.0,0.52)
	bench.rotation.y = -0.2
	stage()
	bind_set()
	look("gold","veil")
	view(0)

func stage() -> void:
	# User-supplied meshes are left intact. The blocks are a separate display stand.
	for i in 12:
		var step := MeshInstance3D.new()
		var slab := BoxMesh.new()
		slab.size = Vector3(0.567,0.47,3.8)
		var stock := StandardMaterial3D.new()
		stock.albedo_color = Color("c19373") if (i%2==0) else Color("be9073")
		slab.material = stock
		step.mesh = slab
		step.position = Vector3(-3.163+0.575*i,-0.236,-0.096)
		add_child(step)
		blocks.append(step)

func bind_set() -> void:
	painter.set_key(sun)
	total = painter.bind_tree(wheel,FAMILY) + painter.bind_tree(bench,FAMILY)
	for i in blocks.size():
		if not painter.attach(blocks[i],"ground",0,{"offset":float(i)*0.43}):
			push_error("step")
	print("MILL_SLOTS=",total)

func look(scheme: String, medium: String) -> void:
	if not painter.select(scheme,medium):
		push_error("Unknown paint")
	env.environment.background_color = Color(PAPER[scheme])

func set_time(t: float) -> void:
	rotor.rotation.z = t * -0.53

func view(which: int, yaw := 0.0) -> void:
	match which:
		0:
			focal = Vector3(-0.02,1.255,0.0)
			cam.size = 4.91
			angle = 17.0
			tilt = 15.0
		1:
			focal = Vector3(-1.07,1.59,0.14)
			cam.size = 2.65
			angle = -28.0
			tilt = 8.0
		2:
			focal = Vector3(1.59,0.43,0.39)
			cam.size = 1.38
			angle = 19.0
			tilt = 20.0
		3:
			focal = Vector3(-1.07,1.64,0.45)
			cam.size = 1.28
			angle = 5.0
			tilt = 19.0
	swing(yaw)

func swing(yaw: float) -> void:
	cam.position = focal+Vector3.BACK.rotated(Vector3.RIGHT,-deg_to_rad(tilt)).rotated(Vector3.UP,deg_to_rad(angle+yaw))*11.0
	cam.look_at(focal, Vector3.UP)
	cam.current = true
