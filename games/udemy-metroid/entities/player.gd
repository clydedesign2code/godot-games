extends CharacterBody2D


@export var SPEED := 100.0
@export var JUMP_VELOCITY := -400.0
signal shoot(pos:Vector2, dir:Vector2)
# track mouse direction
var raw_dir 
const gun_dir = {
	Vector2i(1,0): 0,
	Vector2i(1,1): 1,
	Vector2i(0,1): 2,
	Vector2i(-1,1): 3,
	Vector2i(-1,0): 4,
	Vector2i(-1,-1): 5,
	Vector2i(0,-1): 6,
	Vector2i(1,-1): 7,
}

# marker animate
func update_marker():
	$Marker.position = raw_dir*100

func animation():
	var adjust_dir = Vector2i(round(raw_dir.x),round(raw_dir.y))
	
	$Legs.flip_h = velocity.x<0
	$AnimationPlayer.current_animation = 'run' if velocity.x  else 'idle'
	$Torso.frame = gun_dir[adjust_dir]
	
func _physics_process(delta: float) -> void:
	raw_dir = get_local_mouse_position().normalized()
	# Animation
	animation()
	update_marker()
	
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta
		$AnimationPlayer.current_animation = 'jump'

	# Handle jump.
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = JUMP_VELOCITY
		
	# Handle Shotting
	if Input.is_action_just_pressed("shoot") and $ReloadTimer.time_left == 0:
		print("SHOOTING")
		shoot.emit(position, raw_dir)
		$ReloadTimer.start()
		# marker animation
		var tween = get_tree().create_tween()
		tween.tween_property($Marker,"scale",Vector2(0.1,0.1),0.3)
		tween.tween_property($Marker,"scale",Vector2(0.3,0.3),0.3)
		
		
		
	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	var direction := Input.get_axis("ui_left", "ui_right")
	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	move_and_slide()
