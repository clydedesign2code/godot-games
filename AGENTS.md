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
│   ├── 2d-avg/         ← 2D 像素探索解謎冒險（Animal Well 式，原 _Godot_2D_AVG）
│   ├── Driflow/        ← 2.5D 橫向探索冒險，3D 外觀（獨立私有 repo，本 repo 忽略）
│   ├── udemy-frogger/  ← Udemy 課程：Frogger 複製版（已完成）
│   └── udemy-metroid/  ← Udemy 課程：Metroid-like（起始包，待實作）
└── shared/           ← 預留跨遊戲共用資源
```

**並行主線（2026-11-22 起）**：`2d-avg` 與 `Driflow` 是兩個**不同的遊戲**，同時並行開發，不是二選一，也不是同一款的兩個版本。
- `games/2d-avg/`：2D 平面、類 *Animal Well* 的探索解謎冒險（本 repo 內）
- `games/Driflow/`：2.5D 橫向探索冒險，3D 外觀（2D 物理與碰撞，低模 3D 呈現；獨立私有 repo，規則見其 `AGENTS.md`）
- 每次任務先確認是哪一款；兩者的程式、素材、規則與決策日誌互不混用。

**原則**：每個 `games/<name>/` 都包含完整 `project.godot`，可被 Godot 編輯器直接開啟，路徑全部為 `res://` 相對路徑，互不干擾。

處理 `games/Driflow/` 時，先讀 `games/Driflow/AGENTS.md`，依其中的動作驗收場景執行回歸。

---

## 遊戲技術棧

| 目錄 | 引擎版本 | Addons | 主要語言 | 備注 |
|------|---------|--------|---------|------|
| `games/2d-avg/` | Godot 4.6 | Dialogic 2.0、Popochiu 2.1.1 | GDScript | 原創 2D 探索解謎（Animal Well 式），並行主線 |
| `games/Driflow/` | Godot 4.6.2 | — | GDScript | 原創 2.5D 橫向探索冒險（3D 外觀），獨立私有 repo，並行主線 |
| `games/udemy-frogger/` | Godot 4 | — | GDScript | Udemy 課程習作，已完成 |
| `games/udemy-metroid/` | Godot 4 | — | GDScript | Udemy 課程習作，起始包待實作 |

---

## 記憶寫入規範

- 新學到的 Godot 規則、GDScript 踩坑 → `.agents/skills/godot_expert/SKILL.md`
- Monorepo 基礎設施變更 → 本檔 `AGENTS.md`
- 跨工具通用規則 → `.agents/rules/core_directives.md`
- 禁止寫入 `~/.claude/projects/.../memory/`（非正式規則存放處）

---

## 推薦技能組合

- `stylized-diorama-art`（場景／角色美術指導：光色、形體、迭代自審；Claude Code 與 Codex 共用）
- `character-prop-sop`（人物／物品製作 SOP：參考、規格檔、遊戲姿勢自動量測、使用者閘門）
- `godot_expert`（Godot 4 架構、GDScript、像素渲染）
- `self_improving_agent`（自我進化、復盤）

---

## 📜 決策與進度日誌

### 2026-11-22 | 2d-avg 與 Driflow 並行開發
- **決策**：用戶明確：目前有兩款遊戲同時在做——2d-avg（2D 平面、類 *Animal Well*）與 Driflow（2.5D 橫向探索冒險、3D 外觀；用戶原稱「3D 偵探冒險」，依 Driflow 文件更正為此描述），兩者並行，以後不要搞混
- **取代**：下方 2026-11-18「開發焦點回到 2d-avg」與「開發主線改回 Driflow」兩條二選一的焦點決策；不再暫停任一款

### 2026-11-18 | 開發主線改回 Driflow
- **決策**：用戶指示「我們改成做 Driflow」；2d-avg 暫停（P2 灰盒成果未 commit，保留在工作區）
- **注意**：Driflow 是獨立私有 repo（`games/Driflow/`），規則見其 `AGENTS.md`；遊戲內容不提交回本 repo

