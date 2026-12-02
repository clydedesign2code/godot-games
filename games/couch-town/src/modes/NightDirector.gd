extends Node

## 夜晚回合：一個晚上一回合，目標明確（參考 Crawl 的一回合一個目標、角色輪替）。
## 開場時鎮上有一個人（鎮民或 AI 朋友，隨機、不告訴你是誰）已經被咬了，過一下就會異變。
##   人類贏：天亮前把所有殭屍砍倒並埋棺、清除感染；或撐到天亮仍有人未感染。
## 道士每人每晚有三次護身，第三次被抓後失去道士身分並感染；重複上香不能補回。
##   殭屍贏：天亮前全鎮的人都變成殭屍。
## 這個模式裡真人玩家也會被感染；變成殭屍後就換你去咬人（換邊）。
## 回合結束按 E／Enter 開下一晚（上一晚的第一個殭屍不會連續當）；Esc 回選單。

static var night_number := 0
static var last_zero := -1
## 按「下一晚」重新載入時為 true；從選單進來就從第 1 晚重新算。
static var _continuing := false

## 結果出來後要等這麼久才能按「下一晚」。之前一出結果，E（互動）一按就跳到下一晚，
## 連為什麼結束都沒看到。
const RESULT_LOCK := 1.2

@export var night_length := 180.0
@export var zero_incubation := Vector2(6.0, 12.0)
@export var intro_time := 3.0

const NIGHT_TINT := Color(0.62, 0.66, 0.86)
const DAWN_TINT := Color(1.0, 0.93, 0.86)

@onready var level: StreetCafe = $StreetCafe
@onready var tint: CanvasModulate = $Tint
@onready var hud: Control = $Hud/Panel

var state := "intro"
var result := ""
## 結果畫面那一行說明（結束當下就定下來，之後人數再變也不改）。
var result_line := ""
var time_left := 0.0
var patient_zero: Player
var ever_turned := false
var _intro_left := 0.0
var _flash_text := ""
var _flash_left := 0.0
var _over_t := 0.0
## 每人每晚只有三次護身；離開道士身分、再次上香都不會補回。
const TAOIST_WARDS := 3
var _wards: Dictionary = {}


## 這個模式的規則（玩家會被感染、不能自己變身、AI 朋友不會偷偷變身…）不寫在這裡：
## NightRounds.tscn 把關卡的 mode 設成 NIGHT，關卡進場時照 Rules 的規則表套用。
func _ready() -> void:
	if not _continuing:
		night_number = 0
		last_zero = -1
	_continuing = false
	night_number += 1
	time_left = night_length
	_intro_left = intro_time
	for p in level.players():
		p.form_changed.connect(_on_form_changed)
		p.caught.connect(_on_caught)
		_wards[p.player_index] = TAOIST_WARDS
	hud.draw.connect(_draw_hud)
	var grave := level.get_node_or_null("World/Graveyard") as Graveyard
	if grave != null:
		grave.rose.connect(_on_rose)
	tint.color = NIGHT_TINT
	call_deferred("_begin")


## 底部操作說明（ControlsHint 會來拿）：夜晚回合沒有「變身」鍵。
func controls_lines() -> Array:
	var p2_line := "P2 IS AI   F2 2 PLAYERS"
	if not level.is_p2_ai():
		p2_line = "P2  ARROWS  ENTER USE  RSHIFT SWORD/FIST  . HOLD BREATH"
	return ["WASD  E USE  Q SWORD/FIST  SPACE HOLD BREATH", p2_line, "INCENSE=TAOIST  WINE=FIST"]


func _begin() -> void:
	var pool: Array[Player] = []
	for p in level.players():
		if p.ai_controlled and p.form == Player.Form.HUMAN and not p.away:
			pool.append(p)
	if pool.size() > 1:
		pool = pool.filter(func(p: Player) -> bool: return p.player_index != last_zero)
	if pool.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	patient_zero = pool[rng.randi() % pool.size()]
	last_zero = patient_zero.player_index
	patient_zero.infect_time = zero_incubation
	patient_zero.infect()


func wards_left(p: Player) -> int:
	return int(_wards.get(p.player_index, TAOIST_WARDS))


