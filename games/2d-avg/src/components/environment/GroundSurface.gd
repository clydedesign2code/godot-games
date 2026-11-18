@tool
extends Node2D

## Visual ground strip. The origin is the left end of the existing collision top.
## The walking line sits inside the visible top; this node adds no collision.
@export_range(32.0, 4000.0, 1.0) var width: float = 340.0:
	set(value):
		width = value
		queue_redraw()
@export_range(16.0, 400.0, 1.0) var body_height: float = 36.0:
	set(value):
		body_height = value
		queue_redraw()
@export_range(4.0, 28.0, 1.0) var top_depth: float = 20.0:
	set(value):
		top_depth = value
		queue_redraw()
@export var grass_color: Color = Color("779b64"):
	set(value):
		grass_color = value
		queue_redraw()
@export var earth_color: Color = Color("455951"):
	set(value):
		earth_color = value
		queue_redraw()
@export var detail_seed: int = 7:
	set(value):
		detail_seed = value
		queue_redraw()


func _draw() -> void:
	var back_y: float = -floorf(top_depth * 0.5)
	var front_y: float = top_depth + back_y
	var rng := RandomNumberGenerator.new()
	rng.seed = detail_seed

	# A brighter narrow top and a shaded face establish two distinct planes.
	draw_rect(Rect2(0.0, front_y, width, body_height - front_y), earth_color)
	draw_rect(Rect2(0.0, back_y, width, top_depth), grass_color)
	draw_rect(Rect2(0.0, back_y, width, 2.0), grass_color.lightened(0.13))
	draw_rect(Rect2(0.0, front_y, width, 4.0), grass_color.darkened(0.27))

	# Small broken patches give the top a readable surface without hiding feet.
	for index in range(int(width / 18.0)):
		var patch_x: float = floorf(rng.randf_range(2.0, width - 10.0))
		var patch_y: float = floorf(rng.randf_range(back_y + 3.0, front_y - 4.0))
		var patch_width: float = minf(rng.randi_range(3, 10), width - patch_x)
		var patch_color: Color = grass_color.lightened(0.10) if index % 3 else grass_color.darkened(0.10)
		draw_rect(Rect2(patch_x, patch_y, patch_width, 2.0), patch_color)

	# Broken sod hangs over the front lip; its baseline stays horizontal.
	for index in range(int(width / 26.0)):
		var sod_x: float = index * 26.0 + rng.randi_range(0, 12)
		var sod_width: float = minf(rng.randi_range(6, 14), width - sod_x)
		draw_rect(Rect2(sod_x, front_y + 3.0, sod_width, rng.randi_range(2, 5)), grass_color.darkened(0.20))

	# Sparse broad stone facets carry the thickness, rather than dense texture.
	var face_start: float = front_y + 10.0
	var face_height: float = body_height - face_start - 4.0
	if face_height >= 8.0:
		for index in range(int(width / 46.0)):
			var stone_x: float = index * 46.0 + rng.randi_range(3, 14)
			var stone_y: float = floorf(rng.randf_range(face_start, body_height - 12.0))
			var stone_width: float = minf(rng.randi_range(18, 32), width - stone_x)
			var stone_height: float = minf(rng.randi_range(8, 22), body_height - stone_y - 2.0)
			var points := PackedVector2Array([
				Vector2(stone_x + 4.0, stone_y),
				Vector2(stone_x + stone_width, stone_y),
				Vector2(stone_x + stone_width - 4.0, stone_y + stone_height),
				Vector2(stone_x, stone_y + stone_height),
			])
			draw_colored_polygon(points, earth_color.lightened(0.09 if index % 3 else 0.16))

	# A darker lower edge keeps floating platforms visibly solid.
	draw_rect(Rect2(0.0, body_height - 3.0, width, 3.0), earth_color.darkened(0.16))
