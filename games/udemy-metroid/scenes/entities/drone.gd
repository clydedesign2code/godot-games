extends CharacterBody2D


const SPEED = 5.0
var player:CharacterBody2D
var dir:Vector2
var health := 3


	

func _physics_process(_delta: float) -> void:
	if player:
		print("go")
		dir = (player.position-position).normalized()
		velocity = dir*SPEED
		print(velocity)
		move_and_slide()


func _on_area_2d_body_entered(player_body: Node2D) -> void:
	player = player_body


func _on_area_2d_body_exited(_player_body: Node2D) -> void:
	player = null


func _on_collision_area_body_entered(_body: Node2D) -> void:
	explode()
	
func hit():
	health -=1 
	if health<= 0:
		explode()
		
		
func explode():
	$AnimatedSprite2D.hide()
	$ExplosionSprite.show()
	$AnimationPlayer.play("explode")
	
	
			
	await $AnimationPlayer.animation_finished
	queue_free()
	
	
func chain_reaction():
	for drone in get_tree().get_nodes_in_group("Drones"):
		if position.distance_to(drone.position)<100:
			drone.explode() 
		
	
