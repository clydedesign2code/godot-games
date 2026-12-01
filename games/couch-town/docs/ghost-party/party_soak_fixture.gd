extends Node2D
func _ready() -> void: call_deferred("run")
func run() -> void:
    var game: Node2D = load("res://src/modes/GhostParty.gd").new()
    add_child(game)
    game.start_match()
    var max_deliveries := 0
    var ghost_frames := 0
    var pos_frames := 0
    for i in range(25000):
        await get_tree().physics_frame
        max_deliveries = maxi(max_deliveries, game.delivered_count)
        for pawn in game.players:
            if pawn.is_ghost: ghost_frames += 1
            if pawn.possessed != null: pos_frames += 1
        if game.state in ["result", "match_over"] and game.result_time > 1.3:
            print("SOAK round=",game.round_index+1," winner=",game.round_winner," delivered=",game.delivered_count," scores=",game.scores)
            if game.state == "match_over": break
            game.advance()
    print("SOAK DONE max_delivery=",max_deliveries," ghost_frames=",ghost_frames," possession_frames=",pos_frames)
    game.queue_free()
    await get_tree().process_frame
    get_tree().quit()
