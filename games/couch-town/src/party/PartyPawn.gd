class_name PartyPawn
extends CharacterBody2D

## A body and its post-death spirit share a player slot. The director owns input,
## teams, round state and respawn placement; tick() is called once per physics step.
const GHOST_DURATION := 10.0
const HUMAN_SPEED := 62.0
const ZOMBIE_SPEED := 53.0
const GHOST_SPEED := 80.0
const HIT_GRACE := 0.30

var slot := 1
var faction := 0
var is_ghost := false
var hp := 3
var ghost_left := 0.0
var invulnerable := 0.0
var action_cooldown := 0.0
var push_velocity := Vector2.ZERO
var facing := Vector2.DOWN
var possessed: Node2D = null
var carried_prop: Node2D = null
var enabled := true
var attack_flash := 0.0

var _shape: CollisionShape2D
var _walk_time := 0.0
var _clock := 0.0
var _moving := false
var _hit_flash := 0.0


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	safe_margin = 0.02
	_shape = CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 4.0
	_shape.shape = circle
	_shape.position = Vector2(0, -2)
	add_child(_shape)
	_update_collision()
	queue_redraw()


func reset_at(pos: Vector2, team: int) -> void:
	_release_prop()
	faction = team
	is_ghost = false
	hp = 3 if faction == 0 else 10
	ghost_left = 0.0
	invulnerable = 1.2
	action_cooldown = 0.25
	attack_flash = 0.0
	_hit_flash = 0.0
	push_velocity = Vector2.ZERO
	velocity = Vector2.ZERO
	facing = Vector2.DOWN
	global_position = pos
	force_update_transform()
	_walk_time = 0.0
	_moving = false
	enabled = true
	_update_collision()
	queue_redraw()


