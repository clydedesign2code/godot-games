extends RefCounted
## Extract only the parts of a lesson that the learner's text actually identifies.
const Chords = preload("res://src/theory/inversion_theory.gd")
const PITCHES := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
const SUFFIXES := {
	"maj": 0, "M": 0, "m": 1, "min": 1, "dim": 2, "°": 2, "aug": 3, "+": 3,
	"maj7": 4, "M7": 4, "Δ7": 4, "7": 5, "m7": 6, "min7": 6, "mMaj7": 7,
	"m(maj7)": 7, "mM7": 7, "6": 8, "m6": 9, "sus2": 10, "sus4": 11,
	"m7b5": 12, "ø7": 12, "ø": 12, "dim7": 13, "°7": 13,
}
# Longer names first so "half diminished seventh" is read as one quality.
const QUALITY_WORDS := {
	12: ["half[- ]diminished(?: seventh| 7th)?", "半減七"],
	7: ["minor[- ]major (?:seventh|7th|7)", "小大七"],
	13: ["diminished (?:seventh|7th|7)", "減七"],
	4: ["major (?:seventh|7th|7)", "大七"],
	5: ["dominant(?: seventh| 7th| 7)?", "屬七"],
	6: ["minor (?:seventh|7th|7)", "小七"],
	8: ["major (?:sixth|6th|6)", "大六"],
	9: ["minor (?:sixth|6th|6)", "小六"],
	10: ["suspended (?:second|2nd)", "掛二"],
	11: ["suspended (?:fourth|4th)", "掛四"],
	2: ["diminished", "減三"], 3: ["augmented", "增三"],
	0: ["major", "大三|大調"], 1: ["minor", "小三|小調"],
}
const ORDINALS := [
	"root position|原位|根音位置", "first inversion|1st inversion|第\\s*[一1]\\s*轉位",
	"second inversion|2nd inversion|第\\s*[二2]\\s*轉位", "third inversion|3rd inversion|第\\s*[三3]\\s*轉位",
]
const REPLACEMENTS := {
	"♯": "#", "♭": "b", "／": "/", "転": "轉", "转": "轉", "调": "調", "减": "減",
	"属": "屬", "挂": "掛", "条": "條", "阶": "階", "声": "聲", "・": "·", "－": "-", "–": "-", "—": "-",
}
static var _patterns := {}


static func _regex(pattern: String) -> RegEx:
	if not _patterns.has(pattern):
		_patterns[pattern] = RegEx.create_from_string(pattern)
	return _patterns[pattern]


static func _normalize(text: String) -> String:
	var result := text.left(4000)
	for key: String in REPLACEMENTS:
		result = result.replace(key, REPLACEMENTS[key])
	for spelling in [["flat", "降", "b"], ["sharp", "升", "#"]]:
		var english := _regex("(?i)(?<![a-z])([a-g])[- ]+" + spelling[0] + "(?![a-z])")
		var chinese := _regex(spelling[1] + "\\s*([A-Ga-g])")
		var replacement: String = "${1}" + spelling[2]
		result = chinese.sub(english.sub(result, replacement, true), replacement, true)
	return result.strip_edges()


static func _pitch(letter: String, accidental: String) -> int:
	return posmod(int(PITCHES[letter.to_upper()]) + int(accidental == "#") - int(accidental == "b"), 12)


static func _strings(text: String) -> Dictionary:
	var numeral := text
	for i in 6:
		numeral = numeral.replace("一二三四五六"[i], str(i + 1))
	# Require a string label to distinguish fret ranges and timestamps.
	var group := r"([1-6](?:\s*(?:[-~～至到、,，·與和]|to)\s*[1-6]){1,4}|[1-6]{3,5})"
	var match_group := _regex(r"(?i)(?:strings?\s+" + group + r"(?![0-9])|(?<![0-9])第?\s*" + group + r"\s*(?:弦|strings?))").search(numeral)
	var group_text := ""
	if match_group:
		group_text = match_group.get_string(1) + match_group.get_string(2)
	else:
		var shorthand := _regex(r"(?<![a-zA-Z0-9:/.-])([1-6]{3,5})(?![a-zA-Z0-9:/.-])").search(text)
		if shorthand:
			group_text = shorthand.get_string(1)
	if not group_text.is_empty():
		var digits := _regex("[^1-6]").sub(group_text, "", true)
		var low := mini(int(digits[0]), int(digits[-1]))
		var count := absi(int(digits[-1]) - int(digits[0])) + 1
		if count in [3, 4, 5]:
			var ascending := "123456".substr(low - 1, count)
			var range_pair := digits.length() == 2 and _regex("(?i)[~～至到-]|to").search(group_text) != null
			if range_pair or digits == ascending or digits == ascending.reverse():
				return {"count": count, "first": low}
	var size_match := _regex(r"(?i)(?<![0-9])([345])(?:\s*(?:條|根)弦|[- ]+strings?\b)").search(numeral)
	if size_match:
		return {"count": int(size_match.get_string(1))}
	return {}


static func _word_kind(text: String) -> int:
	# Consume full names together; distinct qualities leave the choice to the learner.
	var remaining := text.to_lower()
	var found := -1
	for kind: int in QUALITY_WORDS:
		var words: Array = QUALITY_WORDS[kind]
		var expression := _regex("(?<![a-z])(?:" + words[0] + ")(?![a-z])|" + words[1])
		if expression.search(remaining):
			if found >= 0:
				return -1
			found = kind
			remaining = expression.sub(remaining, " ", true)
	return found


