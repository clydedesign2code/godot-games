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
