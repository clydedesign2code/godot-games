extends SceneTree
## Run in a project containing only project.godot and this addon.
const Model := preload("../area_camera.gd")
const Editor := preload("../shot_editor.gd")
var route_x := 8.
var checks := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL ",label)
		failed += 1

func location() -> Dictionary:
	return {"x":route_x,"z":0.,"yaw":0.}

func jump(shot: Dictionary) -> bool:
	route_x = shot.x
	return true

func defaults() -> Dictionary:
	return {"zoom":1.,"yaw_deg":0.}

func _run() -> void:
	var path := "user://camera-standalone-%d-%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	var model := Model.new()
	var fields := [["zoom","Zoom",.5,2.,.1,"×"],["yaw_deg","Yaw",-45.,45.,.5,"°"]]
	check(model.setup(path,fields)==OK,"new route")
	var ui := Editor.new()
	root.add_child(ui)
	ui.setup(model,fields,location,defaults,jump)
	await process_frame
	ui._fields.zoom.slider.value = 1.5
	ui._fields.yaw_deg.slider.value = -30.
	ui.save_here()
	check(model.library.shots.size()==1 and model.preview.is_empty(),"editor persisted the shot")
	var fresh := Model.new()
	check(fresh.setup(path,fields)==OK,"read saved route")
	var inside := fresh.sample(route_x,defaults())
	check(inside.zoom==1.5 and inside.yaw_deg==-30.,"custom fields")
	check(fresh.sample(-8.,{"zoom":3.}).zoom==3.,"distant shot leaves baseline untouched")
	fresh.rotate_to(Vector2(inside.yaw_deg,0.),.016,true)
	var pose := fresh.orbit(Vector3.ZERO,6.)
	check(absf(pose.origin.length()-6.)<.001 and absf(pose.origin.x+3.)<.001,"3D adapter")
	route_x = 0.
	ui._visit(0,false)
	check(route_x==8.,"scene-defined jump")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("AREA_STANDALONE checks=",checks," failed=",failed)
	quit(0 if failed==0 else 1)
