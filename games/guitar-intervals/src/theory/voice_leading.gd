extends RefCounted
## Closed triads on a fixed set of adjacent strings. Search the whole cycle
## including the return to the first grip instead of picking local neighbours.

const Theory = preload("res://src/theory/fretboard_theory.gd")
const Chords = preload("res://src/theory/inversion_theory.gd")
const Fingering = preload("res://src/theory/guitar_fingering.gd")
const PATTERNS := [[1, 4, 5, 1], [1, 5, 6, 4], [1, 6, 4, 5], [2, 5, 1]]
const ROMAN := ["I", "ii", "iii", "IV", "V", "vi", "vii°"]
const SCALE := [0, 2, 4, 5, 7, 9, 11]
# C, D♭, D, E♭, E, F, F♯, G, A♭, A, B♭, B. Use the key for spelling
# (e.g. D♭ major contains G♭, F♯ major contains E♯).
const LETTERS := [0, 1, 1, 2, 2, 3, 3, 4, 5, 5, 6, 6]


static func scale_name(tonic: int, degree: int) -> String:
	var letter := (int(LETTERS[tonic]) + degree - 1) % 7
	var pitch := tonic + int(SCALE[(degree - 1) % 7])
	var alteration := posmod(pitch - Theory.NATURAL_PC[letter] + 6, 12) - 6
	return Theory.LETTERS[letter] + ("♯" if alteration == 1 else ("♭" if alteration == -1 else ""))


static func chord_name(tonic: int, degree: int) -> String:
	return scale_name(tonic, degree) + ("m" if degree in [2, 3, 6] else "")


static func caption(tonic: int, pattern: int, numerals: bool) -> String:
	var names := PackedStringArray()
	for degree: int in PATTERNS[pattern]:
		names.append(ROMAN[degree - 1] if numerals else chord_name(tonic, degree))
	return "  ".join(names)


static func _choices(tonic: int, degree: int, first_string: int) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	var kind := 1 if degree in [2, 3, 6] else 0
	var root_pc := (tonic + int(SCALE[degree - 1])) % 12
	var names: Array[String] = []
	for offset in [0, 2, 4]:
		names.append(scale_name(tonic, degree + offset))
	for inversion in 3:
		var symbol := chord_name(tonic, degree)
		if inversion:
			symbol += "/" + names[inversion]
		for shape in Chords.span_voicings(kind, root_pc, inversion, 3, first_string):
			var bass := Theory.midi(shape[0])
			var middle := Theory.midi(shape[1])
			var high := Theory.midi(shape[2])
			if bass < middle and middle < high and high - bass < 12:
				choices.append({
					"shape": shape, "inversion": inversion, "kind": kind, "names": names,
					"symbol": symbol, "roman": ROMAN[degree - 1], "degree": degree,
				})
	return choices


static func next_index(chords: Array, index: int) -> int:
	# The final I of I–IV–V–I doubles as the downbeat of the next pass.
	if index + 1 < chords.size():
		return index + 1
	return 1 if chords[0].degree == chords[-1].degree else 0


static func _better(a: Dictionary, b: Dictionary) -> bool:
	# Lexicographic score. A large leap cannot be offset by many easy notes.
	for key in ["max_move", "travel", "moving", "span", "start", "distance", "high"]:
		if a[key] != b[key]:
			return a[key] < b[key]
	return false


static func _search(layers: Array, path: Array, repeated: bool, best: Dictionary) -> void:
	if path.size() < layers.size():
		for chord: Dictionary in layers[path.size()]:
			path.append(chord)
			_search(layers, path, repeated, best)
			path.pop_back()
		return
	var low := Theory.LAST_FRET
	var anchor := Theory.LAST_FRET
	var high := 0
	var max_move := 0
	var travel := 0
	var moving := 0
	for i in path.size():
		var grip: Array = path[i].shape
		var previous: Array = path[i - 1].shape
		for voice in 3:
			var fret: int = grip[voice].y
			low = mini(low, fret)
			if fret > 0:
				anchor = mini(anchor, fret)
			high = maxi(high, fret)
			var delta := absi(fret - previous[voice].y)
			max_move = maxi(max_move, delta)
			travel += delta
			moving += int(delta > 0)
	var score := {
		"max_move": max_move, "travel": travel, "moving": moving, "span": high - low,
		"start": path[0].inversion, "distance": absi(low + high - 10), "high": high,
		"anchor": anchor,
	}
	if best.is_empty() or _better(score, best):
		var chords := path.duplicate()
		if repeated:
			chords.append(path[0])
		best.assign(score)
		best.chords = chords


## One optimal cycle per starting grip. Keep only the smooth ones so the
## alternate position button never causes a large jump within the exercise.
static func routes(tonic: int, pattern: int, first_string: int) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if tonic < 0 or tonic >= 12 or pattern < 0 or pattern >= PATTERNS.size() or first_string not in [1, 2, 3, 4]:
		return results
	var degrees: Array = PATTERNS[pattern]
	var repeated: bool = degrees[0] == degrees[-1]
	var layers: Array = []
	for i in degrees.size() - int(repeated):
		layers.append(_choices(tonic, degrees[i], first_string))
	for start: Dictionary in layers[0]:
		var best := {}
		_search(layers, [start], repeated, best)
		if not best.is_empty():
			results.append(best)
	results.sort_custom(_better)
	if results.is_empty():
		return results
	var nearby: Array[Dictionary] = []
	for plan in results:
		if plan.max_move != results[0].max_move or plan.travel != results[0].travel:
			continue
		var shapes := []
		for i in layers.size():
			shapes.append(plan.chords[i].shape)
		var hand := Fingering.triad_cycle(shapes, plan.anchor)
		if hand.is_empty():
			continue
		plan.hand_cost = hand.cost
		# When the movement is identical, avoid asking a beginner to barre
		# all three strings with the little finger in the first suggestion.
		for digits: Array in hand.digits:
			if digits.count(4) == 3:
				plan.hand_cost.y += 1
		# A chord can occur in two routes with different preceding grips.
		# Its fingering belongs to this route alone.
		for i in plan.chords.size():
			var chord: Dictionary = plan.chords[i].duplicate()
			chord.fingers = hand.digits[i % layers.size()]
			plan.chords[i] = chord
		nearby.append(plan)
	if nearby.is_empty():
		return nearby
	var preferred := nearby[0]
	for option in nearby:
		if option.hand_cost < preferred.hand_cost:
			preferred = option
	nearby.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.chords[0].shape[0].y < b.chords[0].shape[0].y)
	# Begin on the best shape, then move up the neck on each change of position.
	var initial := nearby.find(preferred)
	nearby.assign(nearby.slice(initial) + nearby.slice(0, initial))
	return nearby
