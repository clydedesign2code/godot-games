extends Node2D
## Builds a walkable graybox from terrain.json (metroidvania-map-design skill). Generated file.

const TERRAIN_PATH := "res://terrain.json"
const C_SOLID := Color(0.16, 0.15, 0.2)
const C_EDGE := Color(0.27, 0.25, 0.32)
const C_PLAT := Color(0.97, 0.97, 0.97)
const C_LADDER := Color(1.0, 0.8, 0.24)
const C_LIFT := Color(0.35, 0.86, 1.0)
const C_MOVER := Color(1.0, 0.55, 0.2)
const C_GATE := Color(0.92, 0.27, 0.27)
const C_GATE1 := Color(0.88, 0.35, 0.88)
const C_SWITCH := Color(0.35, 0.92, 0.47)
const C_SECRET := Color(0.56, 0.86, 0.78)
const C_REWARD := Color(1.0, 0.84, 0.25)

var T := 40
var W := 0
var H := 0
var rows: Array = []
var changed := {}            # Vector2i -> String, tiles changed while playing
var screen := Vector2i(32, 18)
var gates: Array = []
var gate_open: Array = []
var gate_bodies := {}
var rewards: Array = []      # Vector2i
var got := {}
var start := Vector2i(2, 2)
var slopes: Array = []
var show_secrets := false
var whole_map := false
var player: CharacterBody2D
var cam: Camera2D
var hud: Label


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TERRAIN_PATH))
	T = int(data["tile_px"])
	rows = data["rows"]
	H = rows.size()
	W = String(rows[0]).length()
	screen = Vector2i(int(data["screen_tiles"][0]), int(data["screen_tiles"][1]))
	gates = data.get("gates", [])
	slopes = data.get("slopes", [])
	for g in gates:
		gate_open.append(false)
	for m in data.get("markers", []):
		var p := Vector2i(int(m["tile"][0]), int(m["tile"][1]))
		if m["type"] == "start":
			start = p
		elif m["type"] == "reward":
			rewards.append(p)
	_keys()
	_build_static()
	_build_gates()
	_spawn_player()
	_build_hud()
	if "--selftest" in OS.get_cmdline_user_args():
		_selftest()


func _keys() -> void:
	var extra := {"ui_left": KEY_A, "ui_right": KEY_D, "ui_up": KEY_W, "ui_down": KEY_S}
	for action in extra:
		var ev := InputEventKey.new()
		ev.physical_keycode = extra[action]
		InputMap.action_add_event(action, ev)


func tile(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= W or y >= H:
		return "."
	var p := Vector2i(x, y)
	if changed.has(p):
		return changed[p]
	var r: String = rows[y]
	return r[x]


func tile_at(pos: Vector2) -> String:
	return tile(int(floor(pos.x / T)), int(floor(pos.y / T)))


func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / T)), int(floor(pos.y / T)))


func _rect(body: StaticBody2D, x: float, y: float, w: float, h: float, one_way := false) -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(w, h)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(x + w / 2.0, y + h / 2.0)
	cs.one_way_collision = one_way
	body.add_child(cs)


func _build_static() -> void:
	var body := StaticBody2D.new()
	add_child(body)
	for y in H:
		var r: String = rows[y]
		var x := 0
		while x < W:
			var ch := r[x]
			if ch == "." or ch == "-" or ch == "=":
				var x0 := x
				while x < W and r[x] == ch:
					x += 1
				if ch == ".":
					_rect(body, x0 * T, y * T, (x - x0) * T, T)
				elif ch == "-":
					_rect(body, x0 * T, y * T, (x - x0) * T, 8, true)
				else:
					_rect(body, x0 * T, y * T, (x - x0) * T, T / 2.0)
			else:
				x += 1
	for s in slopes:
		var sx := int(s[0])
		var sy := int(s[1])
		var run := int(s[3])
		var pts := PackedVector2Array()
		if String(s[2]) == "/":
			pts = PackedVector2Array([Vector2((sx - run + 1) * T, (sy + 1) * T), Vector2((sx + 1) * T, (sy + 1) * T), Vector2((sx + 1) * T, sy * T)])
		else:
			pts = PackedVector2Array([Vector2(sx * T, (sy + 1) * T), Vector2((sx + run) * T, (sy + 1) * T), Vector2(sx * T, sy * T)])
		var poly := ConvexPolygonShape2D.new()
		poly.points = pts
		var cs := CollisionShape2D.new()
		cs.shape = poly
		body.add_child(cs)


