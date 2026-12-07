extends Node2D
## Builds a walkable graybox from terrain.json (metroidvania-map-design skill). Generated file.

const TERRAIN_PATH := "res://terrain.json"
const C_SOLID := Color(0.16, 0.15, 0.2)
const C_EDGE := Color(0.27, 0.25, 0.32)
const C_PLAT := Color(0.97, 0.97, 0.97)
const C_PLANK := Color(0.86, 0.66, 0.42)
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
var overlay: Node2D        # mechanisms, rewards, slopes: drawn above the picture layer
var skin: Array = []       # LDtk picture per screen, from visuals/levels.json when present
var view_screen := Vector2i(-1, -1)
var crossings: Array = []    # horizontal methods from terrain.json
var movers: Array = []       # moving platforms and sinking planks
var clock := 0.0
var secrets: Array = []      # secret rooms: drawn as wall until the player steps into the hidden wall


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TERRAIN_PATH))
	T = int(data["tile_px"])
	rows = data["rows"]
	H = rows.size()
	W = String(rows[0]).length()
	screen = Vector2i(int(data["screen_tiles"][0]), int(data["screen_tiles"][1]))
	gates = data.get("gates", [])
	slopes = data.get("slopes", [])
	crossings = data.get("mechanisms", []).filter(func(m): return m.get("axis") == "horizontal")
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
	_build_skin()
	_build_secrets()
	_build_movers()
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


func _rect(body: Node2D, x: float, y: float, w: float, h: float, one_way := false) -> void:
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
			if ch == "." or ch == "-":
				var x0 := x
				while x < W and r[x] == ch:
					x += 1
				if ch == ".":
					_rect(body, x0 * T, y * T, (x - x0) * T, T)
				else:
					_rect(body, x0 * T, y * T, (x - x0) * T, 8, true)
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
	overlay.queue_redraw()


func check_triggers(feet: Vector2) -> void:
	var c := cell_of(feet + Vector2(0, -2))
	reveal_secrets(c)
	reveal_secrets(c + Vector2i(0, -1))
	for i in gates.size():
		if not gate_open[i]:
			var sw := Vector2i(int(gates[i]["switch_tile"][0]), int(gates[i]["switch_tile"][1]))
			if c.x == sw.x and abs(c.y - sw.y) <= 1:
				open_gate(i)
	for r in rewards:
		if not got.has(r) and abs(c.x - r.x) <= 1 and abs(c.y - r.y) <= 2:
			got[r] = true
			overlay.queue_redraw()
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
	hud.text = "Arrows/WASD move  Space jump  Down+Space drop through a plank  Up/Down climb  M map  R restart  H show secrets\nrewards %d/%d   shortcuts open %d/%d" % [got.size(), rewards.size(), opened, gates.size()]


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
		if view_screen.x >= 0:
			cam.global_position = Vector2((view_screen.x + 0.5) * sw, (view_screen.y + 0.5) * sh)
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
			overlay.queue_redraw()


func _draw() -> void:
	for y in H:
		var x := 0
		while x < W:
			if not tile(x, y) in [".", "w"]:
				x += 1
				continue
			var x0 := x
			while x < W and tile(x, y) in [".", "w"]:
				x += 1
			draw_rect(Rect2(x0 * T, y * T, (x - x0) * T, T), C_SOLID)


func _build_skin() -> void:
	var path := "res://visuals/levels.json"
	if FileAccess.file_exists(path):
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var k := float(T) / float(data["cell_px"])
		for lv in data["levels"]:
			var res_path := "res://visuals/" + String(lv["file"])
			var sp := Sprite2D.new()
			if ResourceLoader.exists(res_path):       # imported by the editor
				sp.texture = load(res_path)
			else:                                     # run straight from the folder
				sp.texture = ImageTexture.create_from_image(Image.load_from_file(res_path))
			sp.centered = false
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = Vector2(float(lv["x"]), float(lv["y"])) * T
			sp.scale = Vector2(k, k)
			add_child(sp)
			var gc: Array = lv["ground"]
			var ec: Array = lv["edge"]
			skin.append({"rect": Rect2i(int(lv["x"]), int(lv["y"]), int(lv["w"]), int(lv["h"])),
					"ground": Color8(int(gc[0]), int(gc[1]), int(gc[2])), "edge": Color8(int(ec[0]), int(ec[1]), int(ec[2]))})
	overlay = Node2D.new()
	add_child(overlay)
	overlay.draw.connect(_draw_overlay)


