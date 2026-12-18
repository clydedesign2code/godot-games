# AGENTS.md — godot-games

## Bootstrap Protocol
每次對話開始時，靜默執行以下步驟：

1. 讀取 `.agents/rules/core_directives.md`（最高行為準則）
2. 依任務類型按需載入 `.agents/skills/{skill_name}/SKILL.md`
3. 載入完成後再開始回應用戶

**Single Source of Truth：** GitHub `.agents` submodule  
**Notion 定位：** 僅供人類閱讀，不是規則來源

---

## Monorepo 結構

```
godot-games/
├── .agents/          ← ai-agent-skills submodule（跨工具共用規則）
├── games/            ← 各遊戲獨立子目錄，每個子目錄都是完整 Godot 專案
│   ├── 2d-avg/         ← 2D 像素解謎冒險（原 _Godot_2D_AVG）
│   ├── udemy-frogger/  ← Udemy 課程：Frogger 複製版（已完成）
│   ├── udemy-metroid/  ← Udemy 課程：Metroid-like（起始包，待實作）
│   └── guitar-intervals/ ← 吉他指板相對音程學習（查閱／雙音／三和弦原型）
└── shared/           ← 預留跨遊戲共用資源
```

**原則**：每個 `games/<name>/` 都包含完整 `project.godot`，可被 Godot 編輯器直接開啟，路徑全部為 `res://` 相對路徑，互不干擾。

---

## 遊戲技術棧

| 目錄 | 引擎版本 | Addons | 主要語言 | 備注 |
|------|---------|--------|---------|------|
| `games/2d-avg/` | Godot 4.6 | Dialogic 2.0、Popochiu 2.1.1 | GDScript | 原創冒險遊戲 |
| `games/udemy-frogger/` | Godot 4 | — | GDScript | Udemy 課程習作，已完成 |
| `games/udemy-metroid/` | Godot 4 | — | GDScript | Udemy 課程習作，起始包待實作 |
| `games/guitar-intervals/` | Godot 4.6 | — | GDScript | 獨立音程學習工具，附 Noto Sans TC／Roboto Mono（OFL） |

---

## 記憶寫入規範

- 新學到的 Godot 規則、GDScript 踩坑 → `.agents/skills/godot_expert/SKILL.md`
- Monorepo 基礎設施變更 → 本檔 `AGENTS.md`
- 跨工具通用規則 → `.agents/rules/core_directives.md`
- 禁止寫入 `~/.claude/projects/.../memory/`（非正式規則存放處）

---

## 推薦技能組合

- `godot_expert`（Godot 4 架構、GDScript、像素渲染）
- `self_improving_agent`（自我進化、復盤）

---

## 📜 決策與進度日誌

