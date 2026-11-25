class_name Palette
extends RefCounted

## Couch Town 的唯一調色盤（原創）。每種材質一組明暗階：DARK → 本色 → LIGHT → HL（高光）。
## 光線設定：白天，太陽在左前上方；暗面與投影偏冷紫，亮面偏暖。
## 大面積用低彩度，小面積（遮雨棚、花、信箱、玩家上衣）才用高彩度。

# 輪廓與投影
const INK := Color("2b2538")
const INK_SOFT := Color("4a4058")
const SHADOW := Color(0.22, 0.18, 0.42, 0.30)    # 地面投影（半透明，疊在任何地面上都會變冷變暗）
const SHADOW_DEEP := Color(0.22, 0.18, 0.42, 0.45)
const SHADOW_SOFT := Color(0.22, 0.18, 0.42, 0.20)   # 大建築的地面投影

# 草地
const GRASS_DARK := Color("4f7a52")
const GRASS := Color("6f9a5e")
const GRASS_LIGHT := Color("8fb56c")
const GRASS_HL := Color("b5cf7f")

# 灌木與樹冠
const LEAF_DARK := Color("3c6248")
const LEAF := Color("568457")
const LEAF_LIGHT := Color("7aa862")
const LEAF_HL := Color("a4c672")

# 人行道（暖灰石）
const STONE_DARK := Color("a2968a")
const STONE := Color("c2b6a5")
const STONE_LIGHT := Color("d6ccba")
const STONE_HL := Color("e8e0cf")

# 馬路（灰藍）
const ROAD_DARK := Color("545870")
const ROAD := Color("666b82")
const ROAD_LIGHT := Color("7a7f96")
const ROAD_LINE := Color("efe3c0")

# 牆：杏色、鼠尾草、奶油（咖啡廳）
const APRICOT := Color("eac6a2")
const APRICOT_DARK := Color("cfa27f")
const SAGE := Color("bccba5")
const SAGE_DARK := Color("98ab84")
const CREAM := Color("f6ecd6")
const CREAM_DARK := Color("dccaa8")

# 屋頂：赤陶、石板藍、深青（咖啡廳）
const TERRACOTTA_DARK := Color("934536")
const TERRACOTTA := Color("c0614a")
const TERRACOTTA_LIGHT := Color("d98266")
const SLATE_DARK := Color("4a5a7a")
const SLATE := Color("5f7396")
const SLATE_LIGHT := Color("7a8fb0")
const TEAL_DARK := Color("2f5458")
const TEAL := Color("3f6e73")
const TEAL_LIGHT := Color("5a8e8f")

# 木頭：蜂蜜色地板、深木
const HONEY_DARK := Color("c08a54")
const HONEY := Color("d6a46a")
const HONEY_LIGHT := Color("e6bb82")
const WOOD_DARK := Color("6b4330")
const WOOD := Color("8a5a3e")
const WOOD_LIGHT := Color("a8724f")

# 玻璃
const GLASS_DARK := Color("6f9fbd")
const GLASS := Color("a9d3e6")
const GLASS_HL := Color("e6f4fa")

# 點綴
const CORAL := Color("ee7b6b")
const CORAL_DARK := Color("c95a4f")
const MUSTARD := Color("e9b94a")
const MUSTARD_DARK := Color("c4923a")
const PAPER := Color("fbf5e6")
const INDIGO := Color("44508a")
const INDIGO_DARK := Color("333c6a")
const WARM_LIGHT := Color(1.0, 0.86, 0.55, 0.22)  # 室內燈光暈（半透明）
const SUN_PATCH := Color(1.0, 0.95, 0.78, 0.28)   # 窗戶照進來的光斑

# 宮廟：朱紅、琉璃瓦、銅、翠綠
const VERMILION_DARK := Color("8f2a22")
const VERMILION := Color("c9402f")
const VERMILION_LIGHT := Color("e0634a")
const TILE_DARK := Color("b8692a")
const TILE := Color("e8963a")
const TILE_LIGHT := Color("f5bf5c")
const JADE_DARK := Color("2a6e58")
const JADE := Color("3f9e7e")
const BRONZE_DARK := Color("6e5028")
const BRONZE := Color("a0783a")
const LANTERN := Color("d8443a")

# 變身：殭屍皮膚、狼毛
const SICK := Color("a9c08a")        # 被咬後異變中的臉色（比殭屍更青，比較看得出來）
const SICK_SHADE := Color("85a06c")
const JS_SKIN := Color("c5d0b0")
const JS_SKIN_SHADE := Color("9daf8e")
const FUR_DARK := Color("5f5452")
const FUR := Color("8c7f78")
const FUR_LIGHT := Color("cdbdab")

# 角色共用
const SKIN := Color("f7d4b4")
const SKIN_SHADE := Color("e2ad8c")
const BLUSH := Color("ee9a8a")
const PANTS := Color("4b5170")
const PANTS_DARK := Color("3a3f5a")
const SHOES := Color("6b4330")

# 玩家色（每位玩家：上衣、上衣暗面、頭髮、頭髮暗面）
const P1 := Color("f08a4b")
const P1_DARK := Color("c8643a")
const P1_HAIR := Color("7a4632")
const P1_HAIR_DARK := Color("54301f")
const P2 := Color("3fb2a5")
const P2_DARK := Color("2d857e")
const P2_HAIR := Color("344068")
const P2_HAIR_DARK := Color("252d4c")


# 其他膚色（鎮民用）
const SKIN_TAN := Color("e8b98c")
const SKIN_TAN_SHADE := Color("c9966d")
const SKIN_DEEP := Color("c98e62")
const SKIN_DEEP_SHADE := Color("a8704b")


## [上衣, 上衣暗面, 頭髮, 頭髮暗面]。1、2 是玩家；3 以後是鎮民。
static func player_colors(index: int) -> Array[Color]:
	match index:
		2:
			return [P2, P2_DARK, P2_HAIR, P2_HAIR_DARK]
		3:
			return [CORAL, CORAL_DARK, INK_SOFT, INK]
		4:
			return [INDIGO, INDIGO_DARK, MUSTARD_DARK, WOOD]
		5:
			return [JADE, JADE_DARK, WOOD, WOOD_DARK]
	return [P1, P1_DARK, P1_HAIR, P1_HAIR_DARK]


## [皮膚, 皮膚暗面]
static func skin_colors(index: int) -> Array[Color]:
	match index:
		4:
			return [SKIN_TAN, SKIN_TAN_SHADE]
		5:
			return [SKIN_DEEP, SKIN_DEEP_SHADE]
	return [SKIN, SKIN_SHADE]
