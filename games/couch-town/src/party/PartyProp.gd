class_name PartyProp
extends CharacterBody2D

## Possession never locks a prop indefinitely: four seconds to aim, a visible
## 0.45 second windup, then one shove and a cooldown shared by every ghost.
signal shoved(prop: PartyProp, direction: Vector2)

const WINDUP_TIME := 0.45
const POSSESSION_TIME := 4.0
const COOLDOWN_TIME := 3.0
const SHOVE_SPEED := 140.0
const SHOVE_DRAG := 280.0
const POSSESSION_REACH := 26.0

var kind := "crate"
var delivered := false:
	set(value):
		delivered = value
		if value:
			release_possession()
			drop_carrier()
			push_velocity = Vector2.ZERO
			collision_layer = 0
			collision_mask = 0
		else:
			collision_layer = 4
			collision_mask = 2 | 4
		queue_redraw()
var carrier: Node2D = null:
	set(value):
		if is_instance_valid(carrier) and carrier.get("carried_prop") == self:
			carrier.set("carried_prop", null)
		if is_instance_valid(carrier) and carrier is PhysicsBody2D:
			carrier.remove_collision_exception_with(self)
			remove_collision_exception_with(carrier)
		carrier = value
		if is_instance_valid(carrier):
			var old_prop: Node2D = carrier.get("carried_prop")
			if is_instance_valid(old_prop) and old_prop != self:
				old_prop.call("drop_carrier")
			carrier.set("carried_prop", self)
			if carrier is PhysicsBody2D:
				carrier.add_collision_exception_with(self)
				add_collision_exception_with(carrier)
var possessor: Node2D = null
var last_shover: Node2D = null
var windup := 0.0
var cooldown := 0.0
var shove_direction := Vector2.RIGHT
var push_velocity := Vector2.ZERO

var _possession_left := 0.0
var _clock := 0.0
var _shape: CollisionShape2D


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	safe_margin = 0.02
	collision_layer = 0 if delivered else 4
	collision_mask = 0 if delivered else 2 | 4
	_shape = CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(17, 8) if kind == "coffin" else Vector2(10, 7)
	_shape.shape = box
	_shape.position = Vector2(0, -3)
	add_child(_shape)
	queue_redraw()


func begin_possession(pawn: Node2D) -> bool:
	if delivered or is_instance_valid(possessor) or is_instance_valid(carrier) or cooldown > 0.0:
		return false
	if not is_instance_valid(pawn) or not pawn.get("is_ghost") or not pawn.get("enabled"):
		return false
	if is_instance_valid(pawn.get("possessed")):
		return false
	if pawn.global_position.distance_to(global_position) > POSSESSION_REACH:
		return false
	possessor = pawn
	pawn.set("possessed", self)
	_possession_left = POSSESSION_TIME
	windup = 0.0
	push_velocity = Vector2.ZERO
	velocity = Vector2.ZERO
	queue_redraw()
	return true


func release_possession() -> void:
	var had_owner := is_instance_valid(possessor)
	if had_owner and possessor.get("possessed") == self:
		possessor.set("possessed", null)
	possessor = null
	windup = 0.0
	_possession_left = 0.0
	if had_owner:
		cooldown = maxf(cooldown, COOLDOWN_TIME)
	queue_redraw()


func start_shove(direction: Vector2) -> bool:
	if not is_instance_valid(possessor) or delivered or windup > 0.0 or cooldown > 0.0:
		return false
	if not possessor.get("is_ghost") or float(possessor.get("ghost_left")) <= 0.0:
		release_possession()
		return false
	shove_direction = direction.normalized()
	if shove_direction.is_zero_approx():
		shove_direction = possessor.get("facing")
	if shove_direction.is_zero_approx():
		shove_direction = Vector2.RIGHT
	windup = WINDUP_TIME
	queue_redraw()
	return true


func drop_carrier() -> void:
	carrier = null
	queue_redraw()


func tick(delta: float) -> void:
	_clock += delta
	cooldown = maxf(0.0, cooldown - delta)
	if delivered:
		return
	if not is_instance_valid(carrier):
		carrier = null
	elif carrier.get("is_ghost") or not carrier.get("enabled"):
		drop_carrier()
	if is_instance_valid(possessor):
		if not possessor.get("is_ghost") or not possessor.get("enabled") \
				or float(possessor.get("ghost_left")) <= 0.0:
			release_possession()
		else:
			_possession_left = maxf(0.0, _possession_left - delta)
			if _possession_left <= 0.0:
				release_possession()
			elif windup > 0.0:
				windup = maxf(0.0, windup - delta)
				if windup <= 0.0:
					_fire_shove()
	else:
		possessor = null
		windup = 0.0
	if carrier == null and push_velocity.length_squared() > 0.01:
		# Swept motion keeps a fast shove from tunnelling through a wall or prop.
		var collision := move_and_collide(push_velocity * delta)
		if collision != null:
			push_velocity = push_velocity.slide(collision.get_normal())
		push_velocity = push_velocity.move_toward(Vector2.ZERO, SHOVE_DRAG * delta)
	queue_redraw()


