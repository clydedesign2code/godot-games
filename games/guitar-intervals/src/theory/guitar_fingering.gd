extends RefCounted
## Suggested left-hand fingers for a grip on three to five consecutive strings.
## Positions and fingers are ordered from the thickest to the thinnest string.

static func fingers(shape: Array, anchor_fret: int = 0) -> Array[int]:
	var result: Array[int] = []
	if shape.size() < 3 or shape.size() > 5:
		return result
	var frets: Array[int] = []
	for i in range(shape.size()):
		var position: Vector2i = shape[i]
		if position.y < 0 or (i > 0 and position.x != shape[i - 1].x - 1):
			return result
		if position.y > 0 and position.y not in frets:
			frets.append(position.y)
	frets.sort()

	# At one fret a barre can pass underneath a higher fretted note.
	# An open string or a lower target fret splits it into separate fingers.
	var groups: Array[Array] = []
	for fret in frets:
		var group: Array[int] = []
		for i in range(shape.size()):
			if shape[i].y == fret:
				group.append(i)
			elif shape[i].y < fret and not group.is_empty():
				groups.append(group)
				group = []
		if not group.is_empty():
			groups.append(group)

	if groups.size() > 4:
		return result
	result.resize(shape.size())
	result.fill(0)
	if frets.is_empty():
		return result
	# Keep the index finger in one position through a chord progression.
	# Only shift when this grip falls outside the four-fret reach.
	var base := frets[0]
	if anchor_fret > 0:
		base = clampi(anchor_fret, mini(frets[0], frets[-1] - 3), frets[0])
	var previous_finger := 0
	for i in range(groups.size()):
		var group: Array = groups[i]
		var fret: int = shape[group[0]].y
		var natural_finger := 1 + fret - base
		# Keep fingers in fret order, reserving one for each remaining group.
		var finger := clampi(natural_finger, previous_finger + 1, 4 - (groups.size() - i - 1))
		for string_index: int in group:
			result[string_index] = finger
		previous_finger = finger
	return result


## Plan all three-string grips together. For a common tone it can be easier
## to keep a separate finger down than to roll off a barre. The ordinary
## lookup still uses fingers() and has no progression-specific preferences.
static func triad_cycle(shapes: Array, anchor: int) -> Dictionary:
	var choices := []
	for shape: Array in shapes:
		var preferred := fingers(shape, anchor)
		if preferred.size() != 3:
			return {}
		var candidates := []
		_assign(shape, preferred, [], 0, candidates)
		if candidates.is_empty():
			return {}
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.strain < b.strain)
		choices.append(candidates)
	var best := {}
	if not choices.is_empty():
		_link(shapes, choices, [], Vector2i.ZERO, best)
	return best


static func _assign(shape: Array, preferred: Array[int], digits: Array[int], strain: int, choices: Array) -> void:
	var i := digits.size()
	if i == 3:
		choices.append({"digits": digits.duplicate(), "strain": strain})
		return
	var fret: int = shape[i].y
	for digit in ([0] if fret == 0 else [1, 2, 3, 4]):
		var effort := absi(digit - preferred[i])
		var valid := true
		for j in i:
			if not digit or not digits[j]:
				continue
			var step: int = digit - digits[j]
			var distance: int = fret - shape[j].y
			# Fingers ascend with the frets. Allow one fret of extension
			# or compression, but never span multiple strings at a lower note.
			if distance != 0:
				valid = signi(step) == signi(distance) and absi(step - distance) <= 1
			elif step == 0 and i - j == 2:
				valid = shape[1].y > fret or (shape[1].y == fret and digits[1] == digit)
			elif step != 0:
				valid = absi(step) <= 2
				if i - j == 2 and shape[1].y == fret:
					valid = valid and digits[1] >= mini(digit, digits[j]) and digits[1] <= maxi(digit, digits[j])
			if not valid:
				break
			effort += 3 * absi(step - distance)
		if valid:
			digits.append(digit)
			_assign(shape, preferred, digits, strain + effort, choices)
			digits.pop_back()


## Lexicographic cost. First minimize changes of finger on shared notes,
## then stretching, departures from a fixed position and finger travel.
static func _change(a: Array, b: Array, before: Array, after: Array) -> Vector2i:
	var cost := Vector2i.ZERO
	for i in 3:
		if not after[i]:
			continue
		if a[i] == b[i] and before[i] != after[i]:
			cost.x += 1
		var previous := before.find(after[i])
		if previous >= 0:
			var distance: int = a[previous].y - b[i].y
			cost.y += 2 * distance * distance
	return cost


static func _link(shapes: Array, choices: Array, path: Array, cost: Vector2i, best: Dictionary) -> void:
	var i := path.size()
	if i == shapes.size():
		cost += _change(shapes[-1], shapes[0], path[-1], path[0])
		if best.is_empty() or cost < best.cost:
			best.cost = cost
			best.digits = path.duplicate()
		return
	for option in choices[i]:
		var next := cost + Vector2i(0, option.strain)
		if i:
			next += _change(shapes[i - 1], shapes[i], path[-1], option.digits)
		if not best.is_empty() and next >= best.cost:
			continue
		path.append(option.digits)
		_link(shapes, choices, path, next, best)
		path.pop_back()
		if best.cost == Vector2i.ZERO:
			break
