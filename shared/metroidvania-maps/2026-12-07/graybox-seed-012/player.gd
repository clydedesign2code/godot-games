extends CharacterBody2D
## Graybox body: walk, jump, climb ladders, ride lifts. Generated file; numbers come from export_godot.py.

const SPEED := 260.0
const GRAVITY := 1800.0
const JUMP := 637.8
const CLIMB := 190.0
const LIFT := 330.0
const BODY := Vector2(26.0, 110.0)

var world
var climbing := false


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = BODY
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0, -BODY.y / 2.0)
	add_child(cs)
	floor_snap_length = 10.0
	floor_max_angle = deg_to_rad(50)
	z_index = 5


func _physics_process(delta: float) -> void:
	var dir := Input.get_axis("ui_left", "ui_right")
	var vdir := Input.get_axis("ui_up", "ui_down")
	var feet: String = world.tile_at(global_position + Vector2(0, -2))
	var mid: String = world.tile_at(global_position + Vector2(0, -BODY.y / 2.0))
	var below: String = world.tile_at(global_position + Vector2(0, 6))
	var on_ladder := feet == "H" or mid == "H" or (below == "H" and vdir > 0)
	var on_lift := feet == "^" or mid == "^"
	if on_ladder and (climbing or vdir != 0 or (velocity.y >= 0 and not is_on_floor())):
		climbing = true
	if not on_ladder:
		climbing = false
	if climbing:
		velocity = Vector2(dir * SPEED * 0.6, vdir * CLIMB)
		if feet != "H" and mid != "H" and vdir <= 0:
			velocity.y = 0
		if Input.is_action_just_pressed("ui_accept"):
			climbing = false
			velocity.y = -JUMP
	else:
		velocity.x = dir * SPEED
		if on_lift:
			velocity.y = -LIFT
		else:
			velocity.y += GRAVITY * delta
			if is_on_floor() and Input.is_action_just_pressed("ui_accept"):
				velocity.y = -JUMP
			if vdir > 0 and is_on_floor() and world.tile_at(global_position + Vector2(0, 4)) == "-":
				global_position.y += 10      # drop through a one-way platform
	move_and_slide()
	world.check_triggers(global_position)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-BODY.x / 2.0, -BODY.y, BODY.x, BODY.y), Color(0.2, 0.75, 1.0))
	draw_rect(Rect2(-BODY.x / 2.0, -BODY.y, BODY.x, 14), Color(1, 1, 1))
