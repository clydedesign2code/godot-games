class_name PlayerWalkState
extends State

func enter() -> void:
	pass # 日後播放 walk 動畫

func physics_update(delta: float) -> void:
	var player := state_machine.get_parent() as Player
	if not player:
		return

	player.simulate_platform_motion(delta)

	if not player.is_on_floor():
		state_machine.transition_to("air")
	elif not player.has_move_input():
		state_machine.transition_to("idle")
