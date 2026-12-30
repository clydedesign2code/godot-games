extends Node
var app
var folder := ""
var failures := 0
var written := 0
var drawn := 0

func _ready() -> void:
	RenderingServer.frame_post_draw.connect(_drawn)

func _drawn() -> void:
	drawn += 1

func next_frame() -> void:
	var start := Time.get_ticks_msec()
	var previous := drawn
	await get_tree().process_frame
	while previous == drawn:
		if not RenderingServer.render_loop_enabled or Time.get_ticks_msec()-start > 200:
			RenderingServer.force_draw(false,1.0/30.0)
		if previous != drawn:
			break
		if Time.get_ticks_msec()-start > 5000:
			push_error("No GPU frame available")
			get_tree().quit(4)
			return
		await get_tree().process_frame

func run(game: Node, args: PackedStringArray) -> void:
	app = game
	folder = args[1] if args.size()==2 else ""
	if folder == "" or not DirAccess.dir_exists_absolute(folder):
		get_tree().quit(4)
		return
	if not DirAccess.get_files_at(folder).is_empty():
		printerr("Please use an empty output folder.")
		get_tree().quit(4)
		return
	var is_movie := args[0] in ["--movie","--sizing","--ink-film"]
	if args[0]=="--ink-film":
		await ink_movie()
	elif args[0]=="--ink-verify":
		await ink_verify()
	elif is_movie:
		await movie(args[0]=="--sizing")
	else:
		await verify()
	var expected := 552 if is_movie else (48 if args[0]=="--ink-verify" else 62)
	if written != expected:
		failures += 1
		push_error("Expected %d frames, wrote %d"%[expected,written])
	print("STUDY_DONE frames=",written," failed=",failures)
	get_tree().quit(0 if failures==0 else 1)

func shot(label: String) -> void:
	await next_frame()
	await next_frame()
	var pic := get_viewport().get_texture().get_image()
	if pic.save_png(folder.path_join(label+".png")) != OK:
		failures += 1
		return
	written += 1

func verify() -> void:
	for i in [0,1,3,4,5]:
		app.content.view(i)
		app.content.painter.set_accents(false)
		await shot("v%d-clean"%i)
		app.content.painter.set_accents(true)
		await shot("v%d-static"%i)
	app.content.view(3)
	for j in 4:
		var name_tool: String = app.TOOLS[j]
		app.content.tool(name_tool)
		app.content.painter.stop_spray(app.content.wall,0)
		app.content.pose(-0.32)
		await shot(name_tool+"-before")
		app.content.flick(name_tool,0.63,0.18,true,71)
		app.content.pose(0.10)
		await shot(name_tool+"-air")
		app.content.pose(0.61)
		await shot(name_tool+"-set")
		app.content.painter.stop_spray(app.content.wall,0)
		await shot(name_tool+"-base")
		app.content.flick(name_tool,0.63,0.18,true,71)
		app.content.pose(2.40)
		await shot(name_tool+"-end")
	app.content.painter.stop_spray(app.content.wall,0)
	app.content.view(3,-21.0)
	app.content.pose(0.61)
	await shot("angle-a")
	app.content.view(3,18.0)
	await shot("angle-b")
	app.content.view(3,-21.0)
	await shot("angle-a-return")
	for d in [3.0,8.0]:
		app.content.static_marks(d,1.0)
		app.content.tool("round")
		for view in [0,1,5]:
			app.content.view(view)
			await shot("v%d-d%d"%[view,d])
	app.content.static_marks()
	app.content.view(1)
	for tool in ["bristle","flat"]:
		for variant in [0,1,2]:
			var w: float = 1.0 if tool=="bristle" else [0.50,1.00,1.65][variant]
			var d: float = [1.0,3.0,8.0][variant] if tool=="bristle" else 1.0
			app.content.flick(tool,0.54,0.08,true,71,0.66,0.50,0.76,d,w)
			app.content.pose(0.10)
			await shot("%s-%d-flight"%[tool,variant])
			app.content.pose(0.61)
			await shot("%s-%d-land"%[tool,variant])
			app.content.painter.stop_spray(app.content.wall,0)
	app.switch(4)
	await shot("density")
	app.switch(5)
	await shot("width")
	app.switch(1)
	await shot("tools")
	app.switch(2)
	await shot("paper")
	app.switch(3)
	app.content.look("gold","veil")
	await shot("mill-gold")
	app.content.look("rose","veil")
	await shot("mill-rose")
	app.content.look("blue","veil")
	await shot("mill-blue")
	app.content.view(1)
	app.content.look("gold","knife")
	app.content.painter.set_marks(false)
	await shot("mill-plain")
	app.content.painter.set_marks(true)
	await shot("mill-knife")
	app.content.set_time(1.3)
	await shot("mill-turn")
	app.switch(0)
	await shot("returned")

