extends SceneTree
## Run from the project with --disable-render-loop. The output folder must be empty.
const Scene=preload("res://return_path/return_path.tscn")
const Logic=preload("res://return_path/mechanism.gd")
const Phase=Logic.Phase
var game
var folder:String
var mode:String
var count:=0
var checks:=0
var failures:=0
func _initialize():
	call_deferred("go")

func expect(condition:bool,note:String):
	checks+=1
	if not condition:
		failures+=1
		push_error(note)

func key(k:int,pushed:=true,repeat:=false):
	var e:=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=pushed
	e.echo=repeat
	root.push_input(e,true)

func tap(k:int):
	key(k)
	key(k,false)

func joy(k:int,pushed:=true):
	var e:=InputEventJoypadButton.new()
	e.button_index=k
	e.pressed=pushed
	root.push_input(e,true)

func advance(n:int):
	for j in n:game.tick(1./30.)

func frame():
	await process_frame
	RenderingServer.force_draw(false,1./30.)

func snap(title:String,video:=false):
	await frame()
	var pic:=root.get_texture().get_image()
	var stem:=folder.path_join(title)
	var result:=pic.save_jpg(stem+".jpg",.97) if video else pic.save_png(stem+".png")
	if result!=OK or pic.get_size()!=Vector2i(1600,1000):
		failures+=1
		push_error("Output error "+title)
	count+=1

func pair(title:String):
	var before:Transform3D=game.room.cam.global_transform
	var height:float=game.state.height()
	var angle:float=game.state.angle
	var progress:float=game.state.wipe
	tap(KEY_H)
	await snap(title+"-on")
	tap(KEY_A)
	await snap(title+"-off")
	tap(KEY_A)
	tap(KEY_H)
	expect(before==game.room.cam.global_transform and height==game.state.height() and angle==game.state.angle and progress==game.state.wipe,"A/B changed pose "+title)

func proof():
	await snap("start")
	tap(KEY_V)
	advance(40)
	await snap("wide")
	tap(KEY_V)
	advance(40)
	key(KEY_SPACE)
	advance(25)
	await snap("brush")
	await pair("rub")
	key(KEY_SPACE,false)
	advance(24)
	await snap("rest")
	tap(KEY_ESCAPE)
	await snap("pause")
	tap(KEY_ESCAPE)
	key(KEY_SPACE)
	advance(38)
	expect(game.state.phase==Phase.ALIGN,"No alignment")
	await snap("rubbed")
	key(KEY_SPACE,false)
	advance(33)
	await snap("align")
	tap(KEY_V)
	advance(39)
	await snap("clue")
	tap(KEY_V)
	advance(40)
	tap(KEY_LEFT)
	advance(12)
	tap(KEY_SPACE)
	advance(5)
	expect(game.state.mistakes==1,"No failed alignment")
	await snap("wrong")
	advance(20)
	tap(KEY_LEFT)
	advance(9)
	tap(KEY_LEFT)
	advance(26)
	await snap("match")
	key(KEY_SPACE)
	advance(26)
	await snap("turn")
	tap(KEY_V)
	game.frame(0.,true)
	await snap("turn-close")
	await pair("detail")
	tap(KEY_V)
	game.frame(0.,true)
	await pair("hoist")
	advance(23)
	key(KEY_SPACE,false)
	advance(37)
	await snap("half")
	tap(KEY_BRACKETLEFT)
	tap(KEY_BRACKETLEFT)
	tap(KEY_BRACKETLEFT)
	advance(44)
	await snap("angle")
	tap(KEY_BACKSLASH)
	advance(58)
	key(KEY_SPACE)
	advance(40)
	await snap("rising")
	advance(9)
	key(KEY_SPACE,false)
	advance(9)
	await snap("ink")
	advance(50)
	expect(game.state.passed,"Route not found")
	await snap("read")
	await pair("chart")
	tap(KEY_V)
	advance(39)
	await snap("done")
	tap(KEY_H)
	await snap("whole")
	for k in 3:tap(KEY_BRACKETRIGHT)
	advance(40)
	await snap("side-view")
	for j in 8:
		game.restart(j)
		key(KEY_SPACE)
		advance(60)
		key(KEY_SPACE,false)
		tap(KEY_V)
		advance(30)
		await snap("mark"+str(game.state.target))
		tap(KEY_V)
		var d:int=posmod(game.state.target-game.state.slot,8)
		for a in mini(d,8-d):
			tap(KEY_LEFT if d<5 else KEY_RIGHT)
			advance(10)
		advance(30)
		tap(KEY_H)
		await snap("slot"+str(game.state.target))
		tap(KEY_H)
		tap(KEY_SPACE)
		advance(10)
		expect(game.state.phase==Phase.HOIST,"Unsolvable pose "+str(j))