### 2026-11-05 | 吉他指板相對音程原型
- **範圍**：使用者選擇先實作可操作原型；另建 `games/guitar-intervals/`，以自身 `project.godot` 執行，不與其他遊戲共用資源
- **已實作**：標準調弦 0–15 品、任意根音、12 種相對音級查閱、雙音找音、大／小／減／增三和弦補音、範圍限制、位移提示、揭答與當次統計
- **作答回饋（同日追加）**：完整答對後顯示綠色「答對了！」，約 1.6 秒後自動換題；可手動立即切題。錯答、三和弦尚未選滿與揭答不自動切題；更換模式／設定／題目時取消舊計時
- **選擇介面（同日追加）**：以平鋪按鈕取代音程／和弦下拉選單；根音欄顯示實際音名／八度與弦品，雙擊指板或按「在指板選根音」指定位置。查閱／雙音／三和弦皆可選根音；雙擊不增加作答或錯答次數。選根音模式顯示全板音名並暫停自動換題；取消保留原題，重按目前已選音程不清除進度
- **視覺設計（同日追加）**：依使用者指定參考 Teenage Engineering OP–1 field／EP–133，採 FR–12 奶灰機身、深色指板顯示區、等寬標示與獨立鍵帽；橘色根音／主操作、藍色目標音、綠色五度，音程按大小成對排列。共用視覺與鍵帽位於 `src/ui/`，Roboto Mono 隨附 OFL；較窄桌面視窗會上下排列，尚未驗證 iPad 實機。`artifacts/.gdignore` 排除驗證產物匯入
- **口說讀譜（同日追加）**：新增第四模式，亮單一圓點，接受 A–G 與固定唱名（C＝Do、B＝Si／Ti），含升降／等音；不考歌唱音準。Godot `src/voice/` 負責出題、信心／候選判斷及請求隔離；macOS Swift／Speech／AVAudioEngine 元件由 `tools/build_voice_macos.sh` 建立，首次按下才請求權限，強制裝置端辨識。低信心／權限／模型錯誤不計錯，答對 1.6 秒後切題；提供輸入答案。原生 App 協定與 UI 可自動測試，但真人辨識仍需授權後驗證；iOS 原生橋接尚未實作
- **判題決策**：第一版採八度等價的相對音級，明示包含低於根音的音；三和弦分三條弦，非空弦跨度最多 4 品；指定方向／八度題型留待後續
- **聲音（同日追加）**：單音點選試聽，圓圈內直接顯示音名／八度，下方顯示弦品位置；根音／雙音／三和弦同時播放並列出各音名、部分和弦雙音預聽、音量／靜音與發聲位置白圈。音名在播放結束後保留供對照，切題清除；平時單擊試聽，雙擊設定根音；合奏依實際選定位置發聲，不折回同八度
- **技術與依賴**：Godot 4.6.2、GDScript、Control 自繪指板、隨附 Noto Sans TC（SIL OFL）、AudioStreamWAV／AudioStreamPlayer 離線合成撥弦參考音；技能使用 `godot_expert`，CLI 驗證純音樂模型、真實 viewport 點擊、音訊頻譜、AudioEffectCapture 匯流排輸出與 OpenGL 畫面
- **複用入口**：開啟 `games/guitar-intervals/project.godot` 按 F5；功能規則、測試指令與後續方向見該目錄 `README.md`
- **未實作／待驗證**：真實吉他取樣、真人口說辨識準確度驗證、iOS 語音橋接、其他調弦／左手模式、進度存檔及平台匯出
- **優先順序（2026-12-17，使用者表示）**：測驗（「練習」下的雙音、和弦補音、指板讀譜、教學連結）是最不重要的部分。查閱中「查和弦」用得比「查音程」多
- **查和弦版面（2026-12-17）**：使用者同意調整查和弦在電腦與 iPad 的版面；項目與細節由 Claude 提出。查和弦顯示指法時指板只畫一排：放不下 15 品就只畫指法附近的品，上方加整條琴頸總覽（`src/fretboard/neck_overview.gd`）可點選換位置；圓點與標示隨指板高度放大；測驗用的「遮住位置」「用這個練習」移到顯示區下方的「自我練習」列。作答中與遮住時維持整條琴頸。取捨：直立 iPad 上遠處的品要先點總覽才能試聽（`c66d4f9` 原本可直接點），待使用者確認。改前改後圖與紀錄在 `games/guitar-intervals/docs/VISUAL_POLISH.md`、`docs/visual_polish/`，過程見 `docs/devlogs/2026-12-17-chord-lookup-layout.md`。尚未重新發布網頁版
- **使用者回覆（2026-12-17）**：直立 iPad 的單排指板「保留新的」。使用者另表示「其實我也很不喜歡這個琴頭」，未指定替代樣式；Claude 判斷改成對齊的弦號＋空弦音名欄（移除 `_draw_headstock()`），所有模式共用。使用者 2026-12-18 看過改前改後圖後回覆「Keep plain column」，確定保留弦名欄，不再畫琴頭。紀錄與對照圖見 `games/guitar-intervals/docs/VISUAL_POLISH.md`
- **網頁版發布（2026-12-18）**：使用者回覆「Publish it」後，把新版面發布到 GitHub Pages（`gh-pages` 的 `0e5846d`，版本 `5ea085c5572e6c1b`）。發布前在本機瀏覽器測試時發現 Web 匯出漏了 `neck_overview.gd`，遊戲載不起來：Web 預設的 `export_files` 是手動清單，匯出不追 GDScript 的 `preload`。Claude 把檔案補進 `export_presets.cfg`，並讓 `tools/build_web.sh` 先比對 `src/` 與清單（漏列就停止）。規則：在 `src/` 新增腳本或場景時要同時更新這份清單；發布前先在瀏覽器開一次匯出的版本。

