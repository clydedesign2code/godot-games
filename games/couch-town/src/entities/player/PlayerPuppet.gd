class_name PlayerPuppet
extends RefCounted

## 角色像素人偶：頭用字元圖，脖子、身體、上臂／前臂、大腿／小腿用關節角度即時畫出。
## 每段四肢外加 1px 深色輪廓，手腳跟身體之間永遠有一條線分開，誇張動作也看得清楚。
## 外觀（look）決定比例與顏色：人類（細長 2px 四肢、有脖子、上半身長）、殭屍（清朝官服、官帽、符咒）、
## 狼人（3px 粗四肢、駝背、狼頭、尾巴、破衣服）、醉拳師傅（白背心、光手臂、黑功夫褲、玩家色頭帶腰帶、喝紅的臉、酒葫蘆）。
##
## 座標：原點在腳底中央，y 往上為負。角度單位為度：
##   側面：手臂／大腿 0° = 垂直向下，正值 = 往面向的方向抬；手肘正值 = 前臂再往前彎；膝蓋正值 = 小腿往後彎。
##   正面／背面：0° = 向下，正值 = 往身體外側張開；腳用 lift（抬腳幾 px）表示前後擺動。
## 姿勢字典：drop（整個身體下移 px，負值 = 跳起）、lean（上半身前傾 px）、
##   arm_a / arm_b = Vector2(肩, 肘)、leg_a / leg_b = Vector2(髖, 膝)、lift_a / lift_b、skirt（官服下擺要不要畫）。
##   側面 a = 近側（畫在身體前面）、b = 遠側；正面 a = 畫面右側、b = 畫面左側。

const POSE_NAMES := ["idle", "walk", "sit", "wave", "cheer", "scared", "run", "point", "crouch", "hop", "js_stand", "prowl", "transform", "bow", "swing", "hold_breath", "gasp", "drunk_idle", "drunk_walk", "drunk_punch", "drink"]
const FORMS := ["human", "jiangshi", "werewolf", "taoist", "fighter", "exorcist"]

# ─── 頭（含輪廓）────────────────────────────────────────
# 人類：o 輪廓 h/H 頭髮 s/S 皮膚 e 眼 b 腮紅
const HUMAN_FRONT := [
	"..ooooo..",
	".ohhhhho.",
	"ohhhhhhHo",
	"ohesseSHo",
	"osesseSSo",
	"obssssbSo",
	".ooooooo.",
]
const HUMAN_SIDE := [
	"..oooo..",
	".ohhhhho",
	"ohhhhsso",
	"ohhHseso",
	"ohHsseso",
	"ohHssbso",
	".oooooo.",
]
const HUMAN_BACK := [
	"..ooooo..",
	".ohhhhho.",
	"ohhhhhhHo",
	"ohhhhhhHo",
	"ohhhhhHHo",
	"oShhhhHSo",
	".ooooooo.",
]
# 殭屍：h 官帽 t 帽緣（玩家色）R 頂珠 s/S 青白皮膚 e 眼 y 黃符 r 符上的紅字
const JIANGSHI_FRONT := [
	"...ooo...",
	"...oRo...",
	".ooooooo.",
	"ohhhhhhho",
	"ottttttto",
	"oseyyyeso",
	"osSyrySso",
	"osssyysso",
	".ooooooo.",
]
const JIANGSHI_SIDE := [
	"..ooo...",
	"..oRo...",
	".oooooo.",
	"ohhhhhho",
	"otttttto",
	"ohSsseyo",
	"ohSsssyo",
	"oSssssyo",
	".oooooo.",
]
const JIANGSHI_BACK := [
	"...ooo...",
	"...oRo...",
	".ooooooo.",
	"ohhhhhhho",
	"ottttttto",
	"ohhhhhhho",
	"ohhhhhhho",
	"oSShhhSSo",
	".ooooooo.",
]
# 道士：K 黑色道冠（頂上一顆髻），其餘同人類
const TAOIST_FRONT := [
	"...ooo...",
	"..oKKKo..",
	".oKKKKKo.",
	"oKKKKKKKo",
	"ohesseSHo",
	"osesseSSo",
	"obssssbSo",
	".ooooooo.",
]
const TAOIST_SIDE := [
	"..ooo...",
	".oKKKo..",
	".oKKKKoo",
	"oKKKKKKo",
	"ohhHseso",
	"ohHsseso",
	"ohHssbso",
	".oooooo.",
]
const TAOIST_BACK := [
	"...ooo...",
	"..oKKKo..",
	".oKKKKKo.",
	"oKKKKKKKo",
	"ohhhhhhHo",
	"ohhhhhHHo",
	"oShhhhHSo",
	".ooooooo.",
]
# 醉拳師傅：t/T 玩家色頭帶（背面看得到結垂下來）b 喝紅的臉頰，其餘同人類
const FIGHTER_FRONT := [
	"..ooooo..",
	".ohhhhho.",
	"ottttttTo",
	"ohesseSHo",
	"obbssbbSo",
	"ossssssSo",
	".ooooooo.",
]
const FIGHTER_SIDE := [
	"..oooo..",
	".ohhhhho",
	"ottttTto",
	"ohhHseso",
	"ohHssbbo",
	"ohHsssso",
	".oooooo.",
]
const FIGHTER_BACK := [
	"..ooooo..",
	".ohhhhho.",
	"otttTttto",
	"ohhhthhHo",
	"ohhhthHHo",
	"oShhhhHSo",
	".ooooooo.",
]
# 狼人：f/F 毛 m 口鼻 n 鼻頭 w 尖牙 y 黃眼
const WOLF_FRONT := [
	"o.......o",
	"of.....fo",
	"offoooffo",
	"offfffffo",
	"ofyffyfFo",
	"offmmmfFo",
	"oFmmnmmFo",
	"oFmwmwmFo",
	".ooooooo.",
]
const WOLF_SIDE := [
	".oo.......",
	"offo......",
	"offfooo...",
	"offfffyo..",
	"oFffffffno",
	"oFfffmmmmo",
	"oFFfmwmwmo",
	".oooooooo.",
]
const WOLF_BACK := [
	"o.......o",
	"of.....fo",
	"offoooffo",
	"offfffffo",
	"offfffffo",
	"oFfffffFo",
	"oFFfffFFo",
	"oFFFFFFFo",
	".ooooooo.",
]