func caption(title: String, note: String) -> void:
	for child in app.hub.get_children():
		child.free()
	app.hub.visible = true
	app.background(Rect2(42,43,570,92),Color("fbf6ebf7"),13)
	app.label_at(title,66,55,30,Color("19383c"),true)
	app.label_at(note,68,99,17,Color("8b4832"))

func movie(sizing:=false) -> void:
	# Pose the same geometry used for interaction, slow down only the gesture.
	var rate := 30
	var steps := 111
	var prelude := 54
	var total := 2*prelude+4*steps
	var court: Node3D = app.content
	court.view(0)
	var choices := [0.36,0.54,0.81,0.47]
	var wet := [0.12,0.12,0.15,0.74]
	var names := ["硬毛刷撥彈","圓筆輕敲","扁刷斜甩","飽水大筆"]
	var notes := ["細點散開，柱腳的舊漬保留","主滴周圍跟著小點","三束顏料沿甩筆方向散開","濕底讓大滴邊緣散開"]
	var shots := [1,3,3,1]
	var tools: Array = ["bristle","bristle","flat","flat"] if sizing else app.TOOLS.duplicate()
	var widths := [1.0,1.0,0.50,1.65] if sizing else [1.0,1.0,1.0,1.0]
	var densities := [1.0,8.0,1.0,1.0] if sizing else [1.0,1.0,1.0,1.0]
	if sizing:
		choices = [0.54,0.54,0.54,0.54]
		wet = [0.08,0.08,0.08,0.08]
		shots = [1,1,1,1]
		names = ["硬毛刷    一般密度","硬毛刷    8 倍密度","窄扁刷    35 mm","寬扁刷    114 mm"]
		notes = ["固定刷頭寬度，先看主滴輪廓","細點填入主滴間，留白依然可見","固定密度與滴數，觀察刷面","刷面變寬，顏料橫向展開"]
		court.tool("bristle")
		caption("墨點庭院    /    密度與筆寬","同一面牆    ·    同一力道    ·    兩組對照")
	else:
		caption("墨點庭院    /    局部噴濺","Godot 3D     ·     先看柱腳與牆根的舊漬")
	for i in 4:
		await next_frame()
	for frame in total:
		if frame < prelude:
			court.swing(-9.0+9.0*smoothstep(0.0,1.0,float(frame)/prelude))
		elif frame < prelude+4*steps:
			var j := floori(float(frame-prelude)/steps)
			var local := (frame-prelude)%steps
			if local == 0:
				court.view(shots[j])
				court.flick(tools[j],choices[j],wet[j],true,71,0.66 if sizing else 0.71,0.50,0.76 if sizing else 0.75,densities[j],widths[j])
				caption("0%d    %s    /    力道 %.2f" % [j+1,names[j],choices[j]],notes[j]+"     ·     飛行慢放")
			var u := float(local)/float(steps-1)
			var t := -0.31+0.31*minf(u/0.119,1.0)
			if u>0.119:
				t = (u-0.119)*0.82
			if u>0.60:
				t = 0.481*0.82 + (u-0.60)*4.12
			court.pose(t)
			court.swing(-7.0+13.0*smoothstep(0.12,0.90,u))
		else:
			if frame == prelude+4*steps:
				court.view(0)
				court.painter.stop_spray(court.wall,0)
				if sizing: court.tool("bristle")
				caption("回到原來的牆面","飛滴淡出後，靜態點綴保留在原位")
			court.swing(7.0*(1.0-smoothstep(float(total-prelude),float(total),float(frame))))
		await next_frame()
		var pic := get_viewport().get_texture().get_image()
		if pic.save_jpg(folder.path_join("f%04d.jpg"%frame),0.97) != OK:
			failures += 1
			return
		written += 1
		if frame%rate == 0:
			print("PAINT_FRAME ",frame,"/",total)

