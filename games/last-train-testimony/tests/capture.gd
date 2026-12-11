extends SceneTree

## 截圖（需要有視窗的環境；Linux 雲端可用 xvfb-run）：
##   LTT_SEED=3 xvfb-run -a godot --path games/last-train-testimony --rendering-driver opengl3 -s res://tests/capture.gd
## 輸出到 docs/screens/，檔名帶日期，不覆蓋舊圖。

const DATE := "2026-12-11"


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://docs/screens/%s_%s.png" % [DATE, name])
	img.save_png(path)
	print("saved ", path)


func _initialize() -> void:
	root.size = Vector2i(960, 540)
	var main: Control = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	await _shot("01_start")
	var car: TrainCar = main.car
	# 選一張需要目標的牌並懸停第一個目標
	for id in car.playable_ids():
		if not main.INSTANT_CARDS.has(id) and car.card_block_reason(id) == "" and id != "accuse":
			main.select_card(id)
			main._on_cell_hovered(car.card_targets(id)[0])
			break
	await _shot("02_card_preview")
	main.select_card(main.selected)
	main.end_turn()
	main._on_cell_hovered(car.player + Vector2i(-1, 0))
	await _shot("03_tunnel")
	main.end_turn()
	await _shot("04_flicker")
	quit(0)