# ─────────────────────────── 外觀 ───────────────────────────

## colors：shirt、shirt_dark、hair、hair_dark（玩家色）。
static func look(form: String, colors: Dictionary) -> Dictionary:
	var shirt: Color = colors["shirt"]
	var shirt_dark: Color = colors["shirt_dark"]
	var skin: Color = colors.get("skin", Palette.SKIN)
	var skin_shade: Color = colors.get("skin_shade", Palette.SKIN_SHADE)
	var l := {
		"form": form, "stamp": 2,
		"torso_front": 7, "torso_side": 6, "torso_h": 7, "neck": 1,
		"thigh": 3.5, "shin": 3.5, "upper_arm": 4.5, "forearm": 4.0,
		"head_front": HUMAN_FRONT, "head_side": HUMAN_SIDE, "head_back": HUMAN_BACK,
		"legend": {
			"o": Palette.INK, "h": colors["hair"], "H": colors["hair_dark"],
			"s": skin, "S": skin_shade, "e": Palette.INK, "b": Palette.BLUSH,
		},
		"neck_color": skin_shade,
		"shirt": shirt, "shirt_dark": shirt_dark, "waist": Palette.PANTS,
		"arm": [shirt, skin, skin], "arm_far": [shirt_dark, skin_shade, skin_shade],
		"leg": [Palette.PANTS, Palette.PANTS, Palette.SHOES], "leg_far": [Palette.PANTS_DARK, Palette.PANTS_DARK, Palette.SHOES],
		"robe": false, "tail": false, "badge": false, "torn": false, "taiji": false, "sword": false,
		"tank": false, "gourd": false, "band": false, "cross": false, "blade": "wood",
	}
	match form:
		"jiangshi":
			l["head_front"] = JIANGSHI_FRONT
			l["head_side"] = JIANGSHI_SIDE
			l["head_back"] = JIANGSHI_BACK
			l["legend"] = {
				"o": Palette.INK, "h": Palette.INK_SOFT, "t": shirt, "R": Palette.CORAL,
				"s": Palette.JS_SKIN, "S": Palette.JS_SKIN_SHADE, "e": Palette.INK,
				"y": Palette.MUSTARD, "r": Palette.VERMILION,
			}
			l["neck_color"] = Palette.JS_SKIN_SHADE
			l["shirt"] = Palette.INDIGO_DARK
			l["shirt_dark"] = Palette.INK_SOFT
			l["waist"] = shirt
			l["arm"] = [Palette.INDIGO_DARK, Palette.INDIGO_DARK, Palette.JS_SKIN]
			l["arm_far"] = [Palette.INK_SOFT, Palette.INK_SOFT, Palette.JS_SKIN_SHADE]
			l["leg"] = [Palette.INK_SOFT, Palette.INK_SOFT, Palette.INK]
			l["leg_far"] = [Palette.INK_SOFT, Palette.INK_SOFT, Palette.INK]
			l["robe"] = true
			l["badge"] = true
			l["trim"] = shirt
		"taoist":
			# 道士：黃道袍（下擺蓋腿）、玩家色腰帶與滾邊、胸前太極、黑道冠，手持桃木劍
			l["head_front"] = TAOIST_FRONT
			l["head_side"] = TAOIST_SIDE
			l["head_back"] = TAOIST_BACK
			var legend: Dictionary = l["legend"]
			legend["K"] = Palette.INK_SOFT
			l["shirt"] = Palette.MUSTARD
			l["shirt_dark"] = Palette.MUSTARD_DARK
			l["waist"] = shirt
			l["arm"] = [Palette.MUSTARD, Palette.MUSTARD, skin]
			l["arm_far"] = [Palette.MUSTARD_DARK, Palette.MUSTARD_DARK, skin_shade]
			l["leg"] = [Palette.INK_SOFT, Palette.INK_SOFT, Palette.INK]
			l["leg_far"] = [Palette.INK_SOFT, Palette.INK_SOFT, Palette.INK]
			l["robe"] = true
			l["trim"] = shirt
			l["taiji"] = true
			l["sword"] = true
		"exorcist":
			# 驅魔人（原創，照電影慣例的樣子）：黑長袍蓋腿、白領、胸前銀十字架、玩家色腰帶，手拿銀匕首
			l["shirt"] = Palette.INK_SOFT
			l["shirt_dark"] = Palette.INK
			l["waist"] = shirt
			l["neck_color"] = Palette.PAPER
			l["arm"] = [Palette.INK_SOFT, Palette.INK_SOFT, skin]
			l["arm_far"] = [Palette.INK, Palette.INK, skin_shade]
			l["leg"] = [Palette.INK_SOFT, Palette.INK_SOFT, Palette.INK]
			l["leg_far"] = [Palette.INK, Palette.INK, Palette.INK]
			l["robe"] = true
			l["trim"] = shirt
			l["cross"] = true
			l["sword"] = true
			l["blade"] = "silver"
		"fighter":
			# 醉拳師傅（原創，不是任何真人）：白背心、光手臂、黑色功夫褲、玩家色頭帶與腰帶、喝紅的臉、腰上掛酒葫蘆
			l["head_front"] = FIGHTER_FRONT
			l["head_side"] = FIGHTER_SIDE
			l["head_back"] = FIGHTER_BACK
			var legend: Dictionary = l["legend"]
			legend["t"] = shirt
			legend["T"] = shirt_dark
			legend["b"] = Palette.CORAL
			l["skin"] = skin
			l["shirt"] = Palette.PAPER
			l["shirt_dark"] = Palette.CREAM_DARK
			l["waist"] = shirt
			l["arm"] = [skin, skin, skin]
			l["arm_far"] = [skin_shade, skin_shade, skin_shade]
			l["leg"] = [Palette.INK_SOFT, Palette.INK_SOFT, Palette.INK]
			l["leg_far"] = [Palette.INK_SOFT, Palette.INK_SOFT, Palette.INK]
			l["tank"] = true
			l["gourd"] = true
			l["band"] = true
			l["band_color"] = shirt
		"werewolf":
			l["stamp"] = 3
			l["torso_front"] = 9
			l["torso_side"] = 8
			l["neck"] = 0
			l["upper_arm"] = 5.0
			l["forearm"] = 4.5
			l["head_front"] = WOLF_FRONT
			l["head_side"] = WOLF_SIDE
			l["head_back"] = WOLF_BACK
			l["legend"] = {
				"o": Palette.INK, "f": Palette.FUR, "F": Palette.FUR_DARK, "m": Palette.FUR_LIGHT,
				"n": Palette.INK, "w": Palette.PAPER, "y": Palette.MUSTARD,
			}
			l["arm"] = [shirt, Palette.FUR, Palette.FUR_DARK]
			l["arm_far"] = [shirt_dark, Palette.FUR_DARK, Palette.FUR_DARK]
			l["leg"] = [Palette.PANTS, Palette.FUR, Palette.FUR_DARK]
			l["leg_far"] = [Palette.PANTS_DARK, Palette.FUR_DARK, Palette.FUR_DARK]
			l["tail"] = true
			l["torn"] = true
	return l


