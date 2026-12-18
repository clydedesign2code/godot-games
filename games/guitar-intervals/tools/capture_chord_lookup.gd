extends SceneTree
## Save pictures of the lookup screens at computer and iPad sizes, for before/after records.
## Usage: godot --path games/guitar-intervals --script res://tools/capture_chord_lookup.gd -- --out=<dir> --tag=<before|after>
## Optional: --object=<name> (default chord-lookup), --states=C,Cm7-labels, --sizes=desktop,ipad-portrait, --date=YYYY-MM-DD
## File names carry the date, the object and the tag, so earlier records are never overwritten.

const SIZES := {
	"desktop": Vector2i(1360, 900),
	"ipad-landscape": Vector2i(1024, 768),
	"ipad-portrait": Vector2i(768, 1024),
}
## Chord lookup states: quality id, string count index, inversion, label mode, finger names.
const CHORD_STATES := {
	"C": [0, 0, 0, 0, false], # First view a new user sees: C major on strings 1-3.
	"Cm7-labels": [6, 1, 0, 2, true], # A fuller case: four strings, both labels and finger names.
	"C-open": [0, 0, 2, 2, true], # C/G with two open strings beside the nut.
}
const DEFAULT_STATES: Array[String] = ["C", "Cm7-labels"]

var out_dir := ""
var tag := "after"
var object_name := "chord-lookup"
var date := Time.get_date_string_from_system()
var states: Array[String] = DEFAULT_STATES
var sizes: Array[String] = []


func _initialize() -> void:
	sizes.assign(SIZES.keys())
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out_dir = argument.trim_prefix("--out=")
		elif argument.begins_with("--tag="):
			tag = argument.trim_prefix("--tag=")
		elif argument.begins_with("--date="):
			date = argument.trim_prefix("--date=")
		elif argument.begins_with("--object="):
			object_name = argument.trim_prefix("--object=")
		elif argument.begins_with("--states="):
			states.assign(argument.trim_prefix("--states=").split(","))
		elif argument.begins_with("--sizes="):
			sizes.assign(argument.trim_prefix("--sizes=").split(","))
	if out_dir.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Run with a real display and --out=<dir>")
		quit(2)
		return
	for state in states:
		if state != "intervals" and not CHORD_STATES.has(state):
			push_error("Unknown state: %s" % state)
			quit(2)
			return
	for size_name in sizes:
		if not SIZES.has(size_name):
			push_error("Unknown size: %s" % size_name)
			quit(2)
			return
	# Keep the user's keyboard: the window shows pictures only.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	create_timer(90).timeout.connect(func() -> void:
		push_error("Capture timed out")
		quit(2)
	)
	_run.call_deferred()


func frames(count: int = 4) -> void:
	for i in count:
		await process_frame


func save(name: String) -> void:
	await frames()
	RenderingServer.force_draw(false)
	var file := "%s_%s_%s_%s.png" % [date, object_name, name, tag]
	var path := out_dir.path_join(file)
	if FileAccess.file_exists(path):
		push_error("Refusing to overwrite %s" % file)
		print("CAPTURE %s SKIPPED: file exists" % file)
		return
	var image := root.get_texture().get_image()
	var result := image.save_png(path)
	print("CAPTURE %s %s %s" % [file, image.get_size(), "ok" if result == OK else "FAILED"])


func show_state(app: Control, state: String) -> void:
	if state == "intervals":
		# Interval lookup as it opens: the root on string 5 with the default interval.
		app._set_mode(0)
		return
	app._set_mode(4)
	var page: Control = app.inversion_practice
	var setup: Array = CHORD_STATES[state]
	page._set_root(0)
	page._set_quality(setup[0])
	page._set_count(setup[1])
	page._set_region(1)
	page._set_inversion(setup[2])
	page._set_display_mode(setup[3])
	page.finger_toggle.button_pressed = setup[4]


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var app: Control = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(app)
	await frames()
	for size_name in sizes:
		root.size = SIZES[size_name]
		app.page_scroll.scroll_vertical = 0
		await frames(6)
		for state in states:
			show_state(app, state)
			await frames(4)
			app.page_scroll.scroll_vertical = 0
			await save("%s_%s" % [state, size_name])
	print("CAPTURE DONE")
	quit(0)