func tick(delta: float, direction: Vector2) -> void:
	_clock += delta
	invulnerable = maxf(0.0, invulnerable - delta)
	action_cooldown = maxf(0.0, action_cooldown - delta)
	attack_flash = maxf(0.0, attack_flash - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	if not enabled:
		velocity = Vector2.ZERO
		_moving = false
		queue_redraw()
		return
	if is_ghost:
		ghost_left = maxf(0.0, ghost_left - delta)
	if not is_instance_valid(possessed):
		possessed = null
	var move := direction.limit_length(1.0)
	if move.length_squared() > 0.01:
		# Keep cardinal visual views while the director can use full analog aim.
		if absf(move.x) > absf(move.y):
			facing = Vector2.RIGHT if move.x > 0.0 else Vector2.LEFT
		else:
			facing = Vector2.DOWN if move.y > 0.0 else Vector2.UP
	if possessed != null:
		velocity = Vector2.ZERO
		_moving = false
		push_velocity = Vector2.ZERO
		queue_redraw()
		return
	var speed := GHOST_SPEED if is_ghost else (HUMAN_SPEED if faction == 0 else ZOMBIE_SPEED)
	velocity = move * speed + push_velocity
	move_and_slide()
	push_velocity = push_velocity.move_toward(Vector2.ZERO, 220.0 * delta)
	_moving = move.length_squared() > 0.01 and get_real_velocity().length_squared() > 1.0
	if _moving:
		_walk_time += delta
	else:
		_walk_time = 0.0
	queue_redraw()


## True means an actual hit landed, not that the target necessarily died.
func hurt(amount: int, from_pos: Vector2) -> bool:
	if not enabled or is_ghost or invulnerable > 0.0 or amount <= 0:
		return false
	hp = maxi(0, hp - amount)
	invulnerable = HIT_GRACE
	_hit_flash = 0.16
	var away := (global_position - from_pos).normalized()
	if away.is_zero_approx():
		away = -facing
	push_velocity = away * 55.0
	if hp == 0:
		become_ghost()
	queue_redraw()
	return true


func become_ghost() -> void:
	if is_ghost:
		return
	_release_prop()
	is_ghost = true
	hp = 0
	ghost_left = GHOST_DURATION
	invulnerable = 0.0
	action_cooldown = 0.20
	attack_flash = 0.0
	push_velocity = Vector2.ZERO
	velocity = Vector2.ZERO
	_update_collision()
	queue_redraw()


func player_color() -> Color:
	if slot == 4:
		return Color("b3a2ef")
	return Palette.player_colors(slot)[0]


func _update_collision() -> void:
	# Bodies do not trap one another at a respawn point; scenery still matters.
	collision_layer = 0 if is_ghost else 1
	collision_mask = 2 if is_ghost else 2 | 4


func _release_prop() -> void:
	if is_instance_valid(possessed) and possessed.has_method("release_possession"):
		possessed.call("release_possession")
	possessed = null
	if is_instance_valid(carried_prop) and carried_prop.has_method("drop_carrier"):
		carried_prop.call("drop_carrier")
	carried_prop = null


func _exit_tree() -> void:
	_release_prop()


func _draw() -> void:
	var color := player_color()
	if is_ghost:
		_draw_spirit(color)
		return
	PixelArt.ellipse(self, Rect2(-6, -2, 12, 4), Palette.SHADOW)
	var view := "front"
	if facing == Vector2.UP:
		view = "back"
	elif facing.x != 0:
		view = "side"
	var name := "idle" if faction == 0 else "js_stand"
	var phase := _clock
	if _moving:
		name = "walk" if faction == 0 else "hop"
		phase = floorf(fmod(_walk_time / (0.50 if faction == 0 else 0.60), 1.0) * 8.0) / 8.0
	if attack_flash > 0.0:
		name = "swing" if faction == 0 else "hop"
		phase = 1.0 - clampf(attack_flash / 0.32, 0.0, 1.0)
	var pose := PlayerPuppet.pose(name, view, phase)
	if faction == 0 and name in ["idle", "walk"]:
		pose["arm_a"] = Vector2(30, 70) if view == "side" else Vector2(25, 95)
	var colors := Palette.player_colors(slot)
	if slot == 4:
		colors[0] = player_color()
		colors[1] = player_color().darkened(0.28)
	var skin := Palette.skin_colors(slot)
	var look := PlayerPuppet.look("taoist" if faction == 0 else "jiangshi", {
		"shirt": colors[0], "shirt_dark": colors[1],
		"hair": colors[2], "hair_dark": colors[3],
		"skin": skin[0], "skin_shade": skin[1],
	})
	PlayerPuppet.draw(self, view, facing == Vector2.LEFT, pose, look)
	# Slot identity stays stable when the team's role rotates between rounds.
	PixelFont.draw_text(self, Vector2(-3, -39), str(slot), color, Palette.INK)
	var max_hp := 3 if faction == 0 else 10
	draw_rect(Rect2(-6, -32, 12, 3), Palette.INK)
	draw_rect(Rect2(-5, -31, 10.0 * hp / max_hp, 1), color)
	if invulnerable > 0.35:
		draw_arc(Vector2(0, -13), 15, 0, TAU, 16, Color(color, 0.65), 1)
	if _hit_flash > 0.0:
		draw_rect(Rect2(-4, -18, 9, 1), Palette.PAPER)
		draw_rect(Rect2(0, -22, 1, 9), Palette.PAPER)


func _draw_spirit(color: Color) -> void:
	var bob := floorf(sin(_clock * 5.0 + slot) * 1.5)
	var center := Vector2(0, -10 + bob)
	PixelArt.ellipse(self, Rect2(-5, -1, 10, 3), Palette.SHADOW_SOFT)
	PixelArt.ellipse(self, Rect2(center + Vector2(-6, -6), Vector2(12, 12)), Color(color, 0.22))
	PixelArt.ellipse(self, Rect2(center + Vector2(-4, -5), Vector2(8, 9)), color.lightened(0.18))
	draw_rect(Rect2(center + Vector2(-3, -2), Vector2(2, 2)), Palette.INK)
	draw_rect(Rect2(center + Vector2(1, -2), Vector2(2, 2)), Palette.INK)
	for k in range(3):
		draw_rect(Rect2(-3 + k * 2, center.y + 3 + (k + int(_clock * 6)) % 2, 2, 2), Color(color, 0.75))
	PixelFont.draw_text(self, Vector2(-3, -26), str(slot), color, Palette.INK)
	PixelFont.draw_text(self, Vector2(-3, 3), str(int(ceil(ghost_left))), Palette.PAPER, Palette.INK)