# ─────────────────────────── 姿勢 ───────────────────────────

static func _base() -> Dictionary:
	return {
		"drop": 0, "lean": 0,
		"arm_a": Vector2(6, 8), "arm_b": Vector2(6, 8),
		"leg_a": Vector2(0, 0), "leg_b": Vector2(0, 0),
		"lift_a": 0, "lift_b": 0, "skirt": true, "fore": 1.0,
		"arm_in": 0, "hide_back_arms": false,
	}


## view："front" / "back" / "side"。t：動畫時間（秒）或步態相位 0..1。
static func pose(name: String, view: String, t: float) -> Dictionary:
	var p := _base()
	var side := view == "side"
	match name:
		"idle":
			# 呼吸：每 1.2 秒身體下沉 1px 一次
			p["drop"] = 1 if fmod(t, 1.2) > 0.9 else 0
			if not side:
				p["arm_a"] = Vector2(8, -6)
				p["arm_b"] = Vector2(8, -6)
		"walk":
			var s := sin(t * TAU)
			if side:
				p["leg_a"] = Vector2(30.0 * s, 12.0 + maxf(0.0, -s) * 40.0)
				p["leg_b"] = Vector2(-30.0 * s, 12.0 + maxf(0.0, s) * 40.0)
				p["arm_a"] = Vector2(-34.0 * s, 25.0)
				p["arm_b"] = Vector2(34.0 * s, 25.0)
				p["drop"] = 1 if absf(s) > 0.7 else 0
			else:
				p["lift_a"] = roundi(2.0 * maxf(0.0, s))
				p["lift_b"] = roundi(2.0 * maxf(0.0, -s))
				p["arm_a"] = Vector2(8.0 + 14.0 * maxf(0.0, -s), -8.0)
				p["arm_b"] = Vector2(8.0 + 14.0 * maxf(0.0, s), -8.0)
				p["drop"] = 1 if absf(s) > 0.7 else 0
		"sit":
			# 大腿水平往前、小腿垂下；前臂靠在桌上
			p["drop"] = 3
			p["skirt"] = false
			p["leg_a"] = Vector2(90, 90)
			p["leg_b"] = Vector2(90, 90)
			p["arm_a"] = Vector2(45, 45)
			p["arm_b"] = Vector2(45, 45)
		"wave":
			var swing := 15.0 * sin(t * TAU * 2.0)
			if side:
				p["arm_a"] = Vector2(95, 75.0 + swing)
			else:
				p["arm_a"] = Vector2(140, 25.0 + swing)
		"cheer":
			p["drop"] = -3
			if side:
				p["arm_a"] = Vector2(135, 15)
				p["arm_b"] = Vector2(-135, -15)
				p["leg_a"] = Vector2(30, 50)
				p["leg_b"] = Vector2(-20, 40)
			else:
				p["arm_a"] = Vector2(150, 15)
				p["arm_b"] = Vector2(150, 15)
				p["leg_a"] = Vector2(18, 0)
				p["leg_b"] = Vector2(18, 0)
		"scared":
			p["drop"] = 2
			p["lean"] = -1
			if side:
				p["lean"] = -2
				p["arm_a"] = Vector2(100, 75)
				p["arm_b"] = Vector2(80, 90)
				p["leg_a"] = Vector2(35, 60)
				p["leg_b"] = Vector2(-15, 30)
			else:
				p["arm_a"] = Vector2(60, 120)
				p["arm_b"] = Vector2(60, 120)
				p["leg_a"] = Vector2(14, 0)
				p["leg_b"] = Vector2(14, 0)
		"run":
			var s := sin(t * TAU)
			p["lean"] = 2
			if side:
				p["leg_a"] = Vector2(50.0 * s, 20.0 + maxf(0.0, -s) * 80.0)
				p["leg_b"] = Vector2(-50.0 * s, 20.0 + maxf(0.0, s) * 80.0)
				p["arm_a"] = Vector2(-60.0 * s, 80.0)
				p["arm_b"] = Vector2(60.0 * s, 80.0)
				p["drop"] = 1 if absf(s) > 0.7 else -1
			else:
				p["lift_a"] = roundi(3.0 * maxf(0.0, s))
				p["lift_b"] = roundi(3.0 * maxf(0.0, -s))
				p["arm_a"] = Vector2(25.0 + 25.0 * maxf(0.0, -s), -40.0)
				p["arm_b"] = Vector2(25.0 + 25.0 * maxf(0.0, s), -40.0)
		"point":
			p["arm_a"] = Vector2(90, 0)
		"crouch":
			p["drop"] = 3
			p["lean"] = 2
			if side:
				p["leg_a"] = Vector2(70, 120)
				p["leg_b"] = Vector2(40, 110)
				p["arm_a"] = Vector2(40, 50)
				p["arm_b"] = Vector2(25, 50)
			else:
				p["leg_a"] = Vector2(30, 0)
				p["leg_b"] = Vector2(30, 0)
				p["arm_a"] = Vector2(30, -20)
				p["arm_b"] = Vector2(30, -20)
		"js_stand", "hop":
			# 殭屍：雙臂平舉、雙腿併攏僵直。hop 的 t = 跳躍相位 0..1（前 65% 在空中）
			if side:
				p["arm_a"] = Vector2(90, 0)
				p["arm_b"] = Vector2(90, 0)
			else:
				# 殭屍的手是往前平伸：正面看＝朝著鏡頭，只看到胸前兩截縮短的袖子和手掌；
				# 背面看＝手在身體前面被擋住，只看得到背影
				p["arm_a"] = Vector2(-4, 0)
				p["arm_b"] = Vector2(-4, 0)
				p["fore"] = 0.7
				p["arm_in"] = 2
				p["hide_back_arms"] = true
			if name == "hop":
				if t < 0.65:
					p["drop"] = -roundi(4.0 * sin(PI * t / 0.65))
				else:
					p["drop"] = 1
		"prowl":
			# 狼人站著：駝背、手垂低、膝微彎
			p["lean"] = 2
			p["drop"] = 1
			if side:
				p["arm_a"] = Vector2(20, 35)
				p["arm_b"] = Vector2(35, 30)
				p["leg_a"] = Vector2(15, 30)
				p["leg_b"] = Vector2(-10, 20)
			else:
				p["arm_a"] = Vector2(20, -15)
				p["arm_b"] = Vector2(20, -15)
				p["leg_a"] = Vector2(10, 0)
				p["leg_b"] = Vector2(10, 0)
		"bow":
			# 在香爐前鞠躬上香：上身前傾、雙手合在胸前
			p["lean"] = 2
			p["drop"] = 1
			if side:
				p["arm_a"] = Vector2(70, 70)
				p["arm_b"] = Vector2(60, 80)
			else:
				p["arm_a"] = Vector2(-20, 150)
				p["arm_b"] = Vector2(-20, 150)
				p["arm_in"] = 1
		"swing":
			# 揮劍：t 0..1，從高舉到前下方（前段快、後段收）
			var k := 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 2.0)
			p["lean"] = 1 if k > 0.4 else 0
			if side:
				p["arm_a"] = Vector2(lerpf(165.0, 55.0, k), lerpf(0.0, 15.0, k))
				p["leg_a"] = Vector2(lerpf(0.0, 25.0, k), lerpf(0.0, 20.0, k))
				p["leg_b"] = Vector2(lerpf(0.0, -15.0, k), 10.0)
			else:
				p["arm_a"] = Vector2(lerpf(160.0, 40.0, k), lerpf(10.0, -40.0, k))
		"hold_breath":
			# 憋氣：雙手摀住嘴、縮著不動
			p["drop"] = 1
			if side:
				p["arm_a"] = Vector2(60, 105)
				p["arm_b"] = Vector2(50, 110)
			else:
				p["arm_a"] = Vector2(15, 150)
				p["arm_b"] = Vector2(15, 150)
				p["arm_in"] = 1
		"gasp":
			# 憋不住了：大口吸氣、身體往後仰
			p["lean"] = -1
			p["drop"] = -1
			p["arm_a"] = Vector2(25, 10)
			p["arm_b"] = Vector2(25, 10)
		"drunk_idle":
			# 醉拳師傅站著：身子慢慢晃、膝蓋微彎、拳頭鬆鬆的；偶爾打個嗝（往上一頓）
			p["lean"] = roundi(1.4 * sin(t * 2.4))
			p["drop"] = -1 if fmod(t, 2.6) > 2.45 else 1
			if side:
				p["arm_a"] = Vector2(45, 70)
				p["arm_b"] = Vector2(-15, 50)
				p["leg_a"] = Vector2(18, 30)
				p["leg_b"] = Vector2(-12, 15)
			else:
				p["arm_a"] = Vector2(30, 70 + 15.0 * sin(t * 2.4))
				p["arm_b"] = Vector2(15, 20)
				p["leg_a"] = Vector2(10, 0)
				p["leg_b"] = Vector2(6, 0)
		"drunk_walk":
			# 醉步：每一步身子往一邊歪、手亂揮
			var s := sin(t * TAU)
			p["lean"] = roundi(1.8 * s)
			if side:
				p["leg_a"] = Vector2(34.0 * s, 15.0 + maxf(0.0, -s) * 45.0)
				p["leg_b"] = Vector2(-34.0 * s, 15.0 + maxf(0.0, s) * 45.0)
				p["arm_a"] = Vector2(-10.0 + 60.0 * s, 55.0)
				p["arm_b"] = Vector2(30.0 - 45.0 * s, 60.0)
				p["drop"] = 1 if absf(s) > 0.6 else 0
			else:
				p["lift_a"] = roundi(2.0 * maxf(0.0, s))
				p["lift_b"] = roundi(2.0 * maxf(0.0, -s))
				p["arm_a"] = Vector2(20.0 + 45.0 * maxf(0.0, s), 35.0)
				p["arm_b"] = Vector2(20.0 + 45.0 * maxf(0.0, -s), 35.0)
				p["drop"] = 1 if absf(s) > 0.6 else 0
		"drunk_punch":
			# 醉拳：t 0..1，先往後仰蓄力，再整個人撲出去一拳，最後歪著收回來
			var k := clampf(t, 0.0, 1.0)
			var hit := 0.0 if k < 0.3 else (1.0 if k < 0.7 else 1.0 - (k - 0.7) / 0.3)
			p["lean"] = -1 if k < 0.3 else roundi(2.0 * hit)
			if side:
				p["arm_a"] = Vector2(lerpf(-45.0, 92.0, hit), lerpf(110.0, 0.0, hit))
				p["arm_b"] = Vector2(lerpf(70.0, 30.0, hit), lerpf(90.0, 100.0, hit))
				p["leg_a"] = Vector2(lerpf(10.0, 45.0, hit), lerpf(20.0, 25.0, hit))
				p["leg_b"] = Vector2(lerpf(-5.0, -30.0, hit), 15.0)
				p["drop"] = 1 if hit > 0.5 else 0
			else:
				p["arm_a"] = Vector2(lerpf(25.0, 100.0, hit), lerpf(120.0, -5.0, hit))
				p["arm_b"] = Vector2(25, 110)
				p["leg_a"] = Vector2(lerpf(5.0, 18.0, hit), 0)
				p["leg_b"] = Vector2(8, 0)
				p["drop"] = 1 if hit > 0.5 else 0
		"drink":
			# 仰頭灌一口：一手把酒舉到嘴邊、身子往後仰
			p["lean"] = -1
			p["hold_gourd"] = true
			if side:
				p["arm_a"] = Vector2(150, 75)
				p["arm_b"] = Vector2(20, 40)
			else:
				p["arm_a"] = Vector2(25, 155)
				p["arm_b"] = Vector2(20, 30)
				p["arm_in"] = 1
		"transform":
			# 變身瞬間：雙手張開、微微跳起，左右抖動
			p["drop"] = -1
			p["lean"] = 1 if fmod(t, 0.1) < 0.05 else -1
			if side:
				p["arm_a"] = Vector2(120, -10)
				p["arm_b"] = Vector2(-120, 10)
				p["leg_a"] = Vector2(15, 10)
				p["leg_b"] = Vector2(-15, 10)
			else:
				p["arm_a"] = Vector2(110, 20)
				p["arm_b"] = Vector2(110, 20)
				p["leg_a"] = Vector2(15, 0)
				p["leg_b"] = Vector2(15, 0)
	return p


