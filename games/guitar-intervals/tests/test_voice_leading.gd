extends SceneTree
## Independent reference: derive every closed grip from its lowest MIDI pitch.
## Verify the optimum over all paths, including the last-to-first transition.

const Model = preload("res://src/theory/voice_leading.gd")
const Theory = preload("res://src/theory/fretboard_theory.gd")
const SCALES := [
	"C D E F G A B", "D♭ E♭ F G♭ A♭ B♭ C", "D E F♯ G A B C♯",
	"E♭ F G A♭ B♭ C D", "E F♯ G♯ A B C♯ D♯", "F G A B♭ C D E", "F♯ G♯ A♯ B C♯ D♯ E♯",
	"G A B C D E F♯", "A♭ B♭ C D♭ E♭ F G", "A B C♯ D E F♯ G♯", "B♭ C D E♭ F G A", "B C♯ D♯ E F♯ G♯ A♯",
]
const DEGREES := [[1,4,5,1], [1,5,6,4], [1,6,4,5], [2,5,1]]
const OFFSETS := [0,2,4,5,7,9,11]
const TUNING := [64,59,55,50,45,40]
const FRET_PATTERNS := [[5,5,3], [5,6,5], [4,3,3], [5,5,3]]
var checks := 0
var failures := 0
var plans := 0
var best := Vector2i(99,99)


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		if failures < 10:
			push_error(why)
		failures += 1


func candidates(tonic: int, degree: int, group: int) -> Array:
	var result := []
	var pc: int = (tonic + OFFSETS[degree-1]) % 12
	var triad := [0, 3 if degree in [2,3,6] else 4, 7]
	for fret in 16:
		var low: int = TUNING[group+1] + fret
		var degrees := triad.find((low - pc) % 12)
		if degrees < 0:
			continue
		var frets := [fret]
		for v in [1,2]:
			var note: int = low + posmod(triad[(degrees + v) % 3] - triad[degrees], 12)
			frets.append(note - TUNING[group+1-v])
		if frets.min() >= 0 and frets.max() <= 15:
			result.append(frets)
	return result


func measure(path: Array) -> Vector2i:
	var peak := 0
	var total := 0
	for i in path.size():
		for v in 3:
			var delta := absi(path[i][v]-path[i-1][v])
			peak = maxi(peak,delta)
			total += delta
	return Vector2i(peak,total)


func visit(options: Array, path: Array) -> void:
	if path.size() < options.size():
		for candidate in options[path.size()]:
			visit(options, path + [candidate])
	else:
		var cost := measure(path)
		if cost.x < best.x or (cost.x == best.x and cost.y < best.y):
			best = cost


func verify(tonic: int, pattern: int, group: int) -> void:
	var scale: PackedStringArray = SCALES[tonic].split(" ")
	var degrees: Array = DEGREES[pattern]
	var title := "%s %s / %d" % [scale[0],degrees,group]
	var options := []
	for i in (3 if pattern == 0 else degrees.size()):
		options.append(candidates(tonic,degrees[i],group))
	best = Vector2i(99,99)
	visit(options, [])
	var routes := Model.routes(tonic,pattern,group)
	check(routes.size() >= 2, "Choice of positions " + title)
	var starts := []
	for route in routes:
		plans += 1
		var path := []
		var chords: Array = route.chords
		var changes := 0
		check(chords.size()==degrees.size(), "Chord count " + title)
		check(not starts.has(chords[0].shape), "Unique start " + title)
		starts.append(chords[0].shape)
		for index in degrees.size():
			var chord: Dictionary = chords[index]
			var degree: int = degrees[index]
			var minor := degree in [2,6]
			var root: int = (tonic+OFFSETS[degree-1]) % 12
			var notes := [0,3 if minor else 4,7]
			var frets := []
			var last_midi := -1
			var digits: Array[int] = chord.fingers
			var next: Dictionary = chords[Model.next_index(chords, index)]
			check(digits.size()==3,"Playable fingering " + title)
			for voice in 3:
				var pos: Vector2i = chord.shape[voice]
				frets.append(pos.y)
				var role: int = (voice + chord.inversion) % 3
				check(Theory.is_position_valid(pos) and pos.x == group+1-voice, "String group " + title)
				var pitch: int = TUNING[pos.x] + pos.y
				check((pitch-root)%12 == notes[role] and pitch > last_midi, "Pitch / inversion " + title)
				last_midi = pitch
				check(chord.names[role]==scale[(degree-1+2*role)%7], "Spelling " + title)
				check((digits[voice]==0 if pos.y==0 else digits[voice] in [1,2,3,4]), "Fret or open " + title)
				if pos == next.shape[voice] and digits[voice] != next.fingers[voice]:
					changes += 1
				var reused: int = next.fingers.find(digits[voice])
				if digits[voice] and reused >= 0:
					check(absi(pos.y - next.shape[reused].y) <= 1, "Reused finger moves at most one fret " + title)
				for other in voice:
					if digits[voice] and digits[other] and pos.y != chord.shape[other].y:
						check((digits[voice] > digits[other]) == (pos.y > chord.shape[other].y), "Finger order " + title)
					if digits[voice] != 0 and digits[voice] == digits[other]:
						check(pos.y==chord.shape[other].y, "Barre on one fret " + title)
						for mid in range(other+1,voice):
							check(chord.shape[mid].y>=pos.y,"Barre clears middle string " + title)
			check(frets in options[index % options.size()], "Close-position triad " + title)
			var label: String = scale[degree-1] + ("m" if minor else "")
			if chord.inversion:
				label += "/" + scale[(degree-1+2*chord.inversion)%7]
			check(chord.symbol==label, "Symbol and bass " + title)
			path.append(frets)
			var expected_next := index+1 if index < chords.size()-1 else (1 if pattern==0 else 0)
			check(Model.next_index(chords,index)==expected_next,"One downbeat when tonic repeats")
		check(measure(path)==best and route.max_move==best.x and route.travel==best.y, "Optimal full loop " + title)
		check(changes == route.hand_cost.x, "Count refingerings across the complete loop " + title)
		if route == routes[0]:
			check(changes == 0, "Default route keeps every common finger " + title)
		check(route.max_move <= (2 if pattern==1 else 3), "Largest movement " + title)
		if pattern == 0:
			check(path[0]==path[-1] and chords[0].fingers == chords[-1].fingers,"Return to exact tonic voicing " + title)
		if tonic==0 and group==1 and pattern==0 and route==routes[0]:
			check(path==FRET_PATTERNS,"First demonstration uses frets 3–6")
			check(chords[0].fingers[0] == chords[1].fingers[0], "Retain the C on string 3")


func _initialize() -> void:
	for bad in [[-1,0,1],[12,0,1],[0,-1,1],[0,4,1],[0,0,0],[0,0,5]]:
		check(Model.routes(bad[0],bad[1],bad[2]).is_empty(), "Invalid selection")
	for tonic in 12:
		for pattern in 4:
			for group in range(1,5):
				verify(tonic,pattern,group)
	print("Voice leading: %d routes, %d checks, %d failures" % [plans,checks,failures])
	quit(1 if failures else 0)
