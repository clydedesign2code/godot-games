class_name StateMachine
extends Node

@export var initial_state: State
@export var initial_state_name: StringName = &"idle"

var current_state: State
var states: Dictionary = {}

func _ready() -> void:
	for child in get_children():
		if child is State:
			states[_state_key(child.name)] = child
			child.state_machine = self

	if initial_state == null:
		initial_state = states.get(_state_key(initial_state_name)) as State

	if initial_state == null:
		push_error("State machine does not have initial state: " + String(initial_state_name))
		return

	current_state = initial_state
	current_state.enter()

func _physics_process(delta: float) -> void:
	if current_state:
		current_state.physics_update(delta)

func _process(delta: float) -> void:
	if current_state:
		current_state.update(delta)

func transition_to(state_name: String) -> void:
	var key := _state_key(state_name)
	if not states.has(key):
		push_error("State machine does not have state: " + state_name)
		return

	var next_state := states[key] as State
	if current_state == next_state:
		return

	if current_state:
		current_state.exit()

	current_state = next_state
	current_state.enter()

func _state_key(state_name: StringName) -> StringName:
	var normalized := String(state_name).to_snake_case().trim_suffix("_state")
	return StringName(normalized)