## 外觀與姿勢合起來的大概外框（測試與鏡頭邊距用）。
static func bounds(l: Dictionary) -> Rect2:
	var head_rows: int = (l["head_front"] as Array).size()
	var stamp: int = l["stamp"]
	var top := 1 + stamp + int(l["thigh"] + l["shin"]) + int(l["torso_h"]) + 1 + int(l["neck"]) + head_rows
	var half: int = int(l["torso_front"]) / 2 + stamp + 2
	return Rect2(-half, -top, half * 2, top)


# ─────────────────────────── 繪製 ───────────────────────────

## flip = 面向左（側面時以 x=0 為軸鏡像）。
static func draw(ci: CanvasItem, view: String, flip: bool, p: Dictionary, l: Dictionary) -> void:
	var drop: int = p["drop"]
	var lean: int = p["lean"]
	var stamp: int = l["stamp"]
	var ctx := {"ci": ci, "flip": flip and view == "side", "stamp": stamp}
	var leg_len: float = l["thigh"] + l["shin"]
	var hip_y := -(1 + stamp) - int(leg_len) + drop
	var torso_h: int = l["torso_h"]
	var torso_top := hip_y - torso_h
	var outline_top := torso_top - 1
	var neck: int = l["neck"]
	var head_bottom := outline_top if neck == 0 else outline_top - neck - 1
	var side := view == "side"
	var head_rows: Array = l["head_side"] if side else (l["head_front"] if view == "front" else l["head_back"])
	var head_w: int = (head_rows[0] as String).length()
	var head_origin := Vector2(-4 + lean, head_bottom - head_rows.size() + 1)
	var skirt: bool = l["robe"] and p["skirt"]
	if side:
		var tw: int = l["torso_side"]
		var tx := -tw / 2 + lean
		var sh_near := Vector2(-1 + lean, torso_top)
		var sh_far := Vector2(-1 - stamp + lean, torso_top)
		var hip_near := Vector2(-1, hip_y)
		var hip_far := Vector2(-1 - stamp, hip_y)
		if l["tail"]:
			_tail(ctx, Vector2(hip_far.x - 1, hip_y - 1), -115.0, l)
		_arm(ctx, sh_far, p["arm_b"], 1.0, l["arm_far"], l)
		_leg_side(ctx, hip_far, p["leg_b"], l["leg_far"], l)
		_leg_side(ctx, hip_near, p["leg_a"], l["leg"], l)
		if skirt:
			_skirt(ctx, Rect2(tx, hip_y, tw + 1, int(leg_len) - 1), l)
		_torso(ctx, Rect2(tx, torso_top, tw, torso_h), l, false)
		if l["gourd"] and not p.get("hold_gourd", false):
			_gourd(ctx, Vector2(tx - 2, hip_y - 2))
		if neck > 0:
			_neck(ctx, Rect2(-2 + lean, outline_top - neck, 3, neck), l)
		_head(ctx, head_origin, head_rows, l["legend"], head_w)
		if l["band"]:
			# 頭帶的結飄在腦後
			var bt := Vector2(head_origin.x - 2, head_origin.y + 2)
			_rect(ctx, Rect2(bt.x - 1, bt.y - 1, 3, 3), Palette.INK)
			_rect(ctx, Rect2(bt.x - 2, bt.y + 1, 2, 2), Palette.INK)
			_rect(ctx, Rect2(bt.x, bt.y, 2, 1), l["band_color"])
			_rect(ctx, Rect2(bt.x - 1, bt.y + 1, 2, 1), l["band_color"])
		var grip := _arm(ctx, sh_near, p["arm_a"], 1.0, l["arm"], l)
		if p.get("hold_gourd", false):
			# 仰頭喝：葫蘆舉在嘴邊
			var gh: Vector2 = grip[0]
			_gourd(ctx, Vector2(floorf(gh.x) + 1, floorf(gh.y) - 2))
		if l["sword"]:
			_draw_trail(ctx, p, l, sh_near, 1.0)
			_sword(ctx, grip, 1.0, l["blade"])
	else:
		var tw: int = l["torso_front"]
		var half := tw / 2
		var back := view == "back"
		var arm_r := half + 1
		var arm_l := -arm_r - stamp + 1
		var leg_r := half - 1
		var leg_l := -leg_r - stamp + 1
		var sh_y := torso_top
		# 手往鏡頭方向伸時，肩膀往內收，手臂疊在胸前
		var arm_in: int = p["arm_in"]
		arm_r -= arm_in
		arm_l += arm_in
		if back:
			if l["tail"]:
				_tail(ctx, Vector2(-1, hip_y - 1), 20.0, l)
			if not p["hide_back_arms"]:
				var back_grip := _arm(ctx, Vector2(arm_r + lean, sh_y), p["arm_a"], 1.0, l["arm"], l, p["fore"])
				_arm(ctx, Vector2(arm_l + lean, sh_y), p["arm_b"], -1.0, l["arm"], l, p["fore"])
				if l["sword"]:
					_sword(ctx, back_grip, 1.0, l["blade"])
		_leg_front(ctx, Vector2(leg_r, hip_y), p["leg_a"], p["lift_a"], 1.0, l["leg"], l)
		_leg_front(ctx, Vector2(leg_l, hip_y), p["leg_b"], p["lift_b"], -1.0, l["leg"], l)
		if skirt:
			_skirt(ctx, Rect2(-half - 1 + lean, hip_y, tw + 2, int(leg_len) - 1), l)
		_torso(ctx, Rect2(-half + lean, torso_top, tw, torso_h), l, not back)
		if l["gourd"] and not p.get("hold_gourd", false):
			_gourd(ctx, Vector2((-half - 3 if back else half) + lean, hip_y - 2))
		if neck > 0:
			_neck(ctx, Rect2(-1 + lean, outline_top - neck, 3, neck), l)
		head_origin.x = -head_w / 2 + lean
		_head(ctx, head_origin, head_rows, l["legend"], head_w)
		if not back:
			var front_grip := _arm(ctx, Vector2(arm_r + lean, sh_y), p["arm_a"], 1.0, l["arm"], l, p["fore"])
			_arm(ctx, Vector2(arm_l + lean, sh_y), p["arm_b"], -1.0, l["arm"], l, p["fore"])
			if p.get("hold_gourd", false):
				var gh: Vector2 = front_grip[0]
				_gourd(ctx, Vector2(floorf(gh.x) - 1, floorf(gh.y) - 2))
			if l["sword"]:
				_draw_trail(ctx, p, l, Vector2(arm_r + lean, sh_y), 1.0)
				_sword(ctx, front_grip, 1.0, l["blade"])


