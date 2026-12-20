extends Control

func _ready() -> void:
	var wheel = $NoteWheel
	var body := $Settings as VBoxContainer
	wheel.add_wheel_controls(body)
	wheel.add_pad_controls(body)
	var edit := CheckButton.new()
	edit.text = "移動或縮放音輪"
	edit.toggled.connect(wheel.set_editing)
	body.add_child(edit)
	var hint := Label.new()
	hint.text = "右搖桿選音，按住 RT／R2 發聲。\n也可在空白處移動滑鼠、按住左鍵。"
	body.add_child(hint)
	wheel.selection_changed.connect(func(_midi): _status())
	wheel.note_started.connect(func(_midi): _status())
	wheel.note_released.connect(_status)

func _status() -> void:
	var wheel = $NoteWheel
	$Settings/Status.text = ("發聲　" if wheel.held else "待唱　") + wheel.NAMES[wheel.selected]
