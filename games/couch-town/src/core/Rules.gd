class_name Rules
extends RefCounted

## 每種玩法的規則都寫在這一張表：一條規則一列，一種玩法一欄。
## 之前規則散在各處（Player 的靜態變數、各模式自己去關掉別人的開關、離開時再各自還原），
## 結果夜晚回合漏關了自由小鎮的「按變身鍵換型態」，用戶一按錯就全鎮淪陷。
## 現在：
##   - 新增一條規則＝在 TABLE 加一列、每一種玩法都填一格，再加一個同名的 static var。
##   - 關卡（StreetCafe）進場時呼叫 Rules.use(mode)，整張表一次套用；沒有任何地方需要「記得還原」。
##   - 程式讀 Rules.<規則名>；測試要暫時改規則就直接改那個變數，下一個關卡進場時會重設。

enum Mode { FREE_TOWN, NIGHT, ROOMS }

const TABLE := {
	#                           自由小鎮  夜晚回合  一間一間
	## 真人玩家能不能按住變身鍵自己換型態（人 → 殭屍 → 狼人 → 人）。
	"change_key":              [true,    false,    false],
	## 殭屍碰到真人玩家會不會感染（不會＝只是彈開、嚇住）。AI 控制的人一律會被感染。
	"players_get_infected":    [false,   true,     false],
	## AI 朋友會不會自己偷偷變成怪物、過一陣子回家變回人。
	"friend_secret_change":    [true,    false,    false],
	## 能不能在宮廟香爐上香（變道士／變回人）。
	"incense":                 [true,    true,     false],
	## 真人控制的殭屍被砍倒後，幾秒後自己在家門口變回人（一間一間由模式自己把殭屍玩家放回房間裡）。
	"players_wake_at_home":    [true,    true,     false],
	## 桃木劍砍到狼人：一劍打回殭屍原形（一間一間的狼人是殭屍借怨氣變的）。
	"sword_breaks_wolf":       [false,   false,    true],
	## 埋進墓園的殭屍過一陣子從墳裡出來，變回正常人（用戶 2026-12-01：收殭屍、埋起來，鎮上的人就慢慢回來）。
	"buried_rise":             [true,    true,     false],
	## 能不能在教堂拿起十字架當驅魔人（狼人只出現在自由小鎮，所以先只開這裡）。
	"church":                  [true,    false,    false],
}

static var mode: Mode = Mode.FREE_TOWN
static var change_key := true
static var players_get_infected := false
static var friend_secret_change := true
static var incense := true
static var players_wake_at_home := true
static var sword_breaks_wolf := false
static var buried_rise := true
static var church := true


## 套用一種玩法的整組規則。
static func use(m: Mode) -> void:
	mode = m
	change_key = TABLE["change_key"][m]
	players_get_infected = TABLE["players_get_infected"][m]
	friend_secret_change = TABLE["friend_secret_change"][m]
	incense = TABLE["incense"][m]
	players_wake_at_home = TABLE["players_wake_at_home"][m]
	sword_breaks_wolf = TABLE["sword_breaks_wolf"][m]
	buried_rise = TABLE["buried_rise"][m]
	church = TABLE["church"][m]