func _build_secrets() -> void:
	var path := "res://secrets.json"
	if not FileAccess.file_exists(path):
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for sc in data["secrets"]:
		var tiles := {}
		for c in sc["tiles"]:
			tiles[Vector2i(int(c[0]), int(c[1]))] = true
		var wall := {}
		for c in sc["wall"]:
			wall[Vector2i(int(c[0]), int(c[1]))] = true
		var sp: Sprite2D = null
		if sc.has("file") and not skin.is_empty():
			var res_path := "res://visuals/" + String(sc["file"])
			sp = Sprite2D.new()
			sp.texture = load(res_path) if ResourceLoader.exists(res_path) else ImageTexture.create_from_image(Image.load_from_file(res_path))
			sp.centered = false
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = Vector2(float(sc["px"][0]), float(sc["px"][1])) * T
			sp.scale = Vector2.ONE * float(T) / float(sc["cell_px"])
			sp.visible = false
			add_child(sp)
			move_child(sp, overlay.get_index())     # under the mechanism overlay
		secrets.append({"tiles": tiles, "wall": wall, "found": false, "sprite": sp})


func _mover_body(x: float, y: float, w: float) -> AnimatableBody2D:
	var body := AnimatableBody2D.new()
	body.position = Vector2(x, y)
	add_child(body)
	_rect(body, 0, 0, w, T / 2.0)
	var look := ColorRect.new()
	look.size = Vector2(w, T / 2.0)
	look.color = C_MOVER
	body.add_child(look)
	var edge := ReferenceRect.new()
	edge.size = look.size
	edge.border_color = Color(0.25, 0.12, 0.02)
	edge.border_width = 2
	edge.editor_only = false
	body.add_child(edge)
	return body


func _build_movers() -> void:
	for m in crossings:
		var f := int(m["row"])
		var x0 := int(m["from_column"])
		var x1 := int(m["to_column"])
		if String(m["kind"]) == "lane":
			# a platform that shuttles across the gap and waits a moment at each end
			var w := 2
			movers.append({"kind": "lane", "body": _mover_body(x0 * T, f * T, w * T),
					"a": float(x0 * T), "b": float((x1 - w + 1) * T)})
		else:
			# planks that sink while you stand on them and float back up when you leave
			var x := x0
			while x <= x1:
				if tile(x, f) != "=":
					x += 1
					continue
				var xs := x
				while x <= x1 and tile(x, f) == "=":
					x += 1
				movers.append({"kind": "plank", "body": _mover_body(xs * T, f * T, (x - xs) * T),
						"x0": float(xs * T), "x1": float(x * T), "y0": float(f * T), "sink": 0.0})


func _physics_process(delta: float) -> void:
	clock += delta
	for mv in movers:
		var body: AnimatableBody2D = mv["body"]
		if mv["kind"] == "lane":
			var span: float = abs(mv["b"] - mv["a"])
			var travel := span / (2.5 * T)              # seconds per crossing
			var period := 2.0 * (travel + 0.8)
			var ph := fmod(clock, period)
			var k := 0.0
			if ph < 0.8:
				k = 0.0
			elif ph < 0.8 + travel:
				k = (ph - 0.8) / travel
			elif ph < 1.6 + travel:
				k = 1.0
			else:
				k = 1.0 - (ph - 1.6 - travel) / travel
			body.position.x = lerpf(mv["a"], mv["b"], k)
		else:
			var feet := player.global_position
			var on: bool = player.is_on_floor() and feet.x > mv["x0"] - 6 and feet.x < mv["x1"] + 6 \
					and abs(feet.y - body.position.y) < 6
			mv["sink"] = clampf(mv["sink"] + (55.0 if on else -90.0) * delta, 0.0, 1.5 * T)
			body.position.y = mv["y0"] + mv["sink"]


