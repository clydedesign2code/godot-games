extends SceneTree
## Recreate the two near shots and their brush variants from the ink study.
var game
var hits := 0
var failures := 0
func _initialize():
    call_deferred("go")
func snap(label: String) -> void:
    for i in 3:
        await process_frame
        RenderingServer.force_draw(false,1./30.)
    var path: String = OS.get_cmdline_user_args()[0].path_join(label + ".png")
    if FileAccess.file_exists(path) or root.get_texture().get_image().save_png(path)!=OK:
        failures+=1
        push_error(label)
    else: hits+=1
func go():
    var args=OS.get_cmdline_user_args()
    if (args.size()!=1 or not args[0].is_absolute_path()
        or not DirAccess.dir_exists_absolute(args[0]) or not DirAccess.get_files_at(args[0]).is_empty()):
        printerr("Pass an empty absolute output directory.")
        quit(4)
        return
    game = load("res://main.tscn").instantiate()
    root.add_child(game)
    await process_frame
    game.command(KEY_I)
    game.command(KEY_H)
    var lab = game.content
    for scene in [3,4]:
        var shot = "cart" if scene==3 else "wheel"
        lab.build(scene)
        lab.playing = false
        lab.overlay = false
        lab.view_id=1
        lab.view()
        lab.pose(lab.PEAK[scene])
        var original=lab.options.duplicate()
        var lens=lab.world.cam.global_transform
        var span=lab.world.cam.size
        await snap(shot+"-base")
        var pinned = lab.hero.mesh_node().global_transform
        for mode in ["point","wash","scuff","side"]:
            var new_config = {"style":mode,"opacity":original.opacity,"tint":original.tint,"seed":original.seed}
            lab.refresh(new_config)
            lab.pose(lab.PEAK[scene])
            if (not lab.hero.mesh_node().global_transform.is_equal_approx(pinned)
                or not is_equal_approx(lab.t,lab.PEAK[scene]) or lab.options.tint!=original.tint
                or lab.options.seed!=original.seed or lab.options.opacity!=original.opacity
                or lab.world.cam.global_transform!=lens or lab.world.cam.size!=span):
                failures+=1
            await snap(shot+"-"+mode)
        lab.refresh(original)
        lab.pose(lab.PEAK[scene])
        await snap(shot+"-reset")
        if not lab.hero.tune({"water":.92 if scene==3 else .05}):
            failures+=1
        var live=lab.hero.parameters()
        live.water=original.water
        if original!=live: failures+=1
        lab.pose(lab.PEAK[scene])
        await snap(shot+"-other-water")
    game.queue_free()
    await process_frame
    if hits!=14: failures+=1
    print("PAIR_DONE ",hits," errors=",failures)
    quit(failures)