func _build_gates() -> void:
	for i in gates.size():
		var g: Dictionary = gates[i]
		var style := String(g["style"])
		if style == "gate with step switch" or style == "one-sided door":
			var body := StaticBody2D.new()
			add_child(body)
			var gx := int(g["gate_column"])
			var y0 := int(g["gate_rows"][0])
			var y1 := int(g["gate_rows"][1])
			_rect(body, gx * T, y0 * T, T, (y1 - y0 + 1) * T)
			gate_bodies[i] = body
		elif style == "hidden wall":
			gate_open[i] = true


func open_gate(i: int) -> void:
	if gate_open[i]:
		return
	gate_open[i] = true
	var g: Dictionary = gates[i]
	if gate_bodies.has(i):
		gate_bodies[i].queue_free()
		gate_bodies.erase(i)
		for y in range(int(g["gate_rows"][0]), int(g["gate_rows"][1]) + 1):
			changed[Vector2i(int(g["gate_column"]), y)] = "o"
	elif String(g["style"]) == "kick-down ladder":
		for y in range(int(g["rows"][0]), int(g["rows"][1]) + 1):
			if tile(int(g["column"]), y) == "h":
				changed[Vector2i(int(g["column"]), y)] = "H"
	queue_redraw()


func check_triggers(feet: Vector2) -> void:
	var c := cell_of(feet + Vector2(0, -2))
	for i in gates.size():
		if not gate_open[i]:
			var sw := Vector2i(int(gates[i]["switch_tile"][0]), int(gates[i]["switch_tile"][1]))
			if c.x == sw.x and abs(c.y - sw.y) <= 1:
				open_gate(i)
	for r in rewards:
		if not got.has(r) and abs(c.x - r.x) <= 1 and abs(c.y - r.y) <= 2:
			got[r] = true
			queue_redraw()
	_update_hud()


func _spawn_player() -> void:
	player = CharacterBody2D.new()
	player.set_script(load("res://player.gd"))
	player.world = self
	add_child(player)
	respawn()
	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()


func respawn() -> void:
	var y := start.y
	while y < H - 1 and tile(start.x, y + 1) not in [".", "-", "="]:
		y += 1
	player.global_position = Vector2((start.x + 0.5) * T, (y + 1) * T - 1)
	player.velocity = Vector2.ZERO


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(12, 8)
	hud.add_theme_color_override("font_color", Color(1, 1, 1))
	hud.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud)
	_update_hud()


func _update_hud() -> void:
	var opened := 0
	for o in gate_open:
		if o:
			opened += 1
	hud.text = "Arrows/WASD move  Space jump  Up/Down climb  M map  R restart  H show secrets\nrewards %d/%d   shortcuts open %d/%d" % [got.size(), rewards.size(), opened, gates.size()]


func _process(_delta: float) -> void:
	var view := get_viewport_rect().size
	if whole_map:
		cam.global_position = Vector2(W * T, H * T) / 2.0
		var z: float = min(view.x / (W * T), view.y / (H * T))
		cam.zoom = Vector2(z, z)
	else:
		var sw := screen.x * T
		var sh := screen.y * T
		var p := player.global_position
		cam.global_position = Vector2((floor(p.x / sw) + 0.5) * sw, (floor((p.y - T) / sh) + 0.5) * sh)
		var z2: float = min(view.x / sw, view.y / sh)
		cam.zoom = Vector2(z2, z2)
	if player.global_position.y > (H + 4) * T:
		respawn()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_M:
			whole_map = not whole_map
		elif event.physical_keycode == KEY_R:
			respawn()
		elif event.physical_keycode == KEY_H:
			show_secrets = not show_secrets
			queue_redraw()