func _on_caught(p: Player, by: Player) -> void:
	if state == "over" or p.form != Player.Form.TAOIST or by == null or by.form != Player.Form.JIANGSHI:
		return
	_wards[p.player_index] = maxi(0, wards_left(p) - 1)
	if wards_left(p) == 0:
		p.set_form(Player.Form.HUMAN)
		p.infect()
		_flash("P%d WARD BROKEN" % p.player_index, "YOU ARE BITTEN. INCENSE CANNOT RESTORE THIS NIGHT'S WARD.")
	else:
		_flash("P%d WARD HIT" % p.player_index, "%d HITS OF PROTECTION LEFT THIS NIGHT" % wards_left(p))


func _on_form_changed(p: Player, f: Player.Form) -> void:
	if f == Player.Form.TAOIST and (wards_left(p) <= 0 or p.is_infected()):
		# 上香不能清除既有感染，也不能重置已耗盡的護身。
		p.set_form(Player.Form.HUMAN)
		if wards_left(p) <= 0:
			p.infect()
		_flash("INCENSE CANNOT PROTECT YOU", "ALREADY BITTEN OR NO WARD LEFT. FIND ANOTHER TAOIST.")
		return
	if f == Player.Form.JIANGSHI:
		ever_turned = true
		if not p.ai_controlled:
			_flash("P%d TURNED INTO A JIANGSHI!" % p.player_index, "TOUCH PEOPLE TO INFECT THEM. HOLDING BREATH HIDES THEM.")
	elif f == Player.Form.TAOIST and not p.ai_controlled:
		_flash("P%d IS THE TAOIST" % p.player_index, "WARD %d HITS. SWORD BREAKS SEALS. BURY COFFINS EAST." % wards_left(p))
	elif f == Player.Form.FIGHTER and not p.ai_controlled:
		_flash("P%d IS DRUNK: DRUNKEN FIST!" % p.player_index, "PUNCH JIANGSHI BACK. 3 HITS KNOCK IT DOWN. ONLY THE SWORD KILLS.")


## 埋進墓園的殭屍變回人出來了（Rules.buried_rise）：鎮上多一個乾淨的人。
func _on_rose(_p: Player, _plot: int) -> void:
	if state != "over":
		_flash("A BURIED NEIGHBOR RISES CLEAN", "BURYING JIANGSHI BRINGS THE TOWN BACK.")


func _flash(head: String, line: String) -> void:
	_flash_text = head + "|" + line
	_flash_left = 4.0


## [還是人的人數（含還沒發作的感染者，你看不出來）, 殭屍數, 還沒被感染的人數]
## 在家睡覺的人也算人——之前不算，結果最後一個醒著的人被咬的那一刻，
## 就算還有乾淨的人在家睡覺，也會直接判「全鎮淪陷」。
func counts() -> Array:
	var people := 0
	var monsters := 0
	var clean := 0
	for p in level.players():
		if p.dead:
			continue
		if p.form == Player.Form.JIANGSHI:
			monsters += 1
		elif p.is_person():
			people += 1
			if not p.is_infected():
				clean += 1
	return [people, monsters, clean]


func _physics_process(delta: float) -> void:
	hud.queue_redraw()
	_flash_left = maxf(0.0, _flash_left - delta)
	if state == "intro":
		_intro_left -= delta
		if _intro_left <= 0.0:
			state = "night"
	if state == "over":
		_over_t += delta
		return
	time_left = maxf(0.0, time_left - delta)
	var progress := 1.0 - time_left / night_length
	tint.color = NIGHT_TINT.lerp(DAWN_TINT, clampf((progress - 0.75) / 0.25, 0.0, 1.0))
	var c := counts()
	var infected_left := 0
	for p in level.players():
		if p.is_infected():
			infected_left += 1
	if c[2] == 0:
		_end("fell")
	elif ever_turned and c[1] == 0 and infected_left == 0 and unburied_coffins() == 0:
		_end("sealed")
	elif time_left <= 0.0:
		_end("dawn")


## 還沒埋掉的棺材（裡面的殭屍之後還會跳出來）。
func unburied_coffins() -> int:
	return get_tree().get_nodes_in_group("coffins").size()


func _end(r: String) -> void:
	state = "over"
	result = r
	result_line = result_text()
	_over_t = 0.0
	if r == "dawn" or r == "sealed":
		tint.color = DAWN_TINT