static func _names_note(letter: String, before: String, after: String, musical_context: bool) -> bool:
	if before.is_empty() and after.is_empty():
		return true
	if _regex(r"(?:\bin|\bof|\broot|根音|調性)(?:為|是)?$").search(before):
		return true
	if not _regex(r"^(?:major|minor|dominant|augmented|diminished|half[- ]diminished|chord|triad|arpeggio|和弦|大[三七六調]|小[三七六調]|屬七|減[三七]|增三|琶音|轉位)").search(after):
		return false
	if letter.to_lower() != "a":
		return true
	var explicitly_named := _regex(r"(?:\ban|\bthe)$").search(before) != null
	if _regex(r"^(?:chord|triad|arpeggio)").search(after):
		return explicitly_named or (letter == "A" and not before.is_empty())
	if letter == "a" and not explicitly_named:
		return false  # An English article, e.g. "a minor chord".
	return musical_context or after in ["major", "minor"]


static func _extract(text: String) -> Dictionary:
	var lower := text.to_lower()
	var has_arpeggio := _regex(r"\barpeggios?\b|琶音|分解和弦").search(lower) != null
	var chord_words := _regex(r"\b(?:chords?|triads?|inversions?|voicings?)\b|和弦|轉位|原位").search(lower) != null
	# Unsupported topics must not turn into a major triad just because their key is known.
	if _regex(r"\b(?:scales?|pentatonic|modes?)\b|音階|五聲").search(lower) and not has_arpeggio and not chord_words:
		return {"unsupported": true}
	if _regex(r"(?i)(?<![A-Za-z])[A-G][#b]?(?:add[0-9]+|(?:m|maj|min)?(?:9|11|13)|7(?:sus[24]|[#b][59]|\([#b][59]\)))").search(text):
		return {"unsupported": true}

	if has_arpeggio and _regex(r"\b(?:seventh|7th|sixth|6th|ninth|9th|extended)\b|[七六九]和弦").search(lower):
		return {"unsupported": true}

	var result := _strings(text)
	var kind := _word_kind(text)
	var chord_pattern := r"(?<![A-Za-z0-9/#])([A-Ga-g])([#b]?)(m\(maj7\)|mMaj7|mM7|m7b5|maj7|min7|dim7|sus[24]|M7|Δ7|m7|m6|[ø°]7|maj|min|dim|aug|[mM76ø°+])?(?:\s*/\s*([A-Ga-g])([#b]?))?(?![A-Za-z0-9#/])"
	var distinct := {}
	for item: RegExMatch in _regex(chord_pattern).search_all(text):
		var letter := item.get_string(1)
		var suffix := item.get_string(3)
		var has_bass := not item.get_string(4).is_empty()
		var bare := suffix.is_empty() and item.get_string(2).is_empty() and not has_bass
		var after := text.substr(item.get_end()).strip_edges().to_lower()
		var before := text.left(item.get_start()).strip_edges().to_lower()
		if bare and not _names_note(letter, before, after, has_arpeggio or chord_words):
			continue
		var root_pc := _pitch(letter, item.get_string(2))
		var chord_kind := int(SUFFIXES.get(suffix, kind))
		if chord_kind < 0 and (has_bass or after.begins_with("和弦") or after.begins_with("chord") or text == letter):
			chord_kind = 0
		var chord := {"root": root_pc}
		if chord_kind >= 0:
			chord.kind = chord_kind
		if has_bass:
			var bass := _pitch(item.get_string(4), item.get_string(5))
			var tones: Array = Chords.definition(chord_kind).get("full_tones", [])
			var degree := tones.find(posmod(bass - root_pc, 12))
			if degree < 0:
				return {"unsupported": true}
			chord.inversion = degree
		distinct[chord] = true

	if distinct.size() == 1:
		result.merge(distinct.keys()[0], true)
	elif distinct.is_empty() and kind >= 0 and (has_arpeggio or chord_words or _regex("[大屬小掛減增]").search(text) or lower in ["major", "minor", "diminished", "augmented"]):
		result.kind = kind
	if has_arpeggio:
		result.mode = "arpeggio"
	elif chord_words or result.has("inversion") or distinct.size() > 1:
		result.mode = "inversion"
	for i in ORDINALS.size():
		if _regex(ORDINALS[i]).search(lower):
			result.inversion = i
			break
	return result


static func infer(title: String, section: String) -> Dictionary:
	var result := _extract(_normalize(title))
	var focus := _extract(_normalize(section))
	if focus.has("unsupported"):
		return {}
	if result.has("unsupported"):
		result.clear()
	# A new chord in the section takes precedence over the title's specific bass.
	if focus.has("root") or focus.has("kind"):
		result.erase("inversion")
		if focus.has("root") and focus.has("kind") and not focus.has("mode") and focus.kind > 1:
			result.mode = "inversion"
	result.merge(focus, true)
	if focus.get("mode") == "arpeggio" and not focus.has("count") and result.get("count", 3) != 3:
		result.erase("count")
		result.erase("first")
	if result.get("first", 1) + result.get("count", 3) - 1 > 6:
		result.erase("first")
	if not result.has("mode") and result.has("kind"):
		result.mode = "inversion"
	if result.get("mode") == "arpeggio" and (result.get("kind", 0) > 1 or result.get("inversion", 0) != 0 or result.get("count", 3) != 3):
		return {}
	return result