static func _dir(deg: float, sign: float) -> Vector2:
	var a := deg_to_rad(deg)
	return Vector2(sin(a) * sign, cos(a))


## 畫一隻手臂；回傳 [手的位置, 前臂方向角度]（給持劍用）。
static func _arm(ctx: Dictionary, shoulder: Vector2, angles: Vector2, sign: float, c: Array, l: Dictionary, fore: float = 1.0, draw_it: bool = true) -> Array:
	var elbow := shoulder + _dir(angles.x, sign) * float(l["upper_arm"]) * fore
	var hand := elbow + _dir(angles.x + angles.y, sign) * float(l["forearm"]) * fore
	if draw_it:
		_limb(ctx, [shoulder, elbow, hand], [c[0], c[1]], c[2], false)
	return [hand, angles.x + angles.y, sign]


## 桃木劍：沿前臂方向伸出 11px 的木劍身、深色護手、紅色劍穗。alpha < 1 時只畫劍身殘影（揮劍軌跡）。
## blade："wood" 道士的桃木劍；"silver" 驅魔人的銀匕首（短、銀色、十字形護手、沒有劍穗）。
static func _sword(ctx: Dictionary, grip: Array, alpha: float = 1.0, blade: String = "wood") -> void:
	var hand: Vector2 = grip[0]
	var deg: float = grip[1]
	var sign: float = grip[2]
	var dir := _dir(deg, sign)
	var base := hand + dir * 1.5
	var tip := base + dir * (6.0 if blade == "silver" else 11.0)
	if alpha < 1.0:
		var steps := 12
		for i in range(steps + 1):
			var q := base.lerp(tip, float(i) / steps)
			_rect(ctx, Rect2(floorf(q.x), floorf(q.y), 2, 2), Color(Palette.PAPER, alpha))
		return
	var saved: int = ctx["stamp"]
	ctx["stamp"] = 2
	if blade == "silver":
		_limb(ctx, [base, base.lerp(tip, 0.5), tip], [Palette.STONE_LIGHT, Palette.STONE_LIGHT], Palette.PAPER, false)
		ctx["stamp"] = saved
		var cross_bar := Vector2(-dir.y, dir.x)
		for k in [-1, 0, 1]:
			var g: Vector2 = (base + cross_bar * k).floor()
			_rect(ctx, Rect2(g.x, g.y, 2, 2), Palette.STONE_DARK)
		return
	_limb(ctx, [base, base.lerp(tip, 0.5), tip], [Palette.WOOD_LIGHT, Palette.WOOD_LIGHT], Palette.HONEY_LIGHT, false)
	ctx["stamp"] = saved
	# 護手（跟劍身垂直）與劍穗
	var across := Vector2(-dir.y, dir.x)
	for k in [-2, -1, 0, 1, 2]:
		var g: Vector2 = (base + across * k).floor()
		_rect(ctx, Rect2(g.x, g.y, 2, 2), Palette.WOOD_DARK)
	var tassel := (hand - dir * 1.0).floor()
	_rect(ctx, Rect2(tassel.x, tassel.y + 1, 1, 3), Palette.VERMILION)
	_rect(ctx, Rect2(tassel.x, tassel.y + 4, 1, 1), Palette.MUSTARD)


