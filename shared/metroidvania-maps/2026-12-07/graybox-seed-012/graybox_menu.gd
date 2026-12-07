extends "res://addons/game_menu/game_menu.gd"
## The shared game menu (Esc or pad Start) with this graybox's own save and load. Generated file.

const LABELS := {
	"move_left": "向左", "move_right": "向右", "move_up": "向上・爬梯", "move_down": "向下・爬梯",
	"jump": "跳躍", "map": "看全圖", "back_to_start": "回到起點", "show_secrets": "顯示秘密牆",
}


func _configure_menu() -> void:
	for action in LABELS:
		action_labels[action] = LABELS[action]
	add_settings_page("畫面大小", _screen_page)
	add_progress_actions(_save, _load)


func _screen_page(body: VBoxContainer) -> void:
	if Engine.has_method("is_embedded_in_editor") and Engine.call("is_embedded_in_editor"):
		_title(body, "在編輯器裡試玩時，畫面會跟著遊戲視窗放大縮小：把遊戲視窗拉大或放到最大即可。", 15).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	var world := get_tree().current_scene
	_button(body, "全螢幕／視窗", func():
		var win := get_window()
		win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN)
	for k in [1.0, 1.5, 2.0]:
		_button(body, "視窗 ×%s" % str(k), func():
			get_window().mode = Window.MODE_WINDOWED
			if world and world.has_method("fit_window"):
				world.fit_window(k))
	_button(body, "配合螢幕（預設）", func():
		get_window().mode = Window.MODE_WINDOWED
		if world and world.has_method("fit_window"):
			world.fit_window())


func _save() -> bool:
	var world := get_tree().current_scene
	return world != null and world.has_method("save_progress") and world.save_progress()


func _load() -> bool:
	var world := get_tree().current_scene
	return world != null and world.has_method("load_progress") and world.load_progress()
