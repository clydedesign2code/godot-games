# Godot 區域鏡位模組

在場景中調構圖，存下位置和作用範圍。角色靠近時逐漸套用鏡位，離開後回到該處的基本構圖。適用 Godot 4.6 的橫向遊戲或有路線進度的場景。共用程式不讀取任何遊戲的地圖、玩家、事件或素材。

## 安裝與後續更新

[共用來源](addons/area_camera/) 集中維護，遊戲各帶一份可獨立運作的副本。在本倉庫根目錄執行以下指令，路徑指向含有 `project.godot` 的那一層。

```sh
python3 shared/sync_area_camera.py "/path/to/game" --check
python3 shared/sync_area_camera.py "/path/to/game"
```

第一行只報告差異。回傳 0 表示一致，1 表示有檔案待同步，2 表示遇到衝突或路徑錯誤。第二行只安裝或更新模組腳本及 `addons/area_camera/.area_camera_sync.json`。把這份清單跟腳本一起保留在遊戲倉庫，Godot 產生的 UID 留在該遊戲。工具會保留其他檔案、舊版獨有的檔案與各遊戲的鏡位資料。若本機改過同一份腳本，會在寫入前停下。

以後優先在共用來源改通用邏輯，逐款跑檢查、同步、驗收。遊戲專屬的座標轉換、拍攝目標、遮擋處理和劇情權重留在遊戲。使用中的專案不會被背景程序自動更新。

## 接入

1. [AreaCamera](addons/area_camera/area_camera.gd) 負責載入、混合、未存預覽及可選的 3D 旋轉。[資料層](addons/area_camera/shot_library.gd) 只處理路線區間與 JSON。
2. [編輯器](addons/area_camera/shot_editor.gd) 是 VBoxContainer。放進自己的 CanvasLayer 和 ScrollContainer，由遊戲決定開關鍵與版面。設定欄位依序是參數鍵、標題、下限、上限、步進與單位。基本值回呼必須包含每個參數鍵。
3. 使用同一套世界座標或沿路距離。傳給 `sample` 的橫向位置和存檔的 `x` 須一致，不能使用會隨鏡頭移動的區域內座標。獨立房間可各用一個檔案。本版按一維區間觸發，`z` 和 `yaw` 只供「前往」還原站位和面向。2D 可借用 `z` 記錄角色的 y 值。
4. 以 `typing_changed` 暫停角色的鍵盤輪詢。關閉面板時呼叫 `cancel()` 清除未存預覽。遊戲控制器負責檢查「前往」位置能否站立並重置追蹤器。請勿讓鏡位和遊戲原有鏡頭同時改寫相機。

以下 3D 範例可掛在普通 Node，指定角色、相機及畫面上已定位的捲動容器。宿主在自己的移動邏輯處理 `typing`。以自己的基本鏡位取代範例數值。

```gdscript
extends Node
const Area = preload("res://addons/area_camera/area_camera.gd")
const Editor = preload("res://addons/area_camera/shot_editor.gd")
const FIELDS = [["yaw_deg", "左右轉", -45., 45., .5, "°"],
                ["pitch_deg", "俯仰角", -8., 30., .5, "°"]]
@export var actor: Node3D
@export var camera: Camera3D
@export var container: ScrollContainer
var model := Area.new()
var editor := Editor.new()
var snap := true
var typing := false

func _ready():
    model.setup("user://route_a.json", FIELDS)
    container.add_child(editor)
    editor.setup(model, FIELDS, here, defaults, visit)
    editor.typing_changed.connect(func(on): typing = on)

func defaults() -> Dictionary:
    return {"yaw_deg": 0., "pitch_deg": 0.}

func here() -> Dictionary:
    return {"x": actor.global_position.x, "z": actor.global_position.z,
            "yaw": actor.global_rotation.y}

func visit(shot: Dictionary) -> bool:
    actor.global_position = Vector3(shot.x, actor.global_position.y, shot.z)
    actor.global_rotation.y = shot.yaw
    snap = true
    return true

func _process(dt):
    var shot = model.sample(actor.global_position.x, defaults())
    model.rotate_to(Vector2(shot.yaw_deg, shot.pitch_deg), dt, snap)
    camera.global_transform = model.orbit(actor.global_position + Vector3.UP, 10.)
    snap = false
```

對 Camera2D 可把欄位改成 `zoom` 等數值，從 `sample` 取得目標給現有相機平滑追蹤，省略旋轉和 orbit。跨度單位可由 `editor.setup` 的末三個參數指定，例如 `"px", 160., 80.`。取角度時使用有限的角度區間，避免跨越 ±180°。

## 存檔與取景規則

- `setup(path, fields)`、`reload()`、`library.put(shot, index)`、`library.remove(index)` 回傳 Godot Error。開發時可用可寫的 `res://`，正式版應使用 `user://` 儲存可修改的資料。隨遊戲打包的 JSON 需包含在匯出設定內，封裝後唯讀。
- 核心範圍是 `[x-left, x+right]`，兩側各向外延伸 `fade`，用 smoothstep 混合。重疊的欄位依清單順序疊入，後列優先。未存的手動預覽最後套用。儲存時記錄當下完整構圖，包含未移動的滑桿，排除宿主之後加入的劇情效果。
- 同時開多個視窗時，磁碟資料已變更會拒絕覆寫。確認後重新讀取，再做調整。檔案內容無效時請先保留並檢查原檔。若寫入期間程序異常中止，確認所有寫入者都已退出後再檢查旁邊的 `.writing` 目錄。

## 獨立驗收

在只含 `project.godot` 的新專案安裝模組即可跑測試。Godot 4.6.2 已通過資料層 32 項及獨立編輯與播放 7 項。

```sh
godot --headless --path . --script res://addons/area_camera/tests/library_test.gd
godot --headless --path . --script res://addons/area_camera/tests/standalone_test.gd
```
