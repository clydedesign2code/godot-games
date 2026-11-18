class_name PlayerAirState
extends State

func enter() -> void:
	pass # 日後依 velocity.y 播放 jump / fall 動畫

func physics_update(delta: float) -> void:
	var player := state_machine.get_parent() as Player
	if not player:
		return

	player.simulate_platform_motion(delta)

	if player.is_on_floor():
		state_machine.transition_to("walk" if player.has_move_input() else "idle")