### 2026-11-18 | 2d-avg P2 空間環路灰盒完成
- **決策**：用戶指示照 `EXPLORATION_SLICE.md` 做 P2 → 採用草案拓撲（無木板環路：鷹架→屋頂→院子→下跳鐵皮屋後側→內側開門→後巷；排水溝與懸崖留給 P3 木板）與佔位回望地標
- **啟動場景**：`ExplorationSlice_P2.tscn`；鏡頭邊界改由關卡設定
- **接續點**：P3 短木板「拿起、搬運、放下」，接到既有 `PlankSlot.set_deployed()` 與 `ShortcutDoor`

### 2026-11-18 | 開發焦點回到 2d-avg
- **決策**：用戶確認目前主要專注 `games/2d-avg/`；Driflow 與 udemy 專案暫不主動推進
- **接續點**：`EXPLORATION_SLICE.md` P2 空間環路（五區域灰盒）

### 2026-09-07 | 探索主體驗確立，Popochiu 降級
- **核心方向**：以 *A Short Hike* 的移動與選路、*Tunic* 的知識閘門、*Animal Well* 的緊密地圖與多用途道具為主要玩法參照；*Inside* 降為空間壓力與無台詞敘事參照
- **技術優先級**：自研 `Player` / `StateMachine` / 組件化環境物件是唯一的當前開發主線；Popochiu 2.1.1 保留為已驗證但暫緩的可選模組，addon 檔案保留但 editor plugin 與 runtime autoload 已停用
- **凍結範圍**：探索切片完成前，不新增 Popochiu 房間、角色、背包、對話或跨框架資料流；現有 `Room1` / `Character1` / `NPC1` / `TestDialog` / `Clue` 僅作技術驗證紀錄
- **下一里程碑**：依 `games/2d-avg/EXPLORATION_SLICE.md` 製作 10–15 分鐘「小鎮邊緣」灰盒，驗證移動、環路、捷徑、多用途短木板、非必要秘密與環境敘事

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
- **後續定位（2026-09-07 更新）**：`Room1` / `Character1` / `NPC1` / `TestDialog` / `Clue` 保留為技術驗證紀錄，不再替換或擴充為正式內容；先完成自研探索切片

### 2026-09-06 | 雙機制敘事重新定位
- **決策**：移除靈魂替換／輪替、前世身份與「他者時代」概念；兩套玩法都發生在同一條故事時間線
- **機制分工**：自研架構承載鍵盤移動與物理解謎的「環境行動場景」；Popochiu 承載點擊調查、人物對話與線索整理的「調查對話場景」
- **原則**：玩法切換取決於場景要玩家處理空間壓力還是資訊因果，不代表角色或年代發生替換
- **狀態**：其中「Popochiu 作為第二套正式場景系統」已被 2026-09-07 決策取代；同一時間線與排除靈魂設定仍有效

### 2026-05-13 | Monorepo 初始化 + 2D AVG 遷移
- **決策**：`godot-games` 採 monorepo，每個遊戲放 `games/<name>/`，廢棄 `_Godot_2D_AVG` 獨立 repo
- **遷移內容**：`src/`（23 GDScript 檔）、`assets/`、`addons/`（Dialogic 2.0）、`dialogic/`、`fonts/`、`resources/`、`artifacts/`、`_steam/`、`project.godot`
- **架構保留**：GameManager / SaveManager / AudioManager / CursorManager / InventoryManager + EventBus + Composition-based Components + 3-state Player FSM
- **不需要修改**：所有 `res://` 路徑自動成立，Dialogic UID 由 Godot 重建
- **待辦**：用 Godot 4 編輯器開啟 `games/2d-avg/project.godot` 驗證、歸檔原 `_Godot_2D_AVG` repo
