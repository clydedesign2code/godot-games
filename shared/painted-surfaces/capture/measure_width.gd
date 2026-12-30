extends SceneTree
const Court = preload("res://court.gd")
const Paint = preload("res://addons/painted_surfaces/paint.gd")
func _initialize() -> void:
	call_deferred("go")
func go() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or FileAccess.file_exists(args[0]):
		printerr("Please provide a new absolute file name for the JSON report.")
		quit(4)
		return
	var testbed := Court.new()
	root.add_child(testbed)
	var sample := MeshInstance3D.new()
	sample.mesh = BoxMesh.new()
	root.add_child(sample)
	var controller := Paint.new()
	controller.attach(sample,"paper")
	var failures := 0
	var measurements : Array[Dictionary] = []
	for t in 4:
		var name_tool: String = ["bristle","round","flat","mop"][t]
		var count := -1
		var last_span := -1.0
		for width in [0.50,1.00,1.65]:
			testbed.tool(name_tool,width)
			var tip: Node3D = testbed.tips[name_tool]
			var brush_bounds := AABB()
			var first := true
			for i in range(1,tip.get_child_count()):
				var piece := tip.get_child(i) as MeshInstance3D
				var bounds: AABB = tip.transform * (piece.transform * piece.get_aabb())
				brush_bounds = bounds if first else brush_bounds.merge(bounds)
				first = false
			var effective := 1000.0*(brush_bounds.size.y if name_tool=="bristle" else brush_bounds.size.x)
			# Use maximum cross section of each 14-sided tuft, not its foreshortened X projection.
			if name_tool in ["round","mop"]:
				effective = 0.0
				for i in range(1,tip.get_child_count()):
					var piece := tip.get_child(i) as MeshInstance3D
					var points: PackedVector3Array = piece.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					for v in points:
						var a := tip.transform*(piece.transform*v)
						for other in points:
							if absf(other.y-v.y)>0.00001:continue
							var b := tip.transform*(piece.transform*other)
							effective = maxf(effective,1000.0*a.distance_to(b))
			var ref_mm: float = Paint.Spatter.NOMINAL_MM[name_tool]*width
			var frame := controller.place(sample,0,Vector3(0,0,0.5),Vector3.BACK,Vector2(3.1,2.15),
				{"brush":name_tool,"force":0.54,"damp":0.08,"seed":74+24*t,"opacity":0.97,"load":0.66,"angle":-12.0,"tint":Color("174158"),"width_scale":width})
			var ymax := -1.0
			var ymin := 1.0
			var rmax := 0.0
			var yy := 0.0
			var y := 0.0
			for pt in frame.points:
				y += pt.center.y
				yy += pt.center.y*pt.center.y
				ymin = minf(ymin,pt.center.y)
				ymax = maxf(ymax,pt.center.y)
				rmax = maxf(rmax,pt.radius)
			var n: int = frame.points.size()
			var rms := sqrt(yy/n-pow(y/n,2))
			if absf(effective-ref_mm)>0.05 or (count>0 and n!=count) or rms<=last_span:
				failures+=1
			count = n
			last_span = rms
			var mm := {"tool":name_tool,"width_scale":width,"brush_mm":snappedf(effective,0.01),"nominal_mm":snappedf(ref_mm,0.01),
				"drops":n,"spread_sd_card_px":snappedf(rms*215,0.01),"spread_range_card_px":snappedf(215*(ymax-ymin),0.01),
				"max_minor_diameter_px":snappedf(2.0*rmax*215,0.01)}
			measurements.append(mm)
			print(JSON.stringify(mm))
	var output := FileAccess.open(args[0],FileAccess.WRITE)
	if not output:
		printerr("Could not save widths.")
		quit(4)
		return
	output.store_string(JSON.stringify(measurements,"\t")+"\n")
	output.close()
	controller.restore()
	sample.free()
	testbed.free()
	await process_frame
	print("WIDTH_CHECK ",measurements.size()," failures ",failures)
	quit(failures)