func go():
	var argv:=OS.get_cmdline_user_args()
	if argv.size()!=2 or not argv[0].is_absolute_path() or not DirAccess.dir_exists_absolute(argv[0]) or not DirAccess.get_files_at(argv[0]).is_empty() or not argv[1] in ["--proof","--film","--test"]:
		printerr("Pass an empty output folder and --proof, --film, or --test.")
		quit(4)
		return
	folder=argv[0]
	mode=argv[1]
	game=Scene.instantiate()
	game.manual=true
	game.settings_path=folder.path_join("qa-ferry.cfg")
	root.add_child(game)
	current_scene=game
	for j in 4:await frame()
	if mode=="--proof":
		await proof()
	elif mode=="--film":
		await film()
	else:
		await test_inputs()
	print("RETURN_PATH ",mode," checks=",checks," pictures=",count," failures=",failures)
	current_scene.queue_free()
	await frame()
	await frame()
	quit(0 if failures==0 else 6)

func film():
	var start:=0.
	var held_height:=0.
	for i in 552:
		match i:
			23:key(KEY_SPACE)
			50:
				key(KEY_SPACE,false)
				start=game.state.wipe
				expect(start>.35 and start<.72,"Brush contact out of time")
			74:
				expect(game.state.wipe==start,"Brush did not stop")
				key(KEY_SPACE)
			102:
				expect(game.state.phase==Phase.ALIGN,"Figure still hidden")
				key(KEY_SPACE,false)
			147:tap(KEY_V)
			181:tap(KEY_V)
			208:tap(KEY_LEFT)
			221:tap(KEY_SPACE)
			255:
				expect(game.state.mistakes==1 and game.state.phase==Phase.ALIGN,"Missed stop")
				tap(KEY_LEFT)
			270:tap(KEY_LEFT)
			301:key(KEY_SPACE)
			342:
				key(KEY_SPACE,false)
				held_height=game.state.height()
				expect(held_height>.24 and held_height<.50,"Unexpected shutter position")
			369:
				expect(game.state.height()==held_height,"Winch drifted")
				key(KEY_SPACE)
			435:
				key(KEY_SPACE,false)
				expect(game.state.phase==Phase.READ,"Could not open")
			517:tap(KEY_H)
		game.tick(1./30.)
		await snap("f%04d"%i,true)
		if (i+1)%120==0:print("EXPOSURES ",count)
	expect(game.state.passed and count==552,"Short film")

