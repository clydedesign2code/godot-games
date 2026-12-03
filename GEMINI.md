# GEMINI.md — godot-games

> 給 Gemini（Antigravity、Gemini CLI）的入口，作用和 `CLAUDE.md` 一樣。2026-12-03 用戶要求加的（「Yes, add it」），內容由 Claude Code 寫。

## 每個新任務開工前

1. **用讀檔工具完整讀**下面的檔案，不要只靠自動載入。Antigravity 每個規則檔只自動載入前 12,000 字，而 `AGENTS.md`、`.agents/rules/core_directives.md` 都比這長，後面的規則和決策日誌會被截掉。
   - `shared/KNOWLEDGE_INDEX.md`：共用知識入口
   - `AGENTS.md`：本 monorepo 的規則、全局規則、決策日誌
   - `.agents/rules/core_directives.md`：最高行為準則
2. 確認這次是**哪一個遊戲**，再讀那個遊戲的 `AGENTS.md` 和 `docs/KNOWLEDGE_INDEX.md`。不同遊戲的程式、素材和決策不混用。
3. 依任務讀 `.agents/skills/<skill>/SKILL.md`（例如改外觀讀 `visual-polish-sop`）。

## 一定要遵守

- 私有遊戲（Tobi、Driflow、Pixel Adventure）各有自己的私有 repo。它們的內容不能寫進這個公開 repo。
- 改外觀一定要留改前／改後紀錄（全局規則，見 `AGENTS.md`）。
- 不自動 commit 或 push，用戶要求才做。
- Claude Code、Codex 可能同時在改同一個檔案：先讀目前版本，只做小範圍追加，不覆蓋別人的改動。
- 寫日誌時分清楚誰提的、誰決定的；自己加的點子要標明是 Agent 提的。
- 每個遊戲自己的規則以它的 `AGENTS.md` 為準（例如 Driflow 只有一個版本、在 main 上做）。