func hidden_reward(r: Vector2i) -> bool:
	for sc in secrets:
		if not sc["found"] and sc["tiles"].has(r):
			return true
	return false


func open_face(x: int, y: int) -> bool:
	if tile(x, y) in [".", "w"]:
		return false
	return not hidden_reward(Vector2i(x, y))     # an unfound secret room still reads as rock


func reveal_secrets(c: Vector2i) -> void:
	for sc in secrets:
		if not sc["found"] and (sc["wall"].has(c) or sc["tiles"].has(c)):
			sc["found"] = true
			if sc["sprite"]:
				sc["sprite"].visible = true
			overlay.queue_redraw()


func skinned(x: int, y: int) -> bool:
	for sk in skin:
		if sk["rect"].has_point(Vector2i(x, y)):
			return true
	return false


func ground_at(x: int, y: int, key := "ground") -> Color:
	for sk in skin:
		if sk["rect"].has_point(Vector2i(x, y)):
			return sk[key]
	return C_EDGE


func _draw_overlay() -> void:
	for y in H:
		var x := 0
		while x < W:
			var ch := tile(x, y)
			if ch == "o" or ch == ".":
				x += 1
				continue
			var x0 := x
			while x < W and tile(x, y) == ch:
				x += 1
			var n := x - x0
			match ch:
				"-":
					# a thin plank you can jump up through and drop through with Down + Jump
					overlay.draw_rect(Rect2(x0 * T, y * T, n * T, 10), C_PLANK)
					overlay.draw_rect(Rect2(x0 * T, y * T, n * T, 10), Color(0.12, 0.08, 0.05), false, 2)
					for k in range(n + 1):
						overlay.draw_line(Vector2((x0 + k) * T, y * T + 10), Vector2((x0 + k) * T, y * T + 22), Color(0.12, 0.08, 0.05), 3)
				"H":
					overlay.draw_rect(Rect2(x0 * T + 8, y * T, n * T - 16, T), C_LADDER)
					overlay.draw_line(Vector2(x0 * T + 8, y * T + T / 2.0), Vector2(x * T - 8, y * T + T / 2.0), C_SOLID, 3)
				"h":
					# a ladder pulled up: only its lowest rungs hang below the top, until it is kicked down
					if tile(x0, y - 1) != "h" or tile(x0, y - 2) != "h":
						overlay.draw_rect(Rect2(x0 * T + 8, y * T, n * T - 16, T), C_LADDER)
						overlay.draw_line(Vector2(x0 * T + 8, y * T + T / 2.0), Vector2(x * T - 8, y * T + T / 2.0), C_SOLID, 3)
				"^" when tile(x0, y - 1) != "^":
					# the top of a lift is a cap you stand on, level with the floor beside it
					overlay.draw_rect(Rect2(x0 * T + 2, (y + 1) * T - 8, n * T - 4, 8), C_LIFT)
				"^":
					overlay.draw_rect(Rect2(x0 * T + 6, y * T, n * T - 12, T), Color(C_LIFT, 0.55))
					overlay.draw_line(Vector2(x0 * T + 10, y * T + 26), Vector2(x0 * T + T / 2.0, y * T + 10), C_SOLID, 3)
					overlay.draw_line(Vector2(x0 * T + T / 2.0, y * T + 10), Vector2(x0 * T + T - 10, y * T + 26), C_SOLID, 3)
				"D":
					overlay.draw_rect(Rect2(x0 * T + 6, y * T, n * T - 12, T), C_GATE)
				"d":
					overlay.draw_rect(Rect2(x0 * T + 6, y * T, n * T - 12, T), C_GATE1)
				"s":
					overlay.draw_rect(Rect2(x0 * T, y * T + T - 10, n * T, 10), C_SWITCH)
				"w":
					# hint: hairline cracks and a little shadow on a wall that only looks solid
					# on dark art a dark crack is invisible, so cracks take the lit edge colour of the region's ground
					overlay.draw_rect(Rect2(x0 * T, y * T, n * T, T), Color(0, 0, 0, 0.16))
					for k in n:
						if not (open_face(x0 + k - 1, y) or open_face(x0 + k + 1, y)):
							continue            # cracks only on the face you can see, not deep inside the rock
						var cx := (x0 + k) * T
						var cc := Color(ground_at(x0 + k, y, "edge"), 0.55) if skinned(x0 + k, y) else Color(0, 0, 0, 0.35)
						overlay.draw_polyline(PackedVector2Array([Vector2(cx + 12, y * T + 2), Vector2(cx + 19, y * T + 14),
								Vector2(cx + 14, y * T + 25), Vector2(cx + 22, y * T + 38)]), cc, 2.0)
						overlay.draw_line(Vector2(cx + 19, y * T + 14), Vector2(cx + 28, y * T + 18), cc, 1.5)
					if show_secrets:
						overlay.draw_rect(Rect2(x0 * T + 6, y * T + 6, n * T - 12, T - 12), C_SECRET)
	for s in slopes:
		var sx := int(s[0])
		var sy := int(s[1])
		var run := int(s[3])
		if String(s[2]) == "/":
			overlay.draw_colored_polygon(PackedVector2Array([Vector2((sx - run + 1) * T, (sy + 1) * T), Vector2((sx + 1) * T, (sy + 1) * T), Vector2((sx + 1) * T, sy * T)]), ground_at(sx, sy))
			if skinned(sx, sy):
				overlay.draw_line(Vector2((sx - run + 1) * T, (sy + 1) * T), Vector2((sx + 1) * T, sy * T), ground_at(sx, sy, "edge"), 5)
		else:
			overlay.draw_colored_polygon(PackedVector2Array([Vector2(sx * T, (sy + 1) * T), Vector2((sx + run) * T, (sy + 1) * T), Vector2(sx * T, sy * T)]), ground_at(sx, sy))
			if skinned(sx, sy):
				overlay.draw_line(Vector2(sx * T, sy * T), Vector2((sx + run) * T, (sy + 1) * T), ground_at(sx, sy, "edge"), 5)
	for sc in secrets:
		if not sc["found"] and not sc["sprite"]:
			for c in sc["tiles"]:
				overlay.draw_rect(Rect2(c.x * T, c.y * T, T, T), C_SOLID)
	for r in rewards:
		if not got.has(r) and not hidden_reward(r):
			overlay.draw_circle(Vector2((r.x + 0.5) * T, (r.y + 0.5) * T), 12, C_REWARD)
	var sw := screen.x * T
	var sh := screen.y * T
	for gx in range(0, W * T + 1, sw):
		overlay.draw_line(Vector2(gx, 0), Vector2(gx, H * T), Color(1, 1, 1, 0.12), 2)
	for gy in range(0, H * T + 1, sh):
		overlay.draw_line(Vector2(0, gy), Vector2(W * T, gy), Color(1, 1, 1, 0.12), 2)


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
			whole_map = false
			var n_shots := int(OS.get_environment("GRAYBOX_SHOTS")) if OS.has_environment("GRAYBOX_SHOTS") else 0
			for i in min(skin.size(), n_shots):
				view_screen = Vector2i(skin[i]["rect"].position.x / screen.x, skin[i]["rect"].position.y / screen.y)
				for j in 3:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(base + "-screen-%02d.png" % i)
			view_screen = Vector2i(-1, -1)
	print("SELFTEST tiles=%dx%d gates=%d rewards=%d movers=%d secrets=%d spawn=%s settled=%s on_floor=%s walked_px=%.0f jump_px=%.0f" % [W, H, gates.size(), rewards.size(), movers.size(), secrets.size(), p0, settled, floor_ok, abs(moved.x - settled.x), moved.y - top])
	get_tree().quit()
