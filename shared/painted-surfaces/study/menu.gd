extends "res://addons/game_menu/game_menu.gd"
## The study has no campaign. A single saved brush captures a repeatable comparison.
const RECIPE_PATH := "user://court_brush.cfg"
const INK_PATH := "user://court_ink.cfg"
const Study = preload("res://ink_study.gd")
const CONTROLS := {
	"power":[0.0,1.0], "liquid":[0.0,1.0], "damp":[0.0,1.0], "reach":[0.0,1.0],
	"opacity":[0.0,1.0], "density":[1.0,8.0], "width_scale":[0.35,1.80]
}
const INDICES := {"selected":3,"last_seed":99999,"stains":2}
var scene

func _configure_menu() -> void:
	scene = get_parent()
	action_labels = {"brush_throw":"甩筆／暫停水車","brush_freeze":"停在落點",
		"brush_layer":"顯示或隱藏","brush_lens":"切換鏡位","brush_slow":"慢放","brush_corner":"牆角密度"}
	add_settings_page("試筆與對照", explain)
	add_menu_action("記下這支筆", store_mix)
	add_menu_action("取回上次的筆", reload_mix)

func open() -> void:
	super.open()
	guide()

func guide() -> void:
	_page("試筆與對照")
	explain(pages)

func explain(body: VBoxContainer) -> void:
	if scene.mode==6:
		_title(body,"1 試筆　2 柱腳　3 拂塵　4 急停　5 啟輪　6 渡口")
		_title(body,"拂塵後按 Enter 展開卷軸。V 切鏡位，左右鍵轉鏡。")
		_title(body,"B 換筆，R 重設，N 換筆毫，H 收起面板。")
		_title(body,"空白重播，S 慢放，P 暫停，F 停在示範時間。")
		_title(body,"拖曳時間軸或按 [ 和 ] 逐格看。A 切換當前筆跡。")
		_title(body,"記下這支筆會存目前一組墨色與時間，取回時暫停。",15)
		_title(body,"筆速控制留白，播放速度用 S。C 返回庭院。",15)
		return
	_title(body,"先在庭院選 1–4，再按「甩筆」。")
	_title(body,"拖曳下方滑桿，下一筆就用這組數字。")
	_title(body,"對照時用同一落點，R 會改變種子。")
	_title(body,"牆角密度只改變舊漬，柱子保留原樣。")
	_title(body,"T 力道　W 乾濕　D 密度　G 筆寬")
	_title(body,"C 庭院　I 水墨　M 水車　左右轉鏡　H 收介面")
	_title(body,"記下這支筆會取代上次的設定，保留七個滑桿、")
	_title(body,"筆型、落點種子與牆角密度。取回後按甩筆試色。",15)

func store_mix() -> void:
	if scene.mode==6:
		store_stroke()
		return
	var cfg := ConfigFile.new()
	for k in CONTROLS.keys()+INDICES.keys():
		cfg.set_value("brush",k,scene.get(k))
	_page("記下這支筆")
	_title(pages,"已儲存，可以在下次開啟時取回。" if cfg.save(RECIPE_PATH)==OK else "無法儲存。")

func reload_mix() -> void:
	if scene.mode==6:
		reload_stroke()
		return
	var cfg := ConfigFile.new()
	_page("取回上次的筆")
	if cfg.load(RECIPE_PATH)!=OK:
		_title(pages,"還沒有儲存的試筆設定。")
		return
	var result := {}
	for k in CONTROLS:
		var v: Variant = cfg.get_value("brush",k,null)
		if not (v is float or v is int) or not is_finite(v) or v<CONTROLS[k][0] or v>CONTROLS[k][1]:
			_title(pages,"無法讀取這支筆的參數。")
			return
		result[k] = float(v)
	for k in INDICES:
		var v: Variant = cfg.get_value("brush",k,null)
		if not v is int or v<0 or v>INDICES[k]:
			_title(pages,"無法讀取這支筆的設定。")
			return
		result[k] = v
	for k in result:
		scene.set(k,result[k])
	scene.accents = true
	scene.switch(0)
	resume()

func store_stroke() -> void:
	var cfg := ConfigFile.new()
	var x: Study = scene.content
	for k in ["section","width","options","t","view_id","yaw"]:
		cfg.set_value("ink",k,x.get(k))
	_page("記下這支筆")
	_title(pages,"已記下筆法、參數、時間和鏡位。" if cfg.save(INK_PATH)==OK else "無法儲存。")

func number_ok(v: Variant,a: float,b: float) -> bool:
	return (v is int or v is float) and is_finite(v) and v>=a and v<=b

func reload_stroke() -> void:
	var cfg := ConfigFile.new()
	_page("取回上次的筆")
	if cfg.load(INK_PATH)!=OK or not cfg.has_section("ink"):
		_title(pages,"還沒有儲存的水墨試筆。")
		return
	var o: Variant = cfg.get_value("ink","options",{})
	var i: Variant = cfg.get_value("ink","section",-1)
	var w: Variant = cfg.get_value("ink","width",-1)
	var t: Variant = cfg.get_value("ink","t",-1)
	var v: Variant = cfg.get_value("ink","view_id",-1)
	var y: Variant = cfg.get_value("ink","yaw",-100)
	if not (o is Dictionary and o.has("style") and Study.Brush.valid(o) and i is int and i>=0
			and i<Study.NAMES.size() and v is int and v>=0 and v<=2 and number_ok(w,.48,1.62)
			and number_ok(t,0.,Study.DURATION[i]+.00001) and number_ok(y,-28.,28.)):
		_title(pages,"水墨參數無法讀取，已保留畫面。")
		return
	var x: Study = scene.content
	x.build(i)
	x.brush_id = Study.Brush.STYLES.find(o.style)
	x.width = w
	x.refresh(o)
	x.view_id = v
	x.yaw = y
	x.playing = false
	x.pose(t)
	x.view()
	resume()
