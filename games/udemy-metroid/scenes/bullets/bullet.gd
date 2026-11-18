extends Area2D

var direction : Vector2
var speed:=50

# set up position
func setup(pos:Vector2, dir:Vector2):
	position = pos+dir*16
	direction = dir

func tween_bullet():
	var tween = get_tree().create_tween()
	tween.tween_property($Sprite2D,"scale",Vector2(2,2),0.3)
	tween.tween_property($Sprite2D,"scale",Vector2(1,1),0.3)
# Called when the node enters the scene tree for the first time.

func _ready() -> void:
	tween_bullet()
	
	


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	position += direction * speed * delta


func _on_body_entered(body: Node2D) -> void:
	if "hit" in body:
		body.hit()
	#子弹能看到地面与DRONE，碰到就清除自己
	queue_free()