func test_inputs():
	var visited:={}
	for fps in [15,30,60,120,165]:
		var steps:int=fps
		var m:=Logic.new()
		m.depress()
		for i in steps:m.update(1./float(steps))
		expect(absf(m.wipe-.63)<.004,"Sweep rate @ "+str(fps)+" was "+str(m.wipe))
		for i in steps:m.update(1./float(steps))
		expect(m.phase==Phase.ALIGN and m.ask_to_release,"Premature trial")
		m.release()
		for j in 3:
			m.aim(-1)
			for i in steps:m.update(1./float(steps))
		m.depress()
		for i in 2*steps:m.update(1./float(steps))
		expect(m.phase==Phase.HOIST and absf(m.drum-.626)<.024,"Reel rate @ "+str(fps)+" was "+str(m.drum))
		m.release()
		var lock:=m.drum
		for i in 3*steps:m.update(1./float(steps))
		expect(m.drum==lock and m.speed==0.,"Winch drifted @ "+str(fps))
		m.depress()
		for i in 4*steps:m.update(1./float(steps))
		expect(m.passed and m.sketch==1. and m.drum==1.,"No ending")
	game.restart(0)
	var s=game.state
	game.manual=false
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.manual=true
	expect(not game.menu and not paused,"First frame showed the pause menu")
	advance(40)
	expect(s.wipe==0. and game.room.births.count(-10.)==game.room.births.size(),"Dust at rest")
	tap(KEY_LEFT)
	expect(s.angle==0.,"Move before clearing")
	key(KEY_SPACE)
	game.manual=false
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.manual=true
	expect(game.menu and not s.held and s.wipe==0.,"Missed focus loss at contact")
	tap(KEY_ESCAPE)
	key(KEY_SPACE,false)
	key(KEY_SPACE)
	advance(22)
	var old=s.wipe
	var grains=game.room.births.duplicate()
	expect(old>.12 and old<.97,"Missing brush contact")
	key(KEY_SPACE,false)
	advance(60)
	expect(game.room.births==grains,"Unswept motes emitted during rest")
	expect(s.wipe==old and not game.room.dust.whisk.visible,"Release still rubbing")
	for j in game.room.dust.mote_data.size():
		expect(game.room.dust.flakes.multimesh.get_instance_transform(j).basis.x.length()<=.00002,"Dust stalled")
	tap(KEY_H)
	tap(KEY_A)
	var before_motes=game.room.births.duplicate()
	advance(4)
	expect(s.wipe==old and before_motes==grains and not game.room.dust.flakes.visible,"Switching decorations perturbed sweep")
	tap(KEY_H)
	tap(KEY_A)
	key(KEY_SPACE)
	advance(5)
	tap(KEY_ESCAPE)
	var frozen:=float(s.age)
	advance(15)
	expect(game.menu and frozen==s.age and not s.held,"Pause advanced time")
	tap(KEY_ESCAPE)
	key(KEY_SPACE,false)
	advance(8)
	var wiped=s.wipe
	advance(12)
	expect(not game.menu and wiped==s.wipe,"Resume with phantom press")
	key(KEY_SPACE)
	key(KEY_ENTER)
	key(KEY_SPACE,false)
	expect(s.held,"Second key held")
	advance(60)
	expect(s.phase==Phase.ALIGN and s.ask_to_release and s.mistakes==0 and s.wipe==1.,"Press-through")
	key(KEY_ENTER,false)
	expect(not s.held and not s.ask_to_release,"Last release did not reset latch")
	key(KEY_LEFT,true,true)
	expect(s.slot==0,"Keyboard autorepeat")
	tap(KEY_RIGHT)
	advance(9)
	expect(s.slot==7 and is_equal_approx(s.angle,-Logic.SLOT),"Right direction")
	tap(KEY_LEFT)
	advance(11)
	expect(s.slot==0 and absf(s.angle)<.00001,"Left inverse")
	joy(JOY_BUTTON_DPAD_LEFT)
	joy(JOY_BUTTON_DPAD_LEFT,false)
	advance(10)
	expect(s.slot==1 and game.pad,"Pad rotation")
	joy(JOY_BUTTON_A)
	advance(27)
	expect(s.mistakes==1 and s.rattle<=0. and s.phase==Phase.ALIGN and s.height()==0.,"One mistake, no lift or auto-repeat")
	joy(JOY_BUTTON_A,false)
	tap(KEY_V)
	advance(40)
	expect(game.room.zoom<1.6,"Review")
	tap(KEY_LEFT)
	tap(KEY_LEFT)
	expect(not s.show_clue and s.slot==3,"Return to the wheel")
	tap(KEY_SPACE)
	advance(23)
	expect(s.phase==Phase.HOIST and s.drum==0. and not s.held,"Tap waits for the selected slot")
	key(KEY_SPACE)
	advance(27)
	expect(s.drum>.1 and s.drum<.4 and game.room.wheel_arc.mesh_node().visible,"No initial ink arc")
	var cable=s.height()
	var wheel=s.angle
	var panel=game.room.panel.position
	expect(absf(cable-(s.resting-wheel)*Logic.RADIUS)<.00001 and absf(panel.y-1.11-cable)<.00001,"Winch isn't winding")
	var first_marker:=float(game.room.cord_tabs[0].position.x)
	expect(absf(first_marker-(-.71+.053+.303)-cable)<.00001,"Cord does not follow wheel")
	tap(KEY_A)
	expect(not game.room.wheel_arc.mesh_node().visible,"No hiding accent")
	tap(KEY_A)
	expect(game.room.wheel_arc.mesh_node().visible,"No restoring accent")
	tap(KEY_V)
	game.frame(.01,true)
	expect(game.room.zoom<2.30 and not game.card.visible and game.detail_note.visible,"Close-up blocked")
	tap(KEY_V)
	game.manual=false
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.manual=true
	expect(not s.held and game.menu,"Lost focus")
	key(KEY_SPACE,false)
	advance(20)
	tap(KEY_ESCAPE)
	advance(33)
	expect(game.room.panel.position==panel and s.angle==wheel and not game.room.wheel_arc.mesh_node().visible,"Lost progress at pause")
	joy(JOY_BUTTON_A)
	advance(15)
	game.controller_update(0,false)
	expect(not s.held and game.menu,"Controller disconnect")
	tap(KEY_ESCAPE)
	joy(JOY_BUTTON_A)
	advance(161)
	joy(JOY_BUTTON_A,false)
	expect(s.passed and s.phase==Phase.READ and s.height()==Logic.TRAVEL,"No chart")
	expect(game.room.lead.scale.y>.035 and game.room.panel.position.y-.407>game.room.sheet.position.y+.395,"Chart obstructed or rope inverted")
	tap(KEY_R)
	advance(1)
	expect(game.state.target!=s.target and game.state.wipe==0. and not game.room.sheet.visible,"Stale chart after change")
	tap(KEY_ESCAPE)
	var goal=game.state.target
	tap(KEY_R)
	expect(game.menu and game.state.target==goal and game.system.pending.is_valid(),"Check before replacing a clue")
	game.system._accept()
	expect(game.state.target!=goal and not game.menu,"New pattern in pause")
	for turn in 8:
		game.restart(turn)
		s=game.state
		visited[s.target]=1
		tap(KEY_A)
		expect(not game.room.show_fx and not game.room.dust.flakes.visible,"Expected no ornament")
		key(KEY_SPACE)
		advance(72)
		key(KEY_SPACE,false)
		expect(s.phase==Phase.ALIGN and s.mistakes==0 and s.wipe==1. and s.reveal>.35,"Silent clue")
		var d:int=posmod(s.target-s.slot,8)
		for a in mini(d,8-d):
			tap(KEY_LEFT if d<5 else KEY_RIGHT)
			advance(11)
		expect(s.slot==s.target and absf(wrapf(s.angle-s.target*Logic.SLOT,-PI,PI))<.00001,"Wrong bearing "+str(turn))
		key(KEY_SPACE)
		advance(29)
		expect(s.phase==Phase.HOIST and s.drum>0. and not game.room.wheel_arc.mesh_node().visible and not game.room.dry_arc.mesh_node().visible,"Accents changed state")
		key(KEY_SPACE,false)
		var rested=s.drum
		advance(61)
		expect(s.drum==rested and s.sketch==0. and not s.passed,"Route drawn early")
		key(KEY_SPACE)
		advance(170)
		key(KEY_SPACE,false)
		expect(game.room.sheet.visible and s.passed and game.room.route.mesh_node().visible and not game.room.show_fx,"Missing unaccented return")
		tap(KEY_A)
	expect(visited.size()==8,"Missing one clue direction")
	await snap("pad-finish")
	await test_options()
	# Exercise the same scene switches as the packaged project, without loading a save.
	tap(KEY_C)
	for i in 6:await frame()
	expect(is_instance_valid(current_scene) and current_scene.name=="Study","Could not return to the courtyard")
	if not is_instance_valid(current_scene) or current_scene.name!="Study":return
	await snap("yard")
	tap(KEY_I)
	for i in 2:await frame()
	expect(current_scene.mode==6,"Could not open brushes")
	tap(KEY_C)
	for i in 2:await frame()
	expect(current_scene.mode==0,"Could not close brushes")
	tap(KEY_J)
	for i in 6:await frame()
	expect(is_instance_valid(current_scene) and current_scene.name=="ReturnPath","J from the courtyard")
	if is_instance_valid(current_scene) and current_scene.name=="ReturnPath":
		game=current_scene
		game.manual=true
		expect(game.state.wipe==0.,"Did not reinitialize")
		joy(JOY_BUTTON_A)
		advance(20)
		joy(JOY_BUTTON_A,false)
		await snap("pad-sweep")
		joy(JOY_BUTTON_B)
		joy(JOY_BUTTON_B,false)
		await snap("pad-menu")
		expect(game.menu,"No pad menu")