func _draw() -> void:
	for y in H:
		var x := 0
		while x < W:
			var ch := tile(x, y)
			if ch == "o":
				x += 1
				continue
			var x0 := x
			while x < W and tile(x, y) == ch:
				x += 1
			var n := x - x0
			match ch:
				".":
					draw_rect(Rect2(x0 * T, y * T, n * T, T), C_SOLID)
				"-":
					draw_rect(Rect2(x0 * T, y * T, n * T, 8), C_PLAT)
				"=":
					draw_rect(Rect2(x0 * T, y * T, n * T, T / 2.0), C_MOVER)
				"H":
					draw_rect(Rect2(x0 * T + 8, y * T, n * T - 16, T), C_LADDER)
					draw_line(Vector2(x0 * T + 8, y * T + T / 2.0), Vector2(x * T - 8, y * T + T / 2.0), C_SOLID, 3)
				"h":
					draw_rect(Rect2(x0 * T + 8, y * T + 4, n * T - 16, T - 8), C_LADDER, false, 2)
				"^":
					draw_rect(Rect2(x0 * T + 6, y * T, n * T - 12, T), Color(C_LIFT, 0.55))
					draw_line(Vector2(x0 * T + 10, y * T + 26), Vector2(x0 * T + T / 2.0, y * T + 10), C_SOLID, 3)
					draw_line(Vector2(x0 * T + T / 2.0, y * T + 10), Vector2(x0 * T + T - 10, y * T + 26), C_SOLID, 3)
				"D":
					draw_rect(Rect2(x0 * T + 6, y * T, n * T - 12, T), C_GATE)
				"d":
					draw_rect(Rect2(x0 * T + 6, y * T, n * T - 12, T), C_GATE1)
				"s":
					draw_rect(Rect2(x0 * T, y * T + T - 10, n * T, 10), C_SWITCH)
				"w":
					draw_rect(Rect2(x0 * T, y * T, n * T, T), C_SOLID)
					if show_secrets:
						draw_rect(Rect2(x0 * T + 6, y * T + 6, n * T - 12, T - 12), C_SECRET)
	for s in slopes:
		var sx := int(s[0])
		var sy := int(s[1])
		var run := int(s[3])
		if String(s[2]) == "/":
			draw_colored_polygon(PackedVector2Array([Vector2((sx - run + 1) * T, (sy + 1) * T), Vector2((sx + 1) * T, (sy + 1) * T), Vector2((sx + 1) * T, sy * T)]), C_EDGE)
		else:
			draw_colored_polygon(PackedVector2Array([Vector2(sx * T, (sy + 1) * T), Vector2((sx + run) * T, (sy + 1) * T), Vector2(sx * T, sy * T)]), C_EDGE)
	for r in rewards:
		if not got.has(r):
			draw_circle(Vector2((r.x + 0.5) * T, (r.y + 0.5) * T), 12, C_REWARD)
	var sw := screen.x * T
	var sh := screen.y * T
	for gx in range(0, W * T + 1, sw):
		draw_line(Vector2(gx, 0), Vector2(gx, H * T), Color(1, 1, 1, 0.12), 2)
	for gy in range(0, H * T + 1, sh):
		draw_line(Vector2(0, gy), Vector2(W * T, gy), Color(1, 1, 1, 0.12), 2)


func _selftest() -> void:
	var p0 := player.global_position
	for i in 90:
		await get_tree().physics_frame
	var settled := player.global_position
	var floor_ok := player.is_on_floor()
	Input.action_press("ui_right")
	for i in 30:
		await get_tree().physics_frame
	Input.action_release("ui_right")
	Input.action_press("ui_left")
	for i in 60:
		await get_tree().physics_frame
	Input.action_release("ui_left")
	var moved := player.global_position
	Input.action_press("ui_accept")
	var top := moved.y
	for i in 40:
		await get_tree().physics_frame
		top = min(top, player.global_position.y)
	Input.action_release("ui_accept")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			var base := arg.substr(7)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(base + "-screen.png")
			whole_map = true
			for i in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(base + "-map.png")
	print("SELFTEST tiles=%dx%d gates=%d rewards=%d spawn=%s settled=%s on_floor=%s walked_px=%.0f jump_px=%.0f" % [W, H, gates.size(), rewards.size(), p0, settled, floor_ok, abs(moved.x - settled.x), moved.y - top])
	get_tree().quit()