### 2026-07-10 | Popochiu 2.1.1 安裝（`games/2d-avg/`）
- **狀態**：addon 已安裝並在 `project.godot` 啟用（`res://addons/popochiu/plugin.cfg` 等 3 個 plugin.cfg）
- **決策**：Popochiu 本身內建 Room / Character / Inventory / Dialog 系統，與既有自建架構（GameManager / InventoryManager / EventBus + Dialogic 2.0）存在功能重疊；用戶明確選擇「先不整合，僅安裝待評估」——本次僅完成 addon 安裝與啟用，架構整合方向尚未決定，下次動工前需重新與用戶確認方向

### 2026-06-10 | Udemy 課程專案整合
- **來源**：`_GodotProjects-udemy/`（外部 repo）→ monorepo
- **udemy-frogger**：完整可執行的 Frogger 遊戲，含 scenes/、audio/、fonts/、graphics/
- **udemy-metroid**：Udemy 起始包（assets + project.godot），Metroid-like 遊戲待實作
- **原則**：課程習作與原創遊戲平行存放，不共用資源，res:// 路徑各自獨立

### 2026-07-20 | Popochiu 最小骨架重建
- **背景**：`547d620` 安裝 Popochiu v2.1.1 後，開啟編輯器觸發首次設定精靈，自動生成完整 demo（Clyde 角色、BedRoom/Kitchen/GuestRoom 三房、SimpleClickHighRes GUI），與 `DESIGN.md` 定位（Popochiu 僅供點擊式調查對話場景使用）不符
- **決策**：清空 demo 素材（`game/characters`、`game/gui`、`game/rooms`），還原 `c.gd`/`r.gd`/`popochiu_data.cfg`，`project.godot` 僅移除 demo 的 `run/main_scene`，保留 godot_mcp autoloads 與 1920x1080 `canvas_items` 顯示設定（與 demo 無關的既有變更）
- **完成**：已透過 Popochiu dock 建立最小骨架 `Room1`（`game/rooms/room_1/`）+ `Character1`（`game/characters/character_1/`），GUI 樣板（`game/gui/`，SimpleClickHighRes）為必要框架本體一併生成，非 demo 內容
- **驗證通過**：房間導航（點擊走動）、Hotspot 觸發對話樹（`TestDialog`）、inventory item 線索追蹤（`Clue`，`I.Clue.add()`）三條技術流程都已跑通。過程中踩到三個坑，已寫進 `.agents/skills/godot_expert/SKILL.md` 的已知陷阱：Popochiu 缺少 Input Map 動作導致點擊無反應、房間裡手動塞角色會變不可互動的幽靈副本、`project.godot` 的 `run/main_scene` 文字編輯不可靠
- **待辦**：目前 `Room1`/`Character1`/`TestDialog`/`Clue` 都是技術驗證用的占位命名，尚未清理成正式內容。依 `DESIGN.md` 的雙機制場景語言，下一步要決定第一個正式調查對話場景與角色，再把這些占位物件替換或擴充為實際內容

### 2026-09-06 | 雙機制敘事重新定位
- **決策**：移除靈魂替換／輪替、前世身份與「他者時代」概念；兩套玩法都發生在同一條故事時間線
- **機制分工**：自研架構承載鍵盤移動與物理解謎的「環境行動場景」；Popochiu 承載點擊調查、人物對話與線索整理的「調查對話場景」
- **原則**：玩法切換取決於場景要玩家處理空間壓力還是資訊因果，不代表角色或年代發生替換

### 2026-05-13 | Monorepo 初始化 + 2D AVG 遷移
- **決策**：`godot-games` 採 monorepo，每個遊戲放 `games/<name>/`，廢棄 `_Godot_2D_AVG` 獨立 repo
- **遷移內容**：`src/`（23 GDScript 檔）、`assets/`、`addons/`（Dialogic 2.0）、`dialogic/`、`fonts/`、`resources/`、`artifacts/`、`_steam/`、`project.godot`
- **架構保留**：GameManager / SaveManager / AudioManager / CursorManager / InventoryManager + EventBus + Composition-based Components + 3-state Player FSM
- **不需要修改**：所有 `res://` 路徑自動成立，Dialogic UID 由 Godot 重建
- **待辦**：用 Godot 4 編輯器開啟 `games/2d-avg/project.godot` 驗證、歸檔原 `_Godot_2D_AVG` repo