func test_options():
	var options=game.system
	var location:String=game.settings_path
	tap(KEY_ESCAPE)
	expect(options.visible and paused,"Menu must pause")
	options.nav_buttons["操作與改鍵"].pressed.emit()
	options.bind_buttons["ferry_press"].pressed.emit()
	tap(KEY_C)
	expect(options.waiting=="ferry_press","Allow reserved key")
	tap(KEY_A)
	expect(options.waiting=="ferry_press","Allow conflict")
	tap(KEY_D)
	expect(options.waiting.is_empty(),"Rebind interaction")
	options.bind_buttons["ferry_paint"].pressed.emit()
	joy(JOY_BUTTON_LEFT_SHOULDER)
	joy(JOY_BUTTON_LEFT_SHOULDER,false)
	expect(options.waiting.is_empty(),"Pad rebind")
	await snap("reassign")
	tap(KEY_ESCAPE)
	expect(not game.menu and not paused,"Esc after rebind")
	tap(KEY_R)
	tap(KEY_SPACE)
	advance(10)
	expect(game.state.wipe==0. and game.help.text.contains("D"),"Old key active or incorrect prompt")
	key(KEY_D)
	advance(12)
	key(KEY_D,false)
	expect(game.state.wipe>.08,"New key ignored")
	joy(JOY_BUTTON_LEFT_SHOULDER)
	joy(JOY_BUTTON_LEFT_SHOULDER,false)
	expect(not game.room.show_fx and game.tags.text.contains("LB"),"Arm binding for pad")
	joy(JOY_BUTTON_LEFT_SHOULDER)
	joy(JOY_BUTTON_LEFT_SHOULDER,false)
	tap(KEY_C)
	expect(game.menu and options.pending.is_valid(),"C without confirmation")
	tap(KEY_ESCAPE)
	expect(not game.menu,"Cancel leaving")
	tap(KEY_ESCAPE)
	options.nav_buttons["聲音"].pressed.emit()
	options.prefs.set_audio(62,true)
	var before:int=game.number
	options.nav_buttons["重試本場"].pressed.emit()
	options._accept()
	expect(not paused and game.number==before and game.state.wipe==0.,"Retry changed the puzzle")
	game.free()
	game=Scene.instantiate()
	game.manual=true
	game.settings_path=location
	root.add_child(game)
	current_scene=game
	await frame()
	options=game.system
	expect(options.prefs.muted and options.prefs.volume==62 and game.help.text.contains("D") and options.pad_keys[KEY_A]=="LB","Preferences not restored")
	tap(KEY_ESCAPE)
	options.nav_buttons["操作與改鍵"].pressed.emit()
	options._reset_keys()
	options.prefs.set_audio(100,false)
	options.nav_buttons["離開遊戲"].pressed.emit()
	expect(options.pending.is_valid(),"Exit without confirmation")
	tap(KEY_ESCAPE)
	expect(game.help.text.contains("空白鍵") and options.pad_keys[KEY_A]=="Y","Reset all bindings")
	key(KEY_SPACE)
	advance(67)
	key(KEY_SPACE,false)
	for i in 3:
		tap(KEY_LEFT)
		advance(12)
	key(KEY_SPACE)
	advance(170)
	key(KEY_SPACE,false)
	expect(game.state.passed,"Could not retry after restoring controls")
