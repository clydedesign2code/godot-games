class_name Coffin
extends Node2D

## 中式棺材：AI 殭屍被桃木劍砍倒後封在裡面（蓋子上貼一條黃封條）。
## - 剛封好的一段時間（rest_time）打開只是看一眼，殭屍還昏著，蓋子自己闔上。
## - 封久了會開始抖動（看得出來「現在打開很危險」）；這時候打開，殭屍會滿血跳出來。
## - 再放更久還沒埋（breakout_time），殭屍會自己破棺而出。
## - 人可以抬著走，最多 MAX_CARRIERS 人一起抬，人越多走越快；抬到墓園的空墓穴就能埋掉，埋了就永遠不會再出來。
## 原點在棺材底邊中央；不擋路（拖的人才不會撞到自己拖的棺材）。

signal buried(coffin: Coffin)
signal released(coffin: Coffin, jiangshi: Player)

## 封多久之後打開會放出殭屍（秒）。
@export var rest_time := 30.0
## 封多久還沒埋，殭屍會自己破棺而出（秒）。
@export var breakout_time := 60.0
@export var interact_reach := 18.0

## 最多幾個人一起抬（用戶：大家一起抬比較快，最多四個人）。
const MAX_CARRIERS := 4
## 1～4 個人抬時的走路速度倍率。
const CARRY_SPEED := [0.5, 0.65, 0.8, 0.95]
## 抬的人離棺材太遠就會鬆手。
const CARRY_LEASH := 30.0

var jiangshi: Player = null
## 抬棺的人；第一個是帶頭的（棺材跟著他走）。
var carriers: Array[Player] = []
var dragger: Player:
	get:
		return carriers[0] if not carriers.is_empty() else null
## 房間模式的擊倒永久有效；保留自由小鎮／夜晚的破棺壓力。
var permanent_seal := false
var sealed_for := 0.0
var _peek_t := 0.0
var _gone_t := -1.0
var _shake := 0


func _ready() -> void:
	permanent_seal = Rules.mode == Rules.Mode.ROOMS
	add_to_group("coffins")
	add_to_group("interactables")


func is_restless() -> bool:
	return not permanent_seal and sealed_for >= rest_time


func is_free() -> bool:
	return carriers.is_empty() and _gone_t < 0.0


func can_join() -> bool:
	return _gone_t < 0.0 and carriers.size() < MAX_CARRIERS


## 現在抬棺的人走路要乘上多少（人越多越快）。
func carry_speed() -> float:
	return CARRY_SPEED[clampi(carriers.size(), 1, MAX_CARRIERS) - 1]


## 離破棺而出還剩幾秒。
func breakout_left() -> float:
	return maxf(0.0, breakout_time - sealed_for)


# ─── 互動（玩家）：按互動開始拖 ───

func interact_point() -> Vector2:
	return global_position


func can_interact(p: Player) -> bool:
	return can_join() and p.dragging == null and p.is_person() \
		and not p.is_sitting() and not p.ai_controlled


func interact(p: Player) -> void:
	if can_interact(p):
		p.start_drag(self)


func interact_prompt(_p: Player) -> Array:
	var n := carriers.size()
	return ["CARRY COFFIN" if n == 0 else "HELP CARRY (%d/%d)" % [n, MAX_CARRIERS], is_restless()]


func attach(p: Player) -> bool:
	if p in carriers:
		return true
	if not can_join():
		return false
	carriers.append(p)
	return true


func detach(p: Player) -> void:
	carriers.erase(p)


## 有人掀開棺材蓋：封得夠久就放出殭屍，不然只是看一眼。回傳有沒有放出來。
func open_by(_who: Player) -> bool:
	if _gone_t >= 0.0:
		return false
	if is_restless():
		_release()
		return true
	_peek_t = 1.2
	queue_redraw()
	return false


func _drop_all() -> void:
	for c in carriers.duplicate():
		(c as Player).stop_drag()
	carriers.clear()


func _release() -> void:
	_drop_all()
	var j := jiangshi
	jiangshi = null
	_gone_t = 0.0
	if j != null and is_instance_valid(j):
		j.release_from_coffin(global_position + Vector2(0, 4))
		released.emit(self, j)


## 現在就打開、把裡面的殭屍放出來（F2 讓真人接手一個還封在棺材裡的角色時用）。
func open_now() -> void:
	if _gone_t < 0.0:
		_release()


## 埋進墓穴：棺材消失，殭屍永遠出不來。
func bury() -> void:
	_drop_all()
	if jiangshi != null and is_instance_valid(jiangshi):
		jiangshi.buried = true
		jiangshi.coffin = null
	jiangshi = null
	buried.emit(self)
	queue_free()


