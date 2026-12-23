extends RefCounted
## Runtime shared by authoring and playback. X is distance along the route.
## In a 2D game use position.x in the same units as left/right/fade.
const Library := preload("shot_library.gd")
var library := Library.new()
var preview := {} # manual overrides, never written until Save
var limits := {}
var load_error := OK
var _path := ""

## Each field is [id, label, minimum, maximum, step, display unit].
func setup(path: String, fields: Array) -> Error:
	limits.clear()
	for field in fields:
		limits[field[0]] = Vector2(field[2], field[3])
	_path = path
	return reload()

func reload() -> Error:
	var data := Library.new()
	load_error = data.load_file(_path)
	if load_error == OK:
		library = data
	return load_error

func sample(x: float, base: Dictionary) -> Dictionary:
	if library.shots.is_empty() and preview.is_empty():
		return base
	var values := library.sample(x, base)
	for key in limits:
		if values.has(key) and (preview.has(key) or values[key] != base[key]):
			var bounds: Vector2 = limits[key]
			values[key] = clampf(preview.get(key, values[key]), bounds.x, bounds.y)
	return values

func active_names(x: float) -> PackedStringArray:
	var names := PackedStringArray()
	for shot in library.shots:
		var w := Library.weight(shot, x)
		if w > .005:
			names.append("%s %d%%" % [shot.name, roundi(w*100.)])
	return names

## A damped angle track and orbit usable by any 3D adapter. Angles in degrees.
var angles := Vector2.ZERO
var _velocity := Vector2.ZERO

func rotate_to(target: Vector2, dt: float, snap: bool, seconds := .24, speed := 60.0) -> void:
	if snap or dt <= 0.:
		angles = target
		_velocity = Vector2.ZERO
		return
	var omega := 1. / maxf(seconds, .01)
	var decay := exp(-omega * dt)
	var diff := angles - target
	var impulse := (_velocity + diff * omega) * dt
	var next := target + (diff + impulse) * decay
	_velocity = ((_velocity - impulse * omega) * decay).limit_length(speed)
	angles += (next - angles).limit_length(speed * dt)
	if angles.distance_squared_to(target) < .000001 and _velocity.length_squared() < .0001:
		angles = target
		_velocity = Vector2.ZERO

func orbit(pivot: Vector3, distance: float) -> Transform3D:
	var basis := Basis(Vector3.UP, deg_to_rad(angles.x)) * Basis(Vector3.RIGHT, -deg_to_rad(angles.y))
	return Transform3D(basis, pivot + basis.z * distance)
