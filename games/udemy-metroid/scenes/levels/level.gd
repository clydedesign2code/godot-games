extends Node2D

var bullets_scen = preload("res://scenes/bullets/bullet.tscn")
# Called when the node enters the scene tree for the first time.


func _ready() -> void:
	print(get_tree().get_nodes_in_group("Drones"))


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass

# handle shooting
func _on_player_shoot(pos:Vector2, dir:Vector2) -> void:
	var bullet = bullets_scen.instantiate() as Area2D
	$Bullets.add_child(bullet)
	bullet.setup(pos, dir)
	print(pos)
	print(dir)
