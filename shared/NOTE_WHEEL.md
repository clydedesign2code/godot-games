# Godot 八音輪

八音輪是一個可嵌入場景的 Godot 4 控制項。滑鼠移動或手把右搖桿先選音，按住左鍵或 RT／R2 起唱，按住時可連續換音，放開就收音。搖桿回到中心會保留上一個音。已在 Godot 4.6.2 驗證。

## 第一次試用

1. 複製整個 [note_wheel 資料夾](addons/note_wheel/) 到遊戲的 `res://addons/note_wheel/`。
2. 在 Godot 開啟 `preview.tscn`，按 F6。把游標移到設定面板外，試著先選好第一個音，再按住左鍵唱。手把可以直接用右搖桿和右扳機。
3. 用面板調整半徑、滑鼠換音阻力、手把死區和換音阻力。「移動或縮放音輪」開啟時可以拖輪內移動、拉外圈縮放。關閉後繼續演奏。

## 接到自己的遊戲

在場景加一個 `CanvasLayer`，將 `note_wheel.tscn` 拖進去成為子節點。音輪會畫在螢幕上，預設提供簡單的試聽音色。使用自己的聲音時，在 Inspector 關掉 **Play Tone**。元件不需要 AutoLoad 或額外的 Input Map 設定。

音輪從正下方的 Do 起，依序往左下、左、左上、上、右上、右、右下排列。八個音的 MIDI 編號依序為 60、62、64、65、67、69、71、72。沿用同一組操作時，每個遊戲只要接收自己需要的訊號。

| 訊號 | 用途 |
| --- | --- |
| `selection_changed(midi)` | 選到新音時更新角色頭上的音名，沒有按住發聲鍵也能預選。 |
| `note_started(midi)` | 玩家開始發聲，這個值就是已經選好的第一個音。 |
| `note_changed(midi)` | 同一句裡換音。樂器可以連奏，機關可以記錄旋律。 |
| `note_released()` | 一句結束，適合讓角色回唱或結算機關。 |

例如，選音時更新標籤，起唱和換音時把音高送給關卡。將下例掛在有 HUD 和音名標籤的場景上。

```gdscript
extends Node

signal pitch_played(midi: int)

@onready var wheel = $HUD/NoteWheel
@onready var label: Label = $HUD/NoteName

func _ready() -> void:
    label.text = wheel.NAMES[wheel.selected]
    wheel.selection_changed.connect(func(_midi): label.text = wheel.NAMES[wheel.selected])
    wheel.note_started.connect(pitch_played.emit)
    wheel.note_changed.connect(pitch_played.emit)
```

## 設定與自訂輸入

- 在任何設定頁的 `VBoxContainer` 呼叫 `wheel.add_wheel_controls(body)` 和 `wheel.add_pad_controls(body)`，即可嵌入同一組調整項目。呼叫 `wheel.set_editing(true)` 進入拖動模式，完成時傳入 `false`。
- 設定存在該遊戲自己的 `user://eight_note_wheel.cfg`。同一遊戲裡若有多組音輪，可在 Inspector 指定不同的 **Settings Path**。留空只套用到當次執行。
- 遊戲有自己的改鍵、多玩家輸入或滑鼠捕捉時，關掉 **Automatic Input**，由遊戲把滑鼠相對位移傳給 `mouse_move(delta)`、右搖桿雙軸向量傳給 `pad_aim(axes)`、發聲鍵狀態傳給 `set_held(pressed)`。進入攔截操作的介面時可呼叫 `cancel()` 結束當前樂句。