static func _leg_side(ctx: Dictionary, hip: Vector2, angles: Vector2, c: Array, l: Dictionary) -> void:
	var knee := hip + _dir(angles.x, 1.0) * float(l["thigh"])
	var ankle := knee + _dir(angles.x - angles.y, 1.0) * float(l["shin"])
	_limb(ctx, [hip, knee, ankle], [c[0], c[1]], c[2], true)


static func _leg_front(ctx: Dictionary, hip: Vector2, angles: Vector2, lift: int, sign: float, c: Array, l: Dictionary) -> void:
	var length: float = float(l["thigh"]) + float(l["shin"]) - lift
	var ankle := hip + _dir(angles.x, sign) * length
	var knee := hip.lerp(ankle, 0.5)
	_limb(ctx, [hip, knee, ankle], [c[0], c[1]], c[2], false)


static func _tail(ctx: Dictionary, root: Vector2, deg: float, l: Dictionary) -> void:
	var mid := root + _dir(deg, 1.0) * 3.0
	var tip := mid + _dir(deg - 30.0, 1.0) * 3.0
	_limb(ctx, [root, mid, tip], [Palette.FUR_DARK, Palette.FUR], Palette.FUR_LIGHT, false)


## 沿著關節點蓋 stamp×stamp 的像素章：先整條蓋外圈 1px 的輪廓，再蓋顏色，最後一章是手／鞋。
static func _limb(ctx: Dictionary, joints: Array, seg_colors: Array, end_color: Color, toe: bool) -> void:
	var n: int = ctx["stamp"]
	var stamps: Array[Vector2i] = []
	var stamp_seg: Array[int] = []
	for i in range(joints.size() - 1):
		var a: Vector2 = joints[i]
		var b: Vector2 = joints[i + 1]
		var steps := maxi(1, int(ceil(a.distance_to(b) * 2.0)))
		for k in range(steps + 1):
			var q := a.lerp(b, float(k) / steps)
			var cell := Vector2i(int(floor(q.x + 0.5)), int(floor(q.y + 0.5)))
			if stamps.is_empty() or stamps[-1] != cell:
				stamps.append(cell)
				stamp_seg.append(i)
	var last := stamps[-1]
	for cell in stamps:
		_rect(ctx, Rect2(cell.x - 1, cell.y - 1, n + 2, n + 2), Palette.INK)
	if toe:
		_rect(ctx, Rect2(last.x + n, last.y + n - 3, 2, 4), Palette.INK)
	for j in range(stamps.size()):
		_rect(ctx, Rect2(stamps[j].x, stamps[j].y, n, n), seg_colors[stamp_seg[j]])
	_rect(ctx, Rect2(last.x, last.y, n, n), end_color)
	if toe:
		_rect(ctx, Rect2(last.x + n, last.y + n - 2, 1, 2), end_color)


