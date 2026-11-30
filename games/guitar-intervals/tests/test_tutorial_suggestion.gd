extends SceneTree
const Suggestion = preload("res://src/trainer/tutorial_suggestion.gd")
var failures := 0


func expect(title: String, section: String, expected: Dictionary) -> void:
	var actual := Suggestion.infer(title, section)
	if actual != expected:
		failures += 1
		push_error("%s | %s → %s (expected %s)" % [title, section, actual, expected])


func _initialize() -> void:
	expect("The 2 Arpeggio Shapes That Will 10x Your Soloing", "", {"mode": "arpeggio"})
	expect("How To Play The Cm7 Chord On Guitar - Guvna Guitars", "", {"mode": "inversion", "kind": 6, "root": 0})
	expect("Minor arpeggios", "", {"mode": "arpeggio", "kind": 1})
	expect("F Major Arpeggios", "", {"mode": "arpeggio", "root": 5, "kind": 0})
	expect("The 2 Arpeggio Shapes", "Cm7/E♭・第 2–5 弦", {"mode": "inversion", "root": 0, "kind": 6, "inversion": 1, "count": 4, "first": 2})
	expect("The Cm7 Chord", "第一轉位，234弦", {"mode": "inversion", "root": 0, "kind": 6, "inversion": 1, "count": 3, "first": 2})
	expect("Cmaj7/G", "第一轉位", {"mode": "inversion", "root": 0, "kind": 4, "inversion": 1})
	expect("D minor arpeggios", "这段练 F 大三和弦琶音，第六到四弦", {"mode": "arpeggio", "root": 5, "kind": 0, "count": 3, "first": 4})
	expect("How to play Dm", "練 F#m7/A 和弦，strings 2–5", {"mode": "inversion", "root": 6, "kind": 6, "inversion": 1, "count": 4, "first": 2})
	expect("Cm7", "A minor pentatonic scale", {})
	expect("E major pentatonic", "", {})
	expect("Cm7 arpeggio", "", {})
	expect("C7sus4 chord", "", {})
	expect("Cadd9 chord", "", {})
	expect("C/D", "", {})
	expect("A chord for beginners", "", {"mode": "inversion"})
	expect("Getting a better tone", "01:13", {})
	expect("Major and minor arpeggios", "", {"mode": "arpeggio"})
	expect("Cm7 to F7 chord changes", "", {"mode": "inversion"})
	expect("Bb half-diminished seventh chord", "", {"mode": "inversion", "root": 10, "kind": 12})
	expect("Dbm7b5", "", {"mode": "inversion", "root": 1, "kind": 12})
	expect("CM7", "", {"mode": "inversion", "root": 0, "kind": 4})
	expect("G7/B", "", {"mode": "inversion", "root": 7, "kind": 5, "inversion": 1})
	expect("C大七和弦第二转位", "", {"mode": "inversion", "root": 0, "kind": 4, "inversion": 2})
	expect("Arpeggios", "小三和弦琶音 4·5·6 弦", {"mode": "arpeggio", "kind": 1, "count": 3, "first": 4})
	expect("A major breakthrough!", "", {})
	expect("a major guide", "", {})
	expect("A Major Arpeggio", "", {"mode": "arpeggio", "kind": 0, "root": 9})
	expect("How to play an A chord", "", {"mode": "inversion", "kind": 0, "root": 9})
	expect("11 ways to play", "練習 Cm7", {"mode": "inversion", "kind": 6, "root": 0})
	expect("Minor arpeggio", "Dm7", {"mode": "inversion", "root": 2, "kind": 6})
	expect("Seventh chord arpeggios", "", {})
	expect("C6 & Gm7", "", {"mode": "inversion"})
	expect("B flat Minor Arpeggios", "", {"mode": "arpeggio", "kind": 1, "root": 10})
	expect("降B小七和弦", "第 1 轉位 · 2345", {"mode": "inversion", "kind": 6, "root": 10, "count": 4, "first": 2, "inversion": 1})
	expect("C7 chord strings 2–5", "D major arpeggios", {"mode": "arpeggio", "kind": 0, "root": 2})
	print("Tutorial suggestion parser: ", "PASS" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
