# 共用知識入口｜Codex、Claude Code 與其他協作 Agent

- 每次新任務先確認目標專案，再讀該專案的 `AGENTS.md`（如有）及 `docs/KNOWLEDGE_INDEX.md`（如有）；按任務讀索引指向的相關文件，不讀整個資料庫。新任務也要重新讀磁碟上的索引，避免長會話持有舊內容。
- 通用工具、可重複方法放 `shared/`；專案獨有的決策、手稿、實測、素材與未公開內容放該專案自己的 `docs/`。公開 repo 不能收錄私有專案內容。
- **每次新增或修改可重用技術文件，當回合更新對應索引**，列出主題、觸發時機、相對路徑、狀態與最新日期。用戶已批准的決策寫入現有決策來源；技術試驗／建議不等同採用。
- 專案未建索引時，建立簡短的 `docs/KNOWLEDGE_INDEX.md`，並從專案 `CLAUDE.md` 與 `AGENTS.md` 指向。若無適用文件，更新現有最相關入口，不另造重複文件。
- Notion 是給 Clyde 閱讀的整理與研究副本；需要 Agent 開工自動取得的規則和實測放本機 repo，不能只留在 Notion、聊天或暫存。
- 若另一 Agent 正在修改同一文件，先讀目前版本，採小範圍追加，不覆蓋他人改動。私人內容不可推進公開 repo；不自動 commit/push。

## 共用索引

| 工作主題／何時讀 | 文件 | 狀態 |
| --- | --- | --- |
| 3D 逐面上色、乾掃、毛筆、筆寬與噴濺 | [墨點庭院](painted-surfaces/README.md) · [實測與重拍](painted-surfaces/verification.md) | 選用模組，Godot 4.6.2，執行需同步私人子模組，2026-12-30 |
| 在探索機關裡比較拂灰和起輪筆勢 | [歸渡操作](painted-surfaces/study/README.md) · [同機位開關](painted-surfaces/docs/VISUAL_POLISH.md) | 已驗八種方位，待真人試玩，2026-12-30 |
| 自訂鏡位、沿路漸變、F1 編輯及跨遊戲更新 | [安裝、操作與範例](AREA_CAMERA.md) · [共用模組](addons/area_camera/) · [同步工具](sync_area_camera.py) | Godot 4.6.2 已在乾淨專案驗證，2026-12-23 |
| 遊戲需用八音輪選音、連奏或接收音高事件 | [接入與試用說明](NOTE_WHEEL.md) · [共用元件](addons/note_wheel/) | Godot 4.6.2 已驗證，2026-12-09 |
| 建立新 Godot 遊戲／原型、設定鍵盤與手把按鈕、加入玩法設定與存讀檔 | [新遊戲範本（內建選單）](templates/game-with-menu/project.godot) · [建立與擴充說明](GAME_MENU.md) · [共用元件](addons/game_menu/) | 所有遊戲與獨立原型，2026-12-05 |
| 3D 素材、Blender、圖生 3D、授權、角色骨架與動畫 | [3D 工具鏈](3d-asset-toolchain.md) | 現行工具選擇規則，依各專案實測 |
| 技能、實作前檢查、工作交接 | `.agents/rules/core_directives.md` 與 `.agents/skills/` | 現行共用規則 |
| 各 AI 的入口檔（誰會自動讀什麼） | Claude Code：`CLAUDE.md`；Codex：`AGENTS.md`；Gemini：`GEMINI.md`（Antigravity 也讀 `AGENTS.md` 與 `.agents/rules/`，但每個規則檔只自動載入前 12,000 字，所以 `GEMINI.md` 要它自己完整讀長檔）。根目錄及 Tobi、Driflow、Pixel Adventure 各有一份 | 2026-12-03 新增 |
| 視覺優化／對照圖 | 根目錄 AGENTS.md 的視覺優化全局規則及 visual-polish-sop | 現行 |
| 神怪、宗教、民俗題材（妖怪、都市傳說、禁忌、對付方法、會造成的傷害）；做這類角色、規則或謎題前讀 | [根目錄 AGENTS.md「外部參考：宗教、神怪與民俗（Notion）」](../AGENTS.md)，指向 Notion「跨文化宗教、神怪與民俗規則庫」 | 現行參考（2026-12-02 用戶指定）。前段是 Gemini 原始素材、未逐項查證；第九～十一節是 Claude Code 2026-12-02 的延伸，有來源。用前先查證；是點子來源，不代表已採用 |