## 揮劍時在劍的前兩個位置畫淡淡的殘影（Crawl 式的動態模糊）。
static func _draw_trail(ctx: Dictionary, p: Dictionary, l: Dictionary, shoulder: Vector2, sign: float) -> void:
	if not p.has("trail"):
		return
	var alpha := 0.55
	for angles: Vector2 in p["trail"]:
		var g := _arm(ctx, shoulder, angles, sign, l["arm"], l, 1.0, false)
		_sword(ctx, g, alpha, l["blade"])
		alpha *= 0.55


static func _torso(ctx: Dictionary, fill: Rect2, l: Dictionary, front: bool) -> void:
	_rect(ctx, fill.grow(1), Palette.INK)
	_rect(ctx, Rect2(fill.position, Vector2(fill.size.x, fill.size.y - 1)), l["shirt"])
	_rect(ctx, Rect2(fill.end.x - 1, fill.position.y, 1, fill.size.y - 1), l["shirt_dark"])
	_rect(ctx, Rect2(fill.position.x, fill.end.y - 1, fill.size.x, 1), l["waist"])
	if l["tank"]:
		# 白背心：肩膀露出皮膚，正面是 U 字領口
		var sk: Color = l["skin"]
		if front:
			_rect(ctx, Rect2(fill.position.x, fill.position.y, 1, 2), sk)
			_rect(ctx, Rect2(fill.end.x - 1, fill.position.y, 1, 2), sk)
			var cx := fill.position.x + floorf(fill.size.x / 2.0)
			_rect(ctx, Rect2(cx - 1, fill.position.y, 3, 1), sk)
			_rect(ctx, Rect2(cx, fill.position.y + 1, 1, 1), sk)
		else:
			_rect(ctx, Rect2(fill.position.x, fill.position.y, fill.size.x, 1), sk)
			_rect(ctx, Rect2(fill.position.x + 1, fill.position.y, 2, 1), l["shirt"])
		# 腰帶垂下來的一截
		_rect(ctx, Rect2(fill.position.x + 1, fill.end.y, 2, 2), Palette.INK)
		_rect(ctx, Rect2(fill.position.x + 1, fill.end.y, 1, 2), l["waist"])
	if l["badge"] and front:
		# 官服胸前的補子
		var c := Vector2(fill.position.x + floorf(fill.size.x / 2.0) - 1, fill.position.y + 2)
		_rect(ctx, Rect2(c.x, c.y, 3, 3), Palette.MUSTARD)
		_rect(ctx, Rect2(c.x + 1, c.y + 1, 1, 1), l["trim"])
	if l["cross"] and front:
		# 胸前的銀十字架（掛在白領下面）
		var c := Vector2(fill.position.x + floorf(fill.size.x / 2.0), fill.position.y + 1)
		_rect(ctx, Rect2(c.x, c.y, 1, 5), Palette.STONE_LIGHT)
		_rect(ctx, Rect2(c.x - 1, c.y + 1, 3, 1), Palette.STONE_LIGHT)
		_rect(ctx, Rect2(c.x, c.y, 1, 1), Palette.PAPER)
	if l["taiji"] and front:
		# 胸前小太極
		var c := Vector2(fill.position.x + floorf(fill.size.x / 2.0) - 1, fill.position.y + 1)
		_rect(ctx, Rect2(c.x, c.y, 3, 3), Palette.INK)
		_rect(ctx, Rect2(c.x, c.y, 2, 1), Palette.PAPER)
		_rect(ctx, Rect2(c.x, c.y + 1, 1, 1), Palette.PAPER)
		_rect(ctx, Rect2(c.x + 2, c.y + 2, 1, 1), Palette.PAPER)
	elif l["robe"] and not (l["cross"] and front):
		_rect(ctx, Rect2(fill.position.x + floorf(fill.size.x / 2.0), fill.position.y, 1, fill.size.y - 1), l["trim"] if not front else l["shirt_dark"])
	if l["torn"]:
		# 撐破的上衣：下擺鋸齒、胸口露毛
		for x in range(int(fill.size.x)):
			if x % 2 == 0:
				_rect(ctx, Rect2(fill.position.x + x, fill.end.y - 2, 1, 1), Palette.FUR)
		var cx := fill.position.x + floorf(fill.size.x / 2.0)
		_rect(ctx, Rect2(cx - 1, fill.position.y, 3, 1), Palette.FUR)
		_rect(ctx, Rect2(cx, fill.position.y + 1, 1, 1), Palette.FUR)