func _physics_process(delta: float) -> void:
	if _gone_t >= 0.0:
		_gone_t += delta
		queue_redraw()
		if _gone_t > 0.6:
			queue_free()
		return
	sealed_for += delta
	_peek_t = maxf(0.0, _peek_t - delta)
	if not permanent_seal and sealed_for >= breakout_time:
		# 放太久沒埋：自己破棺而出
		_release()
		return
	# 離太遠的人自動鬆手
	for c in carriers.duplicate():
		var p := c as Player
		if not is_instance_valid(p) or p.dead or p.global_position.distance_to(global_position) > CARRY_LEASH:
			if is_instance_valid(p):
				p.stop_drag()
			carriers.erase(p)
	if dragger != null:
		# 跟在帶頭的人後面
		var back := dragger.drag_direction()
		var target := dragger.global_position - back * 15.0 + Vector2(0, 1)
		global_position = global_position.lerp(target, 1.0 - exp(-12.0 * delta))
	# 封久了會抖，而且越來越常抖
	var shake := 0
	if is_restless():
		var period := 700 if breakout_left() > 15.0 else (350 if breakout_left() > 6.0 else 160)
		if (Time.get_ticks_msec() % period) < 120:
			shake = 1 if (Time.get_ticks_msec() / 40) % 2 == 0 else -1
	if shake != _shake or _peek_t > 0.0 or dragger != null:
		_shake = shake
		queue_redraw()


func _draw() -> void:
	if _gone_t >= 0.0:
		# 蓋子飛走、一團煙
		var k := _gone_t / 0.6
		PixelArt.ellipse(self, Rect2(-12 - k * 6, -14 - k * 6, 24 + k * 12, 14 + k * 8), Color(Palette.JADE_DARK, 0.8 * (1.0 - k)))
		draw_rect(Rect2(-12 + k * 10, -18 - k * 14, 22, 4), Color(Palette.VERMILION_DARK, 1.0 - k))
		return
	var dx := float(_shake)
	PixelArt.ellipse(self, Rect2(-14, -3, 30, 5), Palette.SHADOW)
	# 棺身：腳端（左）矮、頭端（右）高大，深紅漆木＋黑漆箍
	var lift := 3.0 if _peek_t > 0.0 else 0.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(-14 + dx, 0), Vector2(14 + dx, 0), Vector2(14 + dx, -12), Vector2(-14 + dx, -7)]), Palette.INK)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-13 + dx, -1), Vector2(13 + dx, -1), Vector2(13 + dx, -11), Vector2(-13 + dx, -6)]), Palette.VERMILION_DARK)
	for bx: float in [-9.0, 8.0]:
		var h := 5.0 + (bx + 13.0) / 26.0 * 5.0
		draw_rect(Rect2(bx + dx, -1 - h, 2, h), Palette.INK_SOFT)
	# 頭端的端板（看得到一點側面）
	draw_colored_polygon(PackedVector2Array([
		Vector2(13 + dx, -1), Vector2(15 + dx, -2), Vector2(15 + dx, -12), Vector2(13 + dx, -11)]), Palette.VERMILION)
	# 棺蓋：比棺身寬一點，頭端往上翹
	draw_colored_polygon(PackedVector2Array([
		Vector2(-15 + dx, -6 - lift), Vector2(15 + dx, -11 - lift), Vector2(17 + dx, -15 - lift),
		Vector2(15 + dx, -14 - lift), Vector2(-15 + dx, -9 - lift)]), Palette.INK)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-14 + dx, -7 - lift), Vector2(14 + dx, -12 - lift), Vector2(14 + dx, -13 - lift), Vector2(-14 + dx, -8 - lift)]), Palette.WOOD)
	draw_rect(Rect2(15 + dx, -15 - lift, 2, 1), Palette.WOOD_LIGHT)
	# 頭端的金色「壽」紋（簡化成方形圖樣）
	draw_rect(Rect2(13 + dx, -9, 2, 3), Palette.MUSTARD)
	draw_rect(Rect2(13 + dx, -8, 1, 1), Palette.VERMILION_DARK)
	# 黃封條（橫過蓋子），封久了邊角開始翹
	var flap := 1.0 if is_restless() and _shake != 0 else 0.0
	draw_rect(Rect2(-3 + dx, -12 - lift, 4, 8 + lift), Palette.MUSTARD)
	draw_rect(Rect2(-2 + dx, -10 - lift, 2, 1), Palette.VERMILION)
	draw_rect(Rect2(-1 + dx, -8 - lift, 1, 2), Palette.VERMILION)
	if flap > 0.0:
		draw_rect(Rect2(1 + dx, -13 - lift, 2, 1), Palette.MUSTARD)
	if _peek_t > 0.0:
		# 掀開一點：看得到裡面昏著的青白色臉
		draw_rect(Rect2(-9 + dx, -9, 6, 2), Palette.JS_SKIN)
		draw_rect(Rect2(-8 + dx, -9, 1, 1), Palette.INK)
