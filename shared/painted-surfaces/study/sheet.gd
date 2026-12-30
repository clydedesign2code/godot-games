extends Node3D
const Paint = preload("res://addons/painted_surfaces/paint.gd")
const NAMES := ["bristle","round","flat","mop"]
const TITLES := ["硬毛刷撥彈", "圓筆敲落", "扁刷甩出", "飽水大筆"]
const FORCES := [0.20,0.54,0.90]
const HEADINGS := ["輕", "中", "重"]
const SEP := "bdb4a0"
const INK := "293d42"
const ACCENT := "b45439"
const W := 1600.0
const H := 1000.0
const PX := 100.0
var painter := Paint.new()
var wet_compare := false
var dense_compare := false
var width_compare := false
const WIDTHS := [0.50,1.00,1.65]
const DENSITIES := [1.0,3.0,8.0]
var words: CanvasLayer
var data := []
var samples := []
var serif := SystemFont.new()
var sans := SystemFont.new()

func _ready() -> void:
	serif.font_names = PackedStringArray(["Songti TC","STSong","Noto Serif CJK TC","Times New Roman"])
	sans.font_names = PackedStringArray(["PingFang TC","Microsoft JhengHei","Noto Sans CJK TC","Arial"])
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0,0,9)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = H/PX
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("faf5e8")
	var canvas := BoxMesh.new()
	canvas.size = Vector3(3.24,2.24,0.05)
	canvas.material = paper
	for j in 3:
		for i in 4:
			var support := MeshInstance3D.new()
			support.name = NAMES[i] + str(j)
			support.mesh = canvas
			support.position = Vector3((336.0+i*342-W*0.5)/PX,(H*0.5-324.0-j*242)/PX,0.0)
			add_child(support)
			if not painter.attach(support,"paper"):
				push_error("Missing paper")
			samples.append(support)
	painter.define_palette({"paper":["faf5e8","faf5e8"]})
	painter.select("custom","plain")
	words = CanvasLayer.new()
	add_child(words)
	draw_sheet()
	fill(0.08)

func mark(x: float, y: float, w: float, h: float, colour: String) -> void:
	var r := ColorRect.new()
	r.position = Vector2(x,y)
	r.size = Vector2(w,h)
	r.color = Color(colour)
	words.add_child(r)

func tag(value: String, x: float, y: float, s: int, colour:=INK, title:=false) -> void:
	var line := Label.new()
	line.text = value
	line.position = Vector2(x,y)
	line.add_theme_font_override("font",serif if title else sans)
	line.add_theme_font_size_override("font_size",s)
	line.add_theme_color_override("font_color",Color(colour))
	words.add_child(line)

func draw_sheet() -> void:
	for child in words.get_children():
		child.free()
	var page := 3 if width_compare else (2 if dense_compare else int(wet_compare))
	var number := "0"+str(page+1)
	var titles := ["局部噴濺","乾濕邊緣","落點密度","筆頭寬度"]
	var headlines := ["同一底色   ·   同一顏料   ·   固定落點種子","同一支筆   ·   同一次敲擊   ·   只改底面濕度",
		"中等力道  0.54   ·   固定主滴與噴濺範圍","中等力道  0.54   ·   固定滴數與含液設定"]
	var guides := ["橫向比較工具，縱向只調整出力。試色放大顯示。","依序為乾紙、微濕、濕紙、飽水。留意沉色的邊緣。",
		"由上往下增加細點，保留主滴之間的空隙。","觀察刷面展開的幅度，以及圓筆和大筆的主滴。"]
	var notes := ["色料濃淡與力道獨立調整，場景內預設關閉。","底紙吸水與濕邊是繪畫近似，未計算實際流體。",
		"倍率為目標密度，超出邊界或顏料用量上限的細滴會略過。數字為實際落點數。",
		"尺寸取自庭院模型。硬毛刷量刷毛排列寬度，扁刷量刷面，圓筆和大筆量筆肚最寬處。"]
	var heads := [HEADINGS,["圓筆","扁刷","大筆"],["一般","密集","極密"],["窄","標準","寬"]]
	mark(54,44,7,69,ACCENT)
	tag(titles[page],83,31,44,INK,true)
	tag("S P A T T E R     /     "+number,85,92,15,ACCENT)
	tag(headlines[page],490,51,21)
	tag(guides[page],490,84,17,"637471")
	tag("GODOT   /   3D",1350,51,18)
	tag(["DRY PAPER","DAMP PAPER","DENSITY","HEAD WIDTH"][page],1350,84,15,ACCENT)
	mark(54,132,1492,1,SEP)
	for i in 4:
		var x := 174+i*342
		tag("0" + str(i+1),x+6,159,16,ACCENT)
		tag(["乾紙","微濕","濕紙","飽水"][i] if wet_compare else TITLES[i],x+45,150,25,INK,true)
		tag(["0.00","0.32","0.68","1.00"][i] if wet_compare else NAMES[i].to_upper(),x+197,161,13,"647b77")
	for j in 3:
		var y := 324+242*j
		tag(heads[page][j],65,y-32,29,INK,true)
		var values := ["%.2f"%FORCES[j],["ROUND","FLAT","MOP"][j],"%d ×"%DENSITIES[j],"%.2f ×"%WIDTHS[j]]
		tag(values[page],66,y+18,16,ACCENT)
		if j < 2:
			mark(54,y+120,95,1,SEP)
	mark(54,942,1492,1,SEP)
	tag(notes[page],54,955,17)
	tag("BRUSH STUDIES      /      "+number,1286,956,15,ACCENT)

