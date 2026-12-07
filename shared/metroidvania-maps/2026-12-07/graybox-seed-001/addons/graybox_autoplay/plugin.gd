@tool
extends EditorPlugin
## Starts the main scene once the editor has finished loading, so a play tester only has to open the project.
## Turn it off in Project > Project Settings > Plugins, or delete addons/graybox_autoplay. Generated file.


func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	var fs := EditorInterface.get_resource_filesystem()
	while fs.is_scanning():
		await get_tree().create_timer(0.25).timeout
	if not EditorInterface.is_playing_scene():
		print("graybox autoplay: starting the main scene")
		EditorInterface.play_main_scene()


var _was_playing := false


func _process(_delta: float) -> void:
	var playing := EditorInterface.is_playing_scene()
	if playing and not _was_playing:
		_enlarge_game_window()
	_was_playing = playing


## The editor opens its floating Game window at the project's 1280x720 counted in screen pixels, which is half
## size on a Retina screen. Maximize it at every run start; the picture keeps its shape (keep_aspect in
## .godot/editor/project_metadata.cfg), so the game fills the screen the window is on.
func _enlarge_game_window() -> void:
	for i in 20:
		await get_tree().create_timer(0.25).timeout
		for w in EditorInterface.get_editor_main_screen().find_children("*", "Window", true, false):
			if w.visible and String(w.title).contains("(DEBUG)"):
				if w.mode == Window.MODE_WINDOWED:
					w.mode = Window.MODE_MAXIMIZED
					print("graybox autoplay: enlarged the game window")
				return