## 腰上掛的酒葫蘆（上小下大，綁一圈紅繩）。pos = 葫蘆左上角。
static func _gourd(ctx: Dictionary, pos: Vector2) -> void:
	_rect(ctx, Rect2(pos.x, pos.y - 1, 3, 2), Palette.INK)
	_rect(ctx, Rect2(pos.x - 1, pos.y + 1, 5, 5), Palette.INK)
	_rect(ctx, Rect2(pos.x + 1, pos.y - 1, 1, 1), Palette.WOOD_DARK)
	_rect(ctx, Rect2(pos.x, pos.y + 2, 3, 3), Palette.HONEY)
	_rect(ctx, Rect2(pos.x, pos.y + 2, 1, 1), Palette.HONEY_LIGHT)
	_rect(ctx, Rect2(pos.x + 2, pos.y + 3, 1, 2), Palette.HONEY_DARK)
	_rect(ctx, Rect2(pos.x, pos.y + 1, 3, 1), Palette.VERMILION)


static func _skirt(ctx: Dictionary, r: Rect2, l: Dictionary) -> void:
	# 官服下擺：蓋住腿，只露出鞋子；下緣一條玩家色的邊
	if r.size.y <= 0.0:
		return
	_rect(ctx, r.grow(1), Palette.INK)
	_rect(ctx, r, l["shirt"])
	_rect(ctx, Rect2(r.end.x - 1, r.position.y, 1, r.size.y), l["shirt_dark"])
	_rect(ctx, Rect2(r.position.x, r.end.y - 1, r.size.x, 1), l["trim"])


static func _neck(ctx: Dictionary, r: Rect2, l: Dictionary) -> void:
	_rect(ctx, Rect2(r.position.x - 1, r.position.y, r.size.x + 2, r.size.y), Palette.INK)
	_rect(ctx, r, l["neck_color"])


static func _head(ctx: Dictionary, origin: Vector2, rows: Array, legend: Dictionary, width: int) -> void:
	var ci: CanvasItem = ctx["ci"]
	var flip: bool = ctx["flip"]
	var o := origin
	if flip:
		o.x = -origin.x - width
	PixelArt.sprite(ci, o, PackedStringArray(rows), legend, flip)


## 面向左時以 x=0 為軸鏡像（像素格對稱：x → -x - w）。
static func _rect(ctx: Dictionary, r: Rect2, color: Color) -> void:
	var ci: CanvasItem = ctx["ci"]
	if ctx["flip"]:
		r.position.x = -r.position.x - r.size.x
	ci.draw_rect(r, color)
