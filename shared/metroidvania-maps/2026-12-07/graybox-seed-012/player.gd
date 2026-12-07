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
	var dir := Input.get_axis("move_left", "move_right")
	var vdir := Input.get_axis("move_up", "move_down")
	var feet: String = world.tile_at(global_position + Vector2(0, -2))
	var mid: String = world.tile_at(global_position + Vector2(0, -BODY.y / 2.0))
	var below: String = world.tile_at(global_position + Vector2(0, 6))
	var on_ladder := feet == "H" or mid == "H" or (below == "H" and vdir > 0)
	var on_lift := feet == "^" or mid == "^"
	var fc: Vector2i = world.cell_of(global_position + Vector2(0, -2))
	# The top tile of a ladder is the standing row beside it, and its bottom edge holds you like that floor:
	# climbing up ends standing level with the floor (walk straight off), Down climbs back down, Jump jumps.
	var ladder_top: bool = feet == "H" and world.tile(fc.x, fc.y - 1) != "H"
	if ladder_top and vdir <= 0 and (climbing or velocity.y >= 0):
		climbing = false
		global_position.y = (fc.y + 1) * world.T - 1
		velocity = Vector2(dir * SPEED, 0)
		if Input.is_action_just_pressed("jump"):
			velocity.y = -JUMP
		move_and_slide()
		world.check_triggers(global_position)
		queue_redraw()
		return
	if on_ladder and (climbing or vdir != 0 or (velocity.y >= 0 and not is_on_floor())):
		climbing = true
	if not on_ladder:
		climbing = false
	if climbing:
		velocity = Vector2(dir * SPEED * 0.6, vdir * CLIMB)
		if feet != "H" and mid != "H" and vdir <= 0:
			velocity.y = 0
		if Input.is_action_just_pressed("jump"):
			climbing = false
			velocity.y = -JUMP
	else:
		velocity.x = dir * SPEED
		if on_lift and feet == "^" and world.tile(fc.x, fc.y - 1) != "^":
			# top of a lift: stand on it, level with the floor beside it; walk off or jump
			global_position.y = (fc.y + 1) * world.T - 1
			velocity.y = 0
			if Input.is_action_just_pressed("jump"):
				velocity.y = -JUMP
		elif on_lift:
			velocity.y = -LIFT
		else:
			velocity.y += GRAVITY * delta
			if is_on_floor() and Input.is_action_just_pressed("jump"):
				if vdir > 0 and world.tile_at(global_position + Vector2(0, 4)) == "-":
					global_position.y += 10      # Down + Jump on a thin platform: drop through it
				else:
					velocity.y = -JUMP
	move_and_slide()
	world.check_triggers(global_position)
	queue_redraw()


var facing := 1.0


func _draw() -> void:
	if velocity.x != 0:
		facing = signf(velocity.x)
	var r := Rect2(-BODY.x / 2.0, -BODY.y, BODY.x, BODY.y)
	draw_rect(r, Color(0.98, 0.96, 0.92))
	draw_rect(r, Color(0.08, 0.08, 0.1), false, 3)
	draw_circle(Vector2(facing * BODY.x * 0.22, -BODY.y + 14), 3.5, Color(0.08, 0.08, 0.1))
