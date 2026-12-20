# CLAUDE.md — godot-games

> Claude Code 專屬入口。跨 IDE 通用規則請見 `AGENTS.md`。

---

## Bootstrap Protocol

@shared/KNOWLEDGE_INDEX.md


每次對話開始時，靜默執行：

1. 讀取 `.agents/rules/core_directives.md`（最高行為準則）
2. 讀取 `AGENTS.md`（本 monorepo 規則）
3. 依任務類型按需載入 `.agents/skills/<skill_name>/SKILL.md`
4. 任何 3D 素材製作／圖生 3D／Blender 清理與匯入任務，先讀 `shared/3d-asset-toolchain.md`，再讀專案自己的規範。

**Single Source of Truth：** `.agents/` submodule > `AGENTS.md` > 本檔

---

## 核心行為準則

- 修改任何檔案前，先讀取確認現有結構
- 發現既有架構時主動詢問：「要擴充還是另建？」
- 絕對禁止未確認直接覆蓋
- 新確認的規則/決策 → 寫入 `AGENTS.md` 對應章節，靜默回報一句話

---

## 遊戲目錄索引

| 遊戲 | 路徑 | 技術棧 | 狀態 |
|------|------|--------|------|
| 2D AVG（2D 平面探索解謎，類 Animal Well）| `games/2d-avg/` | Godot 4 + Dialogic 2.0 | 並行開發中（P2 灰盒完成，接 P3）|
| Driflow（2.5D 橫向探索冒險，3D 外觀）| `games/Driflow/`（獨立私有 repo）| Godot 4.6.2 | 並行開發中，規則見其 `AGENTS.md` |
| Couch Town（多人小鎮機制原型，同屏雙人，暫定名）| `games/couch-town/` | Godot 4.6（Compatibility），320×180 像素 | 開場選單三種玩法：夜晚回合、一間一間（Crawl 式）、自由小鎮；殭屍／狼人、道士（桃木劍、五張符、宮廟補符）、醉拳師傅（咖啡廳喝酒，打退打倒但殺不死）、鎮民感染、憋氣、棺材與墓園、AI 朋友、頭上按鍵提示；待用戶試玩選主線，見其 `DESIGN.md` |
| Pixel Adventure（2D 劇情探索冒險，Popochiu 點擊式，暫名）| `games/rainy-platform/`（獨立私有 repo）| Godot 4.6.2 + Popochiu 2.1.1，320×180 像素 | 2026-11-30 新增；私有，進度與設計見其 `README.md` |
| Tobi 2D（音樂冒險 2D 原型「風丘試唱」，暫名）| `games/tobi-2d/`（獨立私有 repo）| Godot 4.6（Compatibility），960×540 | 2026-12-20 建 repo；試音場、柳岸回歌兩個入口，用共用的遊戲選單與八音輪；說明見其 `docs/KNOWLEDGE_INDEX.md` |

> 2d-avg 與 Driflow 是**不同的遊戲、同時並行**，不是二選一；每次任務先確認是哪一款，程式、素材與決策互不混用。Couch Town 是另一個獨立的機制原型，也不混用。Pixel Adventure 也是獨立專案；它和 2d-avg 都用 Popochiu，但不是同一款遊戲。Tobi 2D 和舊版 Tobi（`games/tobis-musical-adventure/`，私有）、`tobi-3d` 都是不同的專案，不混用。

---

## 推薦技能組合

| 任務 | Skill |
|------|-------|
| 場景／角色美術指導（光色、形體、迭代自審）| `stylized-diorama-art` |
| 人物／物品製作 SOP（參考、規格、量測、閘門）| `character-prop-sop` |
| 視覺優化（拆物件、排優先級、一次一個、風格一致；全專案共用）| `visual-polish-sop` |
| 謎題／探索路線設計與審查（依賴圖、死局、驗收）| `pdc-review` |
| 2.5D／橫向遊戲的鏡頭（INSIDE 式：鏡位表、跟隨快換鏡位慢、按路段演出、不硬切）| `side-view-camera` |
| 側視冒險主角的動作手感（INSIDE 式：一按就有反應但有重量、接觸與出力、情緒主題、呼吸層、太飄／太遲鈍怎麼查）| `inside-style-motion` |
| Godot 實戰踩坑筆記（我們專案實測過的問題與做法）| `godot_expert` |
| Godot 系統知識：存檔、輸入、鏡頭、聲音、素材匯入、開工前設計提問（外部收錄，先讀 `VENDOR.md`）| `vendor/godotprompter/*` |
| 自我進化 / 復盤 | `self_improving_agent` |