func ink_verify() -> void:
	app.switch(6)
	var lab = app.content
	lab.overlay = false
	lab.paint_labels()
	await shot("technique")
	lab.take_key(KEY_A)
	await shot("sample-off")
	lab.take_key(KEY_A)
	lab.pose(.39)
	await shot("sample-draw")
	lab.pose(lab.PEAK[0])
	await shot("sample-return")
	for i in range(1,6):
		var id: String = ["","wear","wipe","stop","spin","scroll"][i]
		lab.build(i)
		lab.overlay = false
		lab.view()
		for q in [["start",0.0],["during",[0.,.38,.73,.789,.812,2.41][i]],["on",lab.PEAK[i]]]:
			lab.pose(q[1])
			await shot(id+"-"+q[0])
		lab.take_key(KEY_A)
		await shot(id+"-off")
		lab.take_key(KEY_A)
		lab.yaw = 24.
		lab.view()
		await shot(id+"-turn")
		lab.yaw = 0.
		lab.view()
		lab.pose(lab.DURATION[i])
		await shot(id+"-end")
		lab.pose(lab.PEAK[i])
		await shot(id+"-return")
		lab.view_id = 1
		lab.view()
		await shot(id+"-near")
		if i==1:
			lab.view_id = 2
			lab.view()
			await shot("wear-wide")
			lab.take_key(KEY_A)
			await shot("wear-wide-off")
		if i==4:
			lab.view_id = 0
			lab.view()
			lab.pose(lab.DURATION[i])
			lab.take_key(KEY_A)
			await shot("spin-end-off")
		if i==5:
			lab.view_id = 0
			lab.view()
			lab.pose(3.43)
			await shot("scroll-outward")

func frame_jpg(frame: int) -> void:
	await next_frame()
	var pic := get_viewport().get_texture().get_image()
	if pic.save_jpg(folder.path_join("f%04d.jpg"%frame),.97)!=OK:
		failures += 1
		return
	written+=1

func lower_caption(title: String,note: String) -> void:
	for child in app.hub.get_children():child.free()
	app.hub.visible = true
	app.background(Rect2(41,855,558,105),Color("fbf6ebf7"),12)
	app.background(Rect2(66,875,5,65),Color("ac4b2f"),1)
	app.label_at(title,91,867,31,Color("19383c"),true)
	app.label_at(note,93,913,18,Color("8b4832"))

func ink_movie() -> void:
	app.switch(6)
	var lab = app.content
	lab.overlay = false
	lab.paint_labels()
	lab.playing = false
	for i in 4:await next_frame()
	# This is a fixed-step render from the interactive scene. The GPU clock
	# never drives the ink or the props. No frame interpolation is used.
	var cuts := [0,70,126,217,310,405,552]
	for j in 6:
		var len_frames: int = cuts[j+1]-cuts[j]
		if j>0:
			lab.build(j)
			lab.overlay = false
			lab.view()
			lab.playing = false
		match j:
			1:lower_caption("01    柱腳    /    乾掃","斜看木頭一角，磨痕留在木面。")
			2:lower_caption("02    拂塵    /    側鋒","灰塵散去，水輪圖記留下來。")
			3:caption("03    急停    /    飛白","輪子鎖住的瞬間，後輪帶起一筆乾土。")
			4:lower_caption("04    啟輪    /    濕墨","只跟著第一個輪斗起筆，轉順後消退。")
			5:lower_caption("05    半月渡    /    地圖試筆","從泉林繞過懸渠。最後一筆，從輪井回渡口。")
		for i in 2:await next_frame()
		for k in len_frames:
			var u := float(k)/(len_frames-1)
			var seconds:float = u*lab.DURATION[j]
			match j:
				0:seconds = .03+maxf(0.,u-.06)*1.85
				1:
					seconds = minf(1.3,1.97*u)
					lab.yaw = -16.+36.*smoothstep(.0,1.,u)
				2:
					seconds = lerpf(.0,2.06,u)
					lab.yaw = -14.+15.*smoothstep(.0,1.,u)
				3:
					seconds = .19+minf(.50,u*1.94)+clampf(u-.258,0.,.48)*.9375+maxf(0.,u-.738)*2.84
					lab.yaw = -7.+18.*smoothstep(.1,.98,u)
				4:
					seconds = 2.50*u
					lab.yaw = 10.-23.*smoothstep(.0,1.,u)
				5:
					seconds = 5.18*u
					lab.yaw = -11.+13.*smoothstep(.0,.88,u)
			lab.pose(seconds)
			if j!=0:lab.view()
			await frame_jpg(cuts[j]+k)
		print("INK_SHOT ",j," / ",written)
