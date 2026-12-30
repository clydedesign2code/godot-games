extends "res://addons/game_menu/game_menu.gd"
## Use the same menu as the courtyard. Keep the two sets of bindings separate.
const KEYS:={
	"ferry_press":[KEY_SPACE,JOY_BUTTON_A,"空白鍵","A"],
	"ferry_left":[KEY_LEFT,JOY_BUTTON_DPAD_LEFT,"←","←"],
	"ferry_right":[KEY_RIGHT,JOY_BUTTON_DPAD_RIGHT,"→","→"],
	"ferry_lens":[KEY_V,JOY_BUTTON_X,"V","X"],
	"ferry_paint":[KEY_A,JOY_BUTTON_Y,"A","Y"],
	"ferry_hud":[KEY_H,JOY_BUTTON_BACK,"H","Back"]
}
const PAD_LABELS:=["A","B","X","Y","Back","Guide","Start","LS","RS","LB","RB","↑","↓","←","→"]
var game
var text_keys:={}
var pad_keys:={}

class FerryKeys extends "res://addons/game_menu/preferences.gd":
	var path:="user://ferry.cfg"
	var owned:=[]
	func restore()->void:
		if FileAccess.file_exists(path) and file.load(path)!=OK:
			push_warning("無法讀取歸渡設定")
		volume=clampi(int(file.get_value("audio","volume",100)),0,100)
		muted=file.get_value("audio","muted",false)==true
		_apply_audio()
		for action in defaults:
			if not InputMap.has_action(action):
				InputMap.add_action(action)
				owned.append(action)
			_apply(action)
	func _save()->void:
		if file.save(path)!=OK:push_warning("無法寫入歸渡設定")
	func rebind(action:String,event:InputEvent)->String:
		if event is InputEventKey and event.physical_keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_R,KEY_C,KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_BACKSLASH]:
			return "這個鍵保留給選單或鏡頭，請換一個。"
		if event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_B,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_GUIDE]:
			return "這個按鈕用於暫停、換題或系統，請換一個。"
		if event is InputEventMouseButton:return "請按一個鍵盤鍵或手把按鈕。"
		return super.rebind(action,event)
	func describe(action:String)->String:
		var result:=PackedStringArray()
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				result.append(OS.get_keycode_string(event.physical_keycode))
			if event is InputEventJoypadButton:
				var k:=int(event.button_index)
				result.append(PAD_LABELS[k] if k<PAD_LABELS.size() else "#"+str(k))
		return " / ".join(result)

func _configure_menu()->void:
	game=get_parent()
	action_labels={"ferry_press":"施力","ferry_left":"左轉","ferry_right":"右轉",
		"ferry_paint":"點綴","ferry_lens":"鏡位","ferry_hud":"隱藏"}
	prefs=FerryKeys.new()
	prefs.path=game.settings_path
	prefs.labels=action_labels
	for action in KEYS:
		var k:=InputEventKey.new()
		k.physical_keycode=KEYS[action][0]
		k.device=-1
		var b:=InputEventJoypadButton.new()
		b.button_index=KEYS[action][1]
		b.device=-1
		prefs.defaults[action]=[k,b]
	prefs.restore()
	read_keys()
	add_settings_page("歸渡玩法",guide)
	add_menu_action("換一道題",next,"更換圖記並重新拂灰？目前的進度會重設。")
	add_menu_action("回試筆庭院",courtyard,"回試筆庭院？離開會清除這趟進度。")
	panel.add_theme_stylebox_override("panel",_box(Color("163633")))
	panel.theme.set_stylebox("normal","Button",_box(Color("244945")))
	panel.theme.set_stylebox("hover","Button",_box(Color("47635a")))
	panel.theme.set_stylebox("pressed","Button",_box(Color("8f5239")))
	resumed.connect(on_resume)
	opened.connect(on_open)

func on_open()->void:game.menu_changed(true)

func on_resume()->void:
	read_keys()
	game.menu_changed(false)

func read_keys()->void:
	for act in KEYS:
		var key:int=KEYS[act][0]
		for e in InputMap.action_get_events(act):
			if e is InputEventKey:
				text_keys[key]=KEYS[act][2] if e.physical_keycode==key else OS.get_keycode_string(e.physical_keycode).left(7)
			if e is InputEventJoypadButton:
				var n:=int(e.button_index)
				pad_keys[key]=PAD_LABELS[n] if n<PAD_LABELS.size() else "#"+str(n)

func guide(content:VBoxContainer)->void:
	read_keys()
	var names:Dictionary=pad_keys if game.pad else text_keys
	_title(content,"按住 %s 拂灰，放開可停下。"%names[KEY_SPACE])
	_title(content,"%s  %s 轉動木輪。按 %s 壓下把手，再按住搖輪。"%[names[KEY_LEFT],names[KEY_RIGHT],names[KEY_SPACE]])
	_title(content,"%s 看遠近　　%s 切換點綴　　%s 顯示文字"%[names[KEY_V],names[KEY_A],names[KEY_H]])
	_title(content,"[  ] 切換角度　　\\ 回正　　Enter 也可施力")
	_title(content,"過關後可按 R 或 RB 換題。C 回試筆庭院。")
	_title(content,"不必趕時間。關掉點綴，畫裡的線索仍在。")
	_title(content,"單次試玩只保存設定。返回庭院後按 J 可以再玩。",14)

func _sound_extras()->void:
	_title(pages,"歸渡是無聲試作。此處只保留遊戲內設定。",14)

func open()->void:
	if visible:return
	super.open()
	_page("半月渡　・　歸渡")
	guide(pages)

func leave()->void:
	open()
	nav_buttons["回試筆庭院"].pressed.emit()

func next()->void:
	resume()
	game.restart(game.number+1)

func courtyard()->void:
	resume()
	game.back()

func _retry()->void:
	resume()
	game.restart(game.number)

func _input(e:InputEvent)->void:
	if visible and waiting.is_empty() and e.is_pressed() and not e.is_echo():
		if e is InputEventJoypadButton and e.button_index==JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			resume()
			return
		if e is InputEventKey and e.keycode==KEY_R:
			get_viewport().set_input_as_handled()
			nav_buttons["換一道題"].pressed.emit()
			return
	super._input(e)

func _exit_tree()->void:
	if prefs:
		for action in prefs.owned:
			if InputMap.has_action(action):InputMap.erase_action(action)
	super._exit_tree()
