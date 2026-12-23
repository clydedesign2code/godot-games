extends RefCounted
## Position-based shots for a side-view camera. One file per scene or route.
## Treat shots as read-only. The host maps its world to x, and owns camera units.
const DEFAULT_PATH := "user://area_camera.json"
const VERSION := 1

var shots: Array = []
var _path := ""
var _snapshot := PackedByteArray()


## Full strength across the interval, with the fade OUTSIDE each end.
static func weight(shot: Dictionary, x: float) -> float:
	var outside := maxf(shot.x - shot.left - x, x - shot.x - shot.right)
	if outside <= 0.0:
		return 1.0
	if outside >= shot.fade:
		return 0.0
	return 1.0 - smoothstep(0.0, shot.fade, outside)


## Later shots blend over earlier ones, independently per parameter.
func sample(x: float, base: Dictionary) -> Dictionary:
	var result := base.duplicate()
	for shot: Dictionary in shots:
		var w := weight(shot, x)
		if w <= 0.0:
			continue
		for key in shot.params:
			if result.has(key):
				result[key] = lerpf(result[key], shot.params[key], w)
	return result


static func _number(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(v)


static func _valid(shot: Variant) -> bool:
	if not shot is Dictionary or not shot.get("name") is String or not shot.get("params") is Dictionary:
		return false
	for key in ["x", "z", "yaw", "left", "right", "fade"]:
		if not _number(shot.get(key)):
			return false
	for key in shot.params:
		if not key is String or not _number(shot.params[key]):
			return false
	return shot.left >= 0.0 and shot.right >= 0.0 and shot.fade >= 0.0


func load_file(path: String = DEFAULT_PATH) -> Error:
	# A failed load must never turn the next edit into a destructive overwrite.
	_path = ""
	shots = []
	_snapshot = PackedByteArray()
	var full := ProjectSettings.globalize_path(path)
	if path.is_empty() or DirAccess.dir_exists_absolute(full):
		return ERR_FILE_BAD_PATH
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			return FileAccess.get_open_error()
		_snapshot = file.get_buffer(file.get_length())
		var json := JSON.new()
		if json.parse(_snapshot.get_string_from_utf8()) != OK:
			return ERR_FILE_CORRUPT
		var data = json.data
		if not data is Dictionary or data.get("version") != VERSION or not data.get("shots") is Array:
			return ERR_FILE_CORRUPT
		if not data.shots.all(_valid):
			return ERR_FILE_CORRUPT
		shots = data.shots
	# Bundled resources in a PCK can be read by virtual path, but not edited.
	if not path.begins_with("res://") or OS.has_feature("editor"):
		_path = full
	return OK


func put(shot: Dictionary, index: int = -1) -> Error:
	if index < -1 or index >= shots.size() or not _valid(shot):
		return ERR_INVALID_PARAMETER
	var next := shots.duplicate()
	if index == -1:
		next.append(shot.duplicate(true))
	else:
		next[index] = shot.duplicate(true)
	return _commit(next)


func remove(index: int) -> Error:
	if index < 0 or index >= shots.size():
		return ERR_INVALID_PARAMETER
	var next := shots.duplicate()
	next.remove_at(index)
	return _commit(next)


func _commit(next: Array) -> Error:
	if _path.is_empty():
		return ERR_UNCONFIGURED
	var err := DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	if err != OK:
		return err
	# Exclusive directory creation serializes writers across game windows.
	# Keep the pending file beside the destination for an atomic rename.
	var lock := _path + ".writing"
	err = DirAccess.make_dir_absolute(lock)
	if err != OK:
		return ERR_BUSY if DirAccess.dir_exists_absolute(lock) else err
	var pending := lock.path_join("new.tmp")
	var bytes := (JSON.stringify({"version": VERSION, "shots": next}, "  ", true, true) + "\n").to_utf8_buffer()
	err = _replace(pending, bytes)
	if FileAccess.file_exists(pending):
		DirAccess.remove_absolute(pending)
	DirAccess.remove_absolute(lock)
	if err == OK:
		_snapshot = bytes
		shots = next
	return err


func _replace(pending: String, bytes: PackedByteArray) -> Error:
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(bytes)
	file.flush()
	var ok := file.get_error() == OK and file.get_position() == bytes.size()
	file.close()
	if not ok:
		return ERR_FILE_CANT_WRITE
	# An empty snapshot denotes a missing file; an empty existing file cannot load.
	if FileAccess.file_exists(_path):
		if _snapshot.is_empty() or FileAccess.get_file_as_bytes(_path) != _snapshot:
			return ERR_BUSY
	elif not _snapshot.is_empty():
		return ERR_BUSY
	return DirAccess.rename_absolute(pending, _path)