func head_sample(x: float, y: float, index: int, mm: float) -> void:
	# Schematic brush head, drawn at one scale across all twelve cells.
	var w := mm*0.47
	mark(x-3,y+22,6,9,"b27a4c")
	if index == 0:
		mark(x-w/2-2,y+14,w+4,7,"b27a4c")
		for i in 6:
			mark(x-w/2+i*w/6,y+1,w/7,13,"e3c287")
			mark(x-w/2+i*w/6,y+1,w/7,5,"356965")
	elif index == 2:
		mark(x-w/2,y+14,w,9,"8a8370")
		mark(x-w/2,y+1,w,13,"e3c287")
		mark(x-w/2,y+1,w,4,"356965")
	else:
		mark(x-w*0.25,y+17,w*0.50,6,"8a8370")
		for i in 19:
			var size := w*pow(sin((float(i)+1.0)*PI/23.0),0.50 if index==3 else 1.18)
			mark(x-size/2,y+i-1,size,1.1,"356965" if i < 7 else "e3c287")
	tag("%d mm"%roundi(mm),x-30,y+33,14,"5d746e")

func fill(damp: float) -> void:
	data.clear()
	for j in 3:
		for i in 4:
			var spec := {"brush":NAMES[i],"force":FORCES[j],"damp":damp,"seed":74+24*i,
				"opacity":0.97,"load":0.66,"angle":-12.0,"tint":Color("174158")}
			var patch_size := Vector2(3.1,2.15)
			var pos := Vector3(0,0,0.025)
			if width_compare:
				spec.force = 0.54
				spec.width_scale = WIDTHS[j]
				head_sample(217+i*342,224+j*242,i,Paint.Spatter.NOMINAL_MM[NAMES[i]]*WIDTHS[j])
				pos.x += 0.20
			if dense_compare:
				spec.force = 0.54
				spec.density = DENSITIES[j]
			if wet_compare:
				spec.brush = ["round","flat","mop"][j]
				spec.force = [0.26,0.32,0.18][j]
				spec.damp = [0.0,0.32,0.68,1.0][i]
				spec.seed = [98,122,146][j]
				spec.angle = 12.0
				spec.load = [0.88,0.72,0.81][j]
				patch_size = Vector2(4.81,3.98)
				pos.y += 0.02
			var frame := painter.place(samples[j*4+i],0,pos,Vector3.BACK,patch_size,spec)
			if frame.is_empty():
				push_error("Missing frame")
				continue
			if dense_compare:
				tag("%d"%frame.points.size(),186+i*342,398+j*242,15,"5d746e")
			data.append({"brush":spec.brush,"force":spec.force,"damp":spec.damp,"count":frame.points.size(),
				"estimate":frame.area_estimate,"rejected":frame.rejected})
	print("SHEET ",JSON.stringify(data))

func compare(wet: bool, dense := false, wide := false) -> void:
	width_compare = wide
	wet_compare = wet
	dense_compare = dense
	draw_sheet()
	fill(0.08)

