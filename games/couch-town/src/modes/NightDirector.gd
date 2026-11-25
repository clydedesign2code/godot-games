extends Node

## 夜晚回合：一個晚上一回合，目標明確（參考 Crawl 的一回合一個目標、角色輪替）。
## 開場時鎮上有一個人（鎮民或 AI 朋友，隨機、不告訴你是誰）已經被咬了，過一下就會異變。
##   人類贏：天亮前把所有殭屍砍倒（要先去宮廟上香變道士）；或撐到天亮還有人是人。
##   殭屍贏：天亮前全鎮的人都變成殭屍。
## 這個模式裡真人玩家也會被感染；變成殭屍後就換你去咬人（換邊）。
## 回合結束按 E／Enter 開下一晚（上一晚的第一個殭屍不會連續當）；Esc 回選單。

static var night_number := 0
static var last_zero := -1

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
var time_left := 0.0
var patient_zero: Player
var ever_turned := false
var _intro_left := 0.0
var _flash_text := ""
var _flash_left := 0.0


func _ready() -> void:
	night_number += 1
	Player.infect_players = true
	time_left = night_length
	_intro_left = intro_time
	# AI 朋友這一晚不會自己偷偷變身、變了也不會回家變回來
	level.brain.offscreen_change_chance = 0.0
	level.brain.monster_after_sleep = 0.0
	level.brain.can_revert = false
	for p in level.players():
		p.form_changed.connect(_on_form_changed)
	hud.draw.connect(_draw_hud)
	tint.color = NIGHT_TINT
	call_deferred("_begin")


func _exit_tree() -> void:
	Player.infect_players = false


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


func _on_form_changed(p: Player, f: Player.Form) -> void:
	if f == Player.Form.JIANGSHI:
		ever_turned = true
		if not p.ai_controlled:
			_flash("P%d TURNED INTO A JIANGSHI!" % p.player_index, "TOUCH PEOPLE TO INFECT THEM. HOLDING BREATH HIDES THEM.")
	elif f == Player.Form.TAOIST and not p.ai_controlled:
		_flash("P%d IS THE TAOIST" % p.player_index, "10 SWORD HITS PUT IT IN A COFFIN. BURY IT IN THE GRAVEYARD (EAST)")


func _flash(head: String, line: String) -> void:
	_flash_text = head + "|" + line
	_flash_left = 4.0


## [還是人的人數（含還沒發作的感染者，你看不出來）, 看得到的殭屍數, 還沒被感染的人數]
func counts() -> Array:
	var people := 0
	var monsters := 0
	var clean := 0
	for p in level.players():
		if p.dead or p.away:
			continue
		if p.form == Player.Form.JIANGSHI:
			monsters += 1
		elif p.form == Player.Form.HUMAN or p.form == Player.Form.TAOIST:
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
	if r == "dawn" or r == "sealed":
		tint.color = DAWN_TINT


func _unhandled_input(event: InputEvent) -> void:
	if state != "over":
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		next_night()


func next_night() -> void:
	get_tree().reload_current_scene()


func result_text() -> String:
	match result:
		"sealed":
			return "EVERY JIANGSHI IS BURIED. THE TOWN IS SAFE!"
		"dawn":
			return "DAWN. %d PEOPLE MADE IT THROUGH." % counts()[0]
		"fell":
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
		_banner(head, result_text())
		var more := "E / ENTER  NEXT NIGHT    ESC  MENU"
		PixelFont.draw_text(hud, Vector2(floorf((w - PixelFont.text_width(more)) / 2.0), 112), more, Palette.PAPER, Palette.INK)


func _banner(head: String, line: String) -> void:
	var w := 320.0
	hud.draw_rect(Rect2(0, 66, w, 42), Color(Palette.INK, 0.8))
	PixelFont.draw_text(hud, Vector2(floorf((w - PixelFont.text_width_scaled(head, 2)) / 2.0), 72), head, Palette.MUSTARD, Palette.VERMILION_DARK, 2)
	PixelFont.draw_text(hud, Vector2(floorf((w - PixelFont.text_width(line)) / 2.0), 92), line, Palette.PAPER, Palette.INK)
