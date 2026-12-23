extends SceneTree
## Run with godot --headless --path . --script res://addons/area_camera/tests/library_test.gd
const Library = preload("../shot_library.gd")

var checks := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL ", label)


func _initialize() -> void:
	var path := "user://area-camera-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var a := Library.new()
	var b := Library.new()
	var shot := {"name": "Camera A", "x": 3.0, "z": -1.5, "yaw": PI, "left": 1.0,
			"right": 2.0, "fade": 1.0, "params": {"yaw": 12.0, "frame": 0.8, "extra": 3.0}}
	var base := {"yaw": 0.0, "frame": 1.0}
	check(a.load_file(path) == OK and a.shots.is_empty(), "missing")
	check(b.load_file(path) == OK, "second window opens before first save")
	check(a.put(shot) == OK, "create")
	if failed:
		quit(1)
		return
	check(b.put(shot) == ERR_BUSY and b.shots.is_empty(), "concurrent creation")
	check(b.load_file(path) == OK and b.shots == a.shots, "read back")
	check(a.sample(1.0, base) == base and a.sample(6.0, base) == base, "outside")
	check(a.sample(2.0, base).yaw == 12 and a.sample(5.0, base).yaw == 12, "interval")
	check(a.sample(1.5, base).yaw == 6 and a.sample(5.5, base).yaw == 6, "both fades")
	check(a.sample(1.25, base).yaw == 1.875, "smoothstep")
	check(a.sample(3.0, base).size() == 2 and base.yaw == 0, "host keys only, base intact")
	shot.name = "近景"
	shot.z = 28.0
	shot.params.yaw = -9.0
	shot.params.erase("frame")
	shot.fade = 0.0
	check(a.put(shot) == OK and a.shots[0].params.yaw == 12, "input copied")
	check(a.sample(3.0, base) == {"yaw": -9.0, "frame": 0.8}, "overlap by parameter, z ignored")
	check(Library.weight(shot, 2.0) == 1.0 and Library.weight(shot, 1.999) == 0.0, "hard edge")
	check(b.remove(0) == ERR_BUSY and b.shots.size() == 1, "stale writer")
	check(b.load_file(path) == OK and b.shots.size() == 2 and b.shots[1].name == "近景", "refresh")
	shot.params.yaw = 15.0
	check(b.put(shot, 1) == OK and b.shots.size() == 2, "edit in place")
	check(b.remove(1) == OK and b.sample(3.0, base).yaw == 12, "delete")
	check(b.remove(-1) == ERR_INVALID_PARAMETER and b.put(shot, 1) == ERR_INVALID_PARAMETER, "invalid indexes")
	for bad in [NAN, INF, "five", null]:
		shot.params.yaw = bad
		check(b.put(shot) == ERR_INVALID_PARAMETER, "invalid parameter")
	shot.params.yaw = 0.0
	shot.fade = -1.0
	check(b.put(shot) == ERR_INVALID_PARAMETER, "negative fade")
	check(b.remove(0) == OK and a.load_file(path) == OK and a.shots.is_empty(), "empty persists")
	check(a.put({"name": ""}) == ERR_INVALID_PARAMETER, "missing fields")
	shot.fade = 0.0
	var lock := ProjectSettings.globalize_path(path) + ".writing"
	if DirAccess.make_dir_absolute(lock) == OK:
		check(a.put(shot) == ERR_BUSY and a.shots.is_empty(), "active writer")
		DirAccess.remove_absolute(lock)
	for bad in ["broken", '{"version":1,"shots":[{}]}', '{"version":2,"shots":[]}']:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(bad)
		file.close()
		check(a.load_file(path) == ERR_FILE_CORRUPT, "bad file")
		check(a.put(shot) == ERR_UNCONFIGURED and FileAccess.get_file_as_string(path) == bad, "no clobber")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("SHOT_LIBRARY checks=", checks, " failed=", failed)
	quit(1 if failed else 0)
