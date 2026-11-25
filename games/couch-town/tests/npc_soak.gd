extends Node

## AI 朋友長時間觀察（不是通過／失敗的測試）：讓它自己過 6 分鐘遊戲時間，記錄做了什麼。
## 你先站在咖啡廳門口，3 分鐘後走進店裡坐下（看它會不會來同桌）。
## 執行：Godot --headless --path games/couch-town --fixed-fps 60 res://tests/NpcSoak.tscn
## 加 `-- --monster` 提高變身機率；`--seed=<n>` 固定亂數。

@onready var level: StreetCafe = $StreetCafe

var _log: Array[String] = []
var _t := 0.0


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var brain := level.brain
	var npc := level.player(2)
	var p1 := level.player(1)
	for arg in OS.get_cmdline_user_args():
		if arg == "--monster":
			brain.monster_after_sleep = 0.9
			brain.offscreen_change_chance = 0.8
			brain.monster_cooldown = 10.0
			brain.monster_time = Vector2(25, 35)
		elif arg.begins_with("--seed="):
			brain._rng.seed = int(arg.trim_prefix("--seed="))
	brain.activity_changed.connect(func(a: String) -> void:
		_log.append("%6.1fs %-9s %-8s at (%d,%d)" % [_t, a, npc.form_name(), npc.global_position.x, npc.global_position.y]))
	npc.form_changed.connect(func(_p: Player, _f: Player.Form) -> void:
		_log.append("%6.1fs   ** form -> %s (%s)" % [_t, npc.form_name(), "ON SCREEN" if brain.is_on_screen() else "hidden"]))
	p1.caught.connect(func(_p: Player, _by: Player) -> void:
		_log.append("%6.1fs   !! you were caught" % _t))
	for t in level.townsfolk():
		var who := "T%d" % t.player_index
		t.form_changed.connect(func(_p: Player, _f: Player.Form) -> void:
			_log.append("%6.1fs   ## %s -> %s" % [_t, who, t.form_name()]))
		t.caught.connect(func(_p: Player, by: Player) -> void:
			_log.append("%6.1fs   ## %s caught by P%d (%s)" % [_t, who, by.player_index, by.form_name()]))
	var seat := level.get_node("World/Cafe/SeatA1") as Seat
	var joined := false
	var max_still := 0.0
	var still := 0.0
	var last := npc.global_position
	for frame in range(60 * 360):
		await get_tree().physics_frame
		_t = frame / 60.0
		if frame == 60 * 180:
			p1.global_position = Vector2(seat.global_position.x, 98)
			p1.sit_on(seat)
			level.camera.snap_now()
			_log.append("%6.1fs   (you sit down in the café)" % _t)
		if p1.is_sitting() and npc.is_sitting() and npc.seat.table_id == p1.seat.table_id and not joined:
			joined = true
			_log.append("%6.1fs   ++ AI joined your table" % _t)
		if frame % (60 * 15) == 0 and frame >= 60 * 180:
			_log.append("%6.1fs   .. %s/%s sitting=%s at (%d,%d)" % [_t, brain.activity, brain.step, npc.is_sitting(), npc.global_position.x, npc.global_position.y])
		var moved := npc.global_position.distance_to(last) > 0.3
		last = npc.global_position
		var resting := npc.is_sitting() or npc.away or brain.step in ["sit", "sleep", "look", "pause", "greet", "hang"]
		still = 0.0 if (moved or resting) else still + 1.0 / 60.0
		max_still = maxf(max_still, still)
	for line in _log:
		print(line)
	var stuck := 0
	for node in get_tree().get_nodes_in_group("npc_brains"):
		stuck += (node as NpcBrain).stuck_count
	var forms := []
	for t in level.townsfolk():
		forms.append("T%d=%s%s" % [t.player_index, t.form_name(), "(dead)" if t.dead else ""])
	print("townsfolk at end: %s" % ", ".join(forms))
	print("stuck gave-ups (all NPCs): %d   friend longest unexplained stand-still: %.1fs" % [stuck, max_still])
	get_tree().quit(0)
