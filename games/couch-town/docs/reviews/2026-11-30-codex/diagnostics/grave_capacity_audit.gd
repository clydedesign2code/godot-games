extends Node
func _ready() -> void: call_deferred("run")
func frames(n: int) -> void:
	for i in range(n): await get_tree().physics_frame
func run() -> void:
	var night: Node = load("res://src/modes/NightRounds.tscn").instantiate()
	add_child(night)
	await frames(5)
	for b in get_tree().get_nodes_in_group("npc_brains"):
		b.active = false
		b.release()
	var p: Player = night.level.player(1)
	p.set_form(Player.Form.TAOIST)
	for i in [2,3,4,5]:
		var j: Player = night.level.player(i)
		j.set_away(false)
		j.set_form(Player.Form.JIANGSHI)
		j.die()
	await frames(200)
	var g: Graveyard = get_tree().get_first_node_in_group("graveyard")
	print("GRAVES initial coffins=",night.unburied_coffins()," plots=",g.free_plots())
	for i in [2,3,4,5]:
		var j: Player = night.level.player(i)
		var c: Coffin = j.coffin
		var index: int = mini(i-2,2)
		p.global_position = g.plot_global(index)
		c.global_position = g.plot_global(index)
		p.start_drag(c)
		var buried: bool = p.try_bury()
		p.stop_drag()
		await frames(3)
		print("GRAVES actor=",i," buried=",buried," free=",g.free_plots()," remaining_coffins=",night.unburied_coffins()," state=",night.state," result=",night.result)
	print("GRAVE_CAPACITY_AUDIT: DONE")
	get_tree().quit()