func _fire_shove() -> void:
	last_shover = possessor
	release_possession()
	push_velocity = shove_direction * SHOVE_SPEED
	shoved.emit(self, shove_direction)


func _exit_tree() -> void:
	release_possession()
	drop_carrier()
	last_shover = null


func _draw() -> void:
	var active := is_instance_valid(possessor)
	var color: Color = possessor.call("player_color") if active else Palette.PAPER
	var shake := Vector2.ZERO
	if active:
		shake.x = float(int(_clock * (30.0 if windup > 0.0 else 8.0)) % 3 - 1)
	PixelArt.ellipse(self, Rect2(-11 if kind == "coffin" else -7, -1, 22 if kind == "coffin" else 14, 5), Palette.SHADOW)
	if active:
		draw_arc(Vector2(0, -6), 14, 0, TAU, 16, Color(color, 0.70), 1.0)
	elif cooldown > 0.0:
		draw_rect(Rect2(-5, 3, 10.0 * cooldown / COOLDOWN_TIME, 1), Palette.STONE_DARK)
	draw_set_transform(shake)
	match kind:
		"coffin":
			_draw_coffin()
		"chair":
			_draw_chair()
		_:
			_draw_crate()
	draw_set_transform(Vector2.ZERO)
	if active:
		PixelFont.draw_text(self, Vector2(-3, -26), str(possessor.get("slot")), color, Palette.INK)
		if windup > 0.0:
			_draw_telegraph(color)
		else:
			draw_rect(Rect2(-5, -19, 10.0 * _possession_left / POSSESSION_TIME, 1), color)
	if delivered:
		draw_line(Vector2(-3, -18), Vector2(-1, -16), Palette.JADE, 1.0)
		draw_line(Vector2(-1, -16), Vector2(4, -22), Palette.JADE, 1.0)


func _draw_coffin() -> void:
	var border := PackedVector2Array([Vector2(-10, -10), Vector2(-7, -14), Vector2(8, -14),
		Vector2(11, -10), Vector2(9, 0), Vector2(-8, 0)])
	draw_colored_polygon(border, Palette.INK)
	draw_colored_polygon(PackedVector2Array([Vector2(-9, -9), Vector2(-6, -13), Vector2(7, -13),
		Vector2(10, -9), Vector2(8, -2), Vector2(-7, -2)]), Palette.VERMILION_DARK)
	draw_line(Vector2(-6, -12), Vector2(7, -12), Palette.VERMILION_LIGHT, 1.0)
	draw_rect(Rect2(-6, -10, 13, 6), Palette.VERMILION)
	draw_rect(Rect2(-1, -12, 3, 10), Palette.MUSTARD)
	draw_rect(Rect2(0, -10, 1, 5), Palette.VERMILION_DARK)
	draw_rect(Rect2(-1, -8, 3, 1), Palette.VERMILION_DARK)


func _draw_crate() -> void:
	draw_rect(Rect2(-7, -13, 14, 13), Palette.INK)
	draw_rect(Rect2(-6, -12, 12, 10), Palette.HONEY_DARK)
	draw_rect(Rect2(-6, -12, 12, 2), Palette.HONEY_LIGHT)
	draw_rect(Rect2(-6, -3, 12, 2), Palette.WOOD)
	draw_line(Vector2(-5, -10), Vector2(5, -3), Palette.HONEY_LIGHT, 2.0)
	draw_rect(Rect2(-5, -9, 1, 5), Palette.WOOD_DARK)
	draw_rect(Rect2(4, -9, 1, 5), Palette.WOOD_DARK)


func _draw_chair() -> void:
	draw_rect(Rect2(-6, -18, 12, 8), Palette.INK)
	draw_rect(Rect2(-5, -17, 10, 6), Palette.TEAL)
	draw_rect(Rect2(-5, -17, 10, 1), Palette.TEAL_LIGHT)
	draw_rect(Rect2(-6, -10, 2, 10), Palette.WOOD_DARK)
	draw_rect(Rect2(4, -10, 2, 10), Palette.WOOD_DARK)
	draw_rect(Rect2(-7, -8, 14, 5), Palette.INK)
	draw_rect(Rect2(-6, -8, 12, 3), Palette.MUSTARD)
	draw_rect(Rect2(-5, -3, 2, 5), Palette.WOOD)
	draw_rect(Rect2(4, -3, 2, 5), Palette.WOOD)


func _draw_telegraph(color: Color) -> void:
	var origin := Vector2(0, -4)
	var length := 17.0 + (1.0 - windup / WINDUP_TIME) * 5.0
	var tip := origin + shove_direction * length
	var side := shove_direction.orthogonal()
	draw_line(origin + shove_direction * 8, tip, color, 2.0)
	draw_line(tip, tip - shove_direction * 5 + side * 4, color, 2.0)
	draw_line(tip, tip - shove_direction * 5 - side * 4, color, 2.0)