## 結果畫面可以按「下一晚」了嗎（剛出結果的那一下不行，免得手上正在按的鍵把它跳掉）。
func can_continue() -> bool:
	return state == "over" and _over_t >= RESULT_LOCK


func _unhandled_input(event: InputEvent) -> void:
	if not can_continue():
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
		next_night()


func next_night() -> void:
	_continuing = true
	get_tree().reload_current_scene()


## 為什麼結束（寫清楚原因：之前只說「全鎮淪陷」，但畫面上的人看起來都還是人）。
func result_text() -> String:
	var c := counts()
	match result:
		"sealed":
			return "EVERY JIANGSHI IS BURIED. THE TOWN IS SAFE!"
		"dawn":
			return "DAWN. %d PEOPLE MADE IT THROUGH." % c[0]
		"fell":
			if c[0] > 0:
				return "THE LAST CLEAN PERSON WAS BITTEN. NO ONE IS LEFT TO SAVE."
			return "THE WHOLE TOWN TURNED. JIANGSHI WIN."
	return ""


func _draw_hud() -> void:
	var w := 320.0
	# 上方：第幾晚、離天亮的時間條、人數
	hud.draw_rect(Rect2(96, 2, 128, 13), Color(Palette.INK, 0.75))
	PixelFont.draw_text(hud, Vector2(100, 4), "NIGHT %d" % night_number, Palette.MUSTARD, Palette.INK)
	var bar := Rect2(140, 5, 60, 4)
	hud.draw_rect(bar, Palette.INK_SOFT)
	var done := 1.0 - time_left / night_length
	hud.draw_rect(Rect2(bar.position, Vector2(bar.size.x * done, bar.size.y)), Palette.SLATE_LIGHT.lerp(Palette.MUSTARD, done))
	PixelArt.ellipse(hud, Rect2(bar.position.x + bar.size.x * done - 2, 4, 5, 5), Palette.PAPER if done < 0.75 else Palette.MUSTARD)
	PixelFont.draw_text(hud, Vector2(204, 4), "%d:%02d" % [int(time_left) / 60, int(time_left) % 60], Palette.PAPER, Palette.INK)
	for p in level.players():
		if p.form == Player.Form.TAOIST:
			PixelFont.draw_text(hud, Vector2(4, 4), "P%d WARD %d" % [p.player_index, wards_left(p)], Palette.MUSTARD, Palette.INK)
	var c := counts()
	PixelFont.draw_text(hud, Vector2(100, 10), "PEOPLE %d  JIANGSHI %d  COFFINS %d" % [c[0], c[1], unburied_coffins()], Palette.STONE_LIGHT, Palette.INK)
	if state == "intro":
		_banner("NIGHT %d" % night_number, "SOMEONE IN TOWN HAS BEEN BITTEN...")
		var goal := "GO LIGHT INCENSE AT THE TEMPLE TO BECOME THE TAOIST"
		PixelFont.draw_text(hud, Vector2(floorf((w - PixelFont.text_width(goal)) / 2.0), 100), goal, Palette.MUSTARD, Palette.INK)
	elif _flash_left > 0.0 and state != "over":
		var parts := _flash_text.split("|")
		_banner(parts[0], parts[1])
	elif state == "over":
		var head := "DAWN" if result != "fell" else "THE TOWN FELL"
		if result == "sealed":
			head = "SEALED"
		_banner(head, result_line)
		if can_continue():
			var more := "E / ENTER  NEXT NIGHT    ESC  MENU"
			PixelFont.draw_text(hud, Vector2(floorf((w - PixelFont.text_width(more)) / 2.0), 112), more, Palette.PAPER, Palette.INK)


func _banner(head: String, line: String) -> void:
	var w := 320.0
	hud.draw_rect(Rect2(0, 66, w, 42), Color(Palette.INK, 0.8))
	PixelFont.draw_text(hud, Vector2(floorf((w - PixelFont.text_width_scaled(head, 2)) / 2.0), 72), head, Palette.MUSTARD, Palette.VERMILION_DARK, 2)
	PixelFont.draw_text(hud, Vector2(floorf((w - PixelFont.text_width(line)) / 2.0), 92), line, Palette.PAPER, Palette.INK)
