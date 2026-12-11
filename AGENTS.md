# AGENTS.md — godot-games

## Bootstrap Protocol
**開工與沉澱（2026-12-02，Clyde 指定）**：每次任務先讀 [共用知識入口](shared/KNOWLEDGE_INDEX.md) 與目標專案自己的 `docs/KNOWLEDGE_INDEX.md`，按需讀相關文件；每次新增／修改可重用文件，同回合更新索引。Notion 不是唯一來源。

每次對話開始時，靜默執行以下步驟：

1. 讀取 `.agents/rules/core_directives.md`（最高行為準則）
2. 依任務類型按需載入 `.agents/skills/{skill_name}/SKILL.md`
3. 載入完成後再開始回應用戶

**Single Source of Truth：** GitHub `.agents` submodule  
**Notion 定位：** 僅供人類閱讀，不是規則來源

---

## 全局規則：所有遊戲都有系統選單

依 [遊戲系統選單通則](shared/GAME_MENU.md)，每個遊戲及獨立原型從第一次交付試玩起，都要能在遊戲中叫出選單。繼續／重試、存讀進度、聲音、按鍵配置、離開是基本分類，依專案需要增減；既有遊戲在下次交付試玩時對照補齊。

## Monorepo 結構

```
godot-games/
├── .agents/          ← ai-agent-skills submodule（跨工具共用規則）
├── games/            ← 各遊戲獨立子目錄，每個子目錄都是完整 Godot 專案
│   ├── 2d-avg/         ← 2D 像素探索解謎冒險（Animal Well 式，原 _Godot_2D_AVG）
│   ├── couch-town/     ← 多人小鎮機制原型（同屏雙人、像素風，暫定名）
│   ├── last-train-testimony/ ← 末班車證詞：車廂推理戰棋灰盒（暫名，2026-12-11）
│   ├── Driflow/        ← 2.5D 橫向探索冒險，3D 外觀（獨立私有 repo，本 repo 忽略）
│   ├── pixel-adventure/ ← 2D 劇情探索冒險，Popochiu 點擊式（暫名；獨立私有 repo，本 repo 忽略）
│   ├── udemy-frogger/  ← Udemy 課程：Frogger 複製版（已完成）
│   └── udemy-metroid/  ← Udemy 課程：Metroid-like（起始包，待實作）
└── shared/           ← 預留跨遊戲共用資源
```

**並行主線（2026-11-22 起）**：`2d-avg` 與 `Driflow` 是兩個**不同的遊戲**，同時並行開發，不是二選一，也不是同一款的兩個版本。
- `games/2d-avg/`：2D 平面、類 *Animal Well* 的探索解謎冒險（本 repo 內）
- `games/Driflow/`：2.5D 橫向探索冒險，3D 外觀（2D 物理與碰撞，低模 3D 呈現；獨立私有 repo，規則見其 `AGENTS.md`）
- 每次任務先確認是哪一款；兩者的程式、素材、規則與決策日誌互不混用。

**資源優先級（2026-11-26，用戶指定）**：多個 session 共用同一個 Pro 方案額度。優先順序：**Driflow ＞ Tobi（`tobis-musical-adventure`）＞ 友愛鎮（`couch-town`）**。
- Driflow：照常進行，不設上限。
- Tobi：開始較大的工作前用 `get_usage` 看 5 小時額度；用到 85% 以上就停下來，告訴用戶等額度重置。
- 友愛鎮：改用 Opus、medium effort；5 小時額度用到 70% 以上就停下來等。
- 閒置的 session 不耗額度；同時跑的 session 越多，5 小時額度消耗越快。2d-avg 本次未排入。

**原則**：每個 `games/<name>/` 都包含完整 `project.godot`，可被 Godot 編輯器直接開啟，路徑全部為 `res://` 相對路徑，互不干擾。

處理 `games/Driflow/` 時，先讀 `games/Driflow/AGENTS.md`，依其中的動作驗收場景執行回歸。

處理 `games/tobis-musical-adventure/` 時，先讀 `games/tobis-musical-adventure/AGENTS.md`；該專案為私有，設計內容不寫進本 repo 的任何已追蹤檔案。

處理 `games/couch-town/` 時，先讀 `games/couch-town/DESIGN.md`（像素規格、操作、切片範圍、未決定事項）。它是獨立的新專案，不是 Driflow 也不是 2d-avg；擴大範圍前先問用戶。

處理 `games/last-train-testimony/` 時，先讀 `games/last-train-testimony/DESIGN.md`。它是獨立灰盒（2026-12-11 用戶同意建立），只驗證核心循環（隧道黑暗＋「它」的規則移動＋用卡牌試探）；跨局知識鎖、美術、音效與劇情都還沒做，擴大範圍前先問用戶。它和 pixel-adventure 的雨夜月台是不同專案，世界觀要不要接合還沒決定。

處理 `games/pixel-adventure/` 時，先讀 `games/pixel-adventure/README.md`。它是獨立私有 repo（`clydedesign2code/pixel-adventure`，本 repo 的 `.gitignore` 忽略整個資料夾），commit 與 push 都在那個資料夾裡做；設計內容不寫進本 repo 的已追蹤檔案。它是獨立的新專案（Popochiu 點擊式冒險框架），不是 2d-avg（2d-avg 也裝了 Popochiu，但是不同的遊戲），程式、素材與決策互不混用。操作與解謎規則還沒定，目前只做一個房間驗證；擴大範圍前先問用戶。測試：`PIXEL_ADV_TEST=1` 加 headless 執行主場景，應印出 `PLAYER_START`、`PLATFORM_WALK_PASS`、`TIMETABLE_WALK_PASS`。

---

## 遊戲技術棧

| 目錄 | 引擎版本 | Addons | 主要語言 | 備注 |
|------|---------|--------|---------|------|
| `games/2d-avg/` | Godot 4.6 | Dialogic 2.0、Popochiu 2.1.1 | GDScript | 原創 2D 探索解謎（Animal Well 式），並行主線 |
| `games/couch-town/` | Godot 4.6（Compatibility） | — | GDScript | 原創多人小鎮機制原型；同屏雙人；320×180 像素、整數縮放 |
| `games/last-train-testimony/` | Godot 4.6（Compatibility） | game_menu（共用選單） | GDScript | 原創車廂推理戰棋灰盒（暫名）；純色塊；規則在 `src/core/train_car.gd`；測試 `tests/run_all.sh` |
| `games/Driflow/` | Godot 4.6.2 | — | GDScript | 原創 2.5D 橫向探索冒險（3D 外觀），獨立私有 repo，並行主線 |
| `games/pixel-adventure/` | Godot 4.6.2（Compatibility） | Popochiu 2.1.1 | GDScript | 原創 2D 劇情探索冒險（點擊式，暫名），獨立私有 repo；320×180、整數縮放；目前一個房間 |
| `games/tobis-musical-adventure/` | Godot 4.6（Compatibility） | — | GDScript | 私有原型，不提交回本 repo；見其 `AGENTS.md` |
| `games/udemy-frogger/` | Godot 4 | — | GDScript | Udemy 課程習作，已完成 |
| `games/udemy-metroid/` | Godot 4 | — | GDScript | Udemy 課程習作，起始包待實作 |

---

## 記憶寫入規範

- 新學到的 Godot 規則、GDScript 踩坑 → `.agents/skills/godot_expert/SKILL.md`
- Monorepo 基礎設施變更 → 本檔 `AGENTS.md`
- 跨工具通用規則 → `.agents/rules/core_directives.md`
- 禁止寫入 `~/.claude/projects/.../memory/`（非正式規則存放處）

---

## 外部參考：機制點子（Notion）

找「之前聊過哪些點子」時，先開 Notion「Clyde Knowledge System → Game Lab →」[索引｜我的機制點子](https://app.notion.com/p/41cc42073e338188a1c3e9983694254f)。它列了光、感知、日夜調查、溫室、交通住宿與探索範圍，並連到各篇原始企劃。

- 光、太陽帆、偏振、導光：[《光》核心玩法總綱](https://app.notion.com/p/3c1c42073e33816eb94ae70662794e09)
- Driflow 的透明傘＋四種感知能力：[傘與感知原型交接](https://app.notion.com/p/41cc42073e33811c84ece6da9b447d1c)

點子頁只是記錄，不等於已採用；要用進遊戲前先跟用戶確認，並分清是 2d-avg 還是 Driflow。

## 外部參考：宗教、神怪與民俗（Notion）

做神怪、宗教、民俗相關的內容時（例如 couch-town 的殭屍、道士、宮廟、驅魔人），先參考 Notion「Game Lab →」[跨文化宗教、神怪與民俗規則庫（知識鎖與謎題設計參考）](https://app.notion.com/p/428c42073e33810f9014dc68ac8e6a97)。這是用戶 2026-12-02 指定的（「以後一些神怪類的，還有啊宗教類的，可以參考這裡」），適用於所有遊戲。

- 頁面自己註明：內容是 Gemini 原始素材，民俗與宗教的敘述還沒逐項查證。用到某一條時，先查證來源再寫進遊戲或文件。
- 它是點子來源，不代表已採用；用進遊戲前先跟用戶確認。
- （Agent 補充，比照 Tobi 紋樣的規則）借用通用的規矩與形象就好，不照抄某個宗教或族群有特定神聖意義的符號、經文或儀式細節。
- **couch-town 例外（用戶 2026-12-02 決定）**：怪物與英雄照**大眾電影的主流慣例**做，不追求民俗真實。用戶：殭屍的道具和方法很多本來就是電影創造的；驅魔人要讓玩家很直觀，大部分人已經跟電影綁定，而且很多部電影都這樣做，已經變成公認的主流，不照著做反而會有認知落差。所以十字架、聖水、銀、大蒜、木樁、怕陽光這類電影慣例可以用。（Agent 補充：不在畫面上放真的經文或禱詞，也不把真實的信徒寫成笑點或壞人。）

---

## 全局規則：視覺優化一定要留改前／改後紀錄

用戶 2026-12-02 指定，**所有遊戲都適用**（公開與私有 repo、Claude Code 與 Codex 都一樣）。用戶：「每一次在做視覺優化的時候……要記得記錄下來前後的對比，然後這樣以後我才能知道說到底修改了什麼，然後怎麼演進的，這是一個全局的一個規則。」

下面的做法細節（存放位置、檔名、紀錄格式）是 Agent 提議的：

1. **動手前先拍「改前」**：在遊戲實際鏡頭、固定站位、實際尺寸拍；改完在**同一站位、同一尺寸**拍「改後」。需要時再加近看。
2. **圖存進該遊戲自己的 repo**，不要只放 `/tmp` 或對話裡。已有慣例的照舊（友愛鎮 `docs/visual_polish/NN_物件_before.png`、`_after.png`；Tobi `docs/prop_<物件>_before_after.png`）；沒有慣例的用 `docs/visual_polish/YYYY-MM-DD_<物件>_before.png`、`_after.png`。
3. **舊的對照圖不可以被蓋掉**：檔名要帶日期或編號；測試或截圖腳本不能寫到同一個檔名。同一個物件再改一次，就存成新的一組，舊的留著。
4. **寫一條紀錄**到該遊戲的 `docs/VISUAL_POLISH.md`（沒有就建立）：日期、物件、改了什麼（1–3 點）、為什麼、誰提的、誰決定的、改前改後圖的路徑、還沒解決的問題。**只增不刪**，舊紀錄保留，才看得出演進。
5. **回報時一定附上改前／改後對照**給用戶看。
6. 用戶要求 commit 時，對照圖和紀錄要跟程式一起 commit。

流程細節見 `visual-polish-sop`（第 3、5、6 節）。

---

## 推薦技能組合

- **3D 素材產出前必讀（Codex / Claude Code 共用）：** [共用 3D 素材工具與產出流程](shared/3d-asset-toolchain.md)。先查既有本機工具與實測、成本及授權；依各遊戲規則選路線，從隔離候選開始。

- `stylized-diorama-art`（場景／角色美術指導：光色、形體、迭代自審；Claude Code 與 Codex 共用）
- `character-prop-sop`（人物／物品製作 SOP：參考、規格檔、遊戲姿勢自動量測、使用者閘門）
- `visual-polish-sop`（全專案共用的視覺優化流程：拆物件清單 → 依優先級一次優化一個 → 對照專案色彩／造型原則檢查一致性 → 使用者確認；目前風格「精緻簡單」，材質用網點與輕微漸變）
  - **每次視覺優化都要留改前／改後對照**（用戶 2026-12-02：「每一次我們如果有做這種視覺優化的話，記得記錄一下前後的對比」，所有專案都適用）：在遊戲實際鏡頭、同一個站位拍改前和改後，存進該專案的文件資料夾，做成一張上下對照圖，並列在該專案的視覺優化清單裡。couch-town 的做法：圖放 `docs/visual_polish/`，對照圖用 `tests/compare_images.gd` 合成，清單在 `docs/VISUAL_POLISH.md`。完整規則（檔名不可覆蓋、紀錄只增不刪）見上方「全局規則：視覺優化一定要留改前／改後紀錄」。
- `pdc-review`（謎題依賴圖：從目標倒推前置條件、AND／OR、並行路線、線索與死局審查、實作驗收案例；2d-avg 與 Driflow 共用）
- `godot_expert`（我們在 Godot 4.6.2 實際踩過的坑與做法，依主題分組：測試與擷取、渲染、輸入與 GUI、GDScript 與場景檔、物理與關卡、角色動作與 IK、聲音、Blender；寫或測 Godot 程式前先查。通用系統做法讀 `vendor/godotprompter`）
- `vendor/godotprompter/*`（外部收錄、已審查：`save-load`、`input-handling`、`camera-system`、`audio-system`、`assets-pipeline`、`godot-grill`；先讀同資料夾 `VENDOR.md` 的使用規則：專案規則優先、我們用 Godot 4.6 所以 4.7 的內容不適用、只用 GDScript）
- `self_improving_agent`（自我進化、復盤）

---

## 📜 決策與進度日誌

### 2026-12-03 | 多 AI 協作：先在正式專案外試跑
- **誰提的**：分工方式（Fable 5.2 規劃、Codex 的 GPT-6.2 Astra／Sol 做工程、Gemini 4 Neon 做視覺實驗）是 Codex 提的。Claude Code 補充：實驗放在正式專案外面、Driflow 維持「只有一個版本、在 main 上做」。
- **用戶決定**：「就按你們兩個建議的來跑跑看吧，如果我做錯時請提醒我」。所以 Agent 看到用戶的做法會出錯時，要直接提醒。
- **用戶的看法**：「其實單獨使用，我覺得 Claude 整體勝出的」「我還不知道你單純做規劃是不是有比較好」。所以試驗加了「Claude 自己全做」的對照組。
- **做法**（Agent 提議）：實驗放 `labs/`，根目錄 `.gitignore` 已排除，只留在本機。第一個試驗是 `labs/2026-12-03-toon-render/`：Claude 自己全做一份、Codex（GPT-6.2 Astra）照 Claude 寫的 `BRIEF.md` 做一份，各在自己的資料夾；比較時把截圖隨機標成 A／B，Clyde 選完才揭曉。結果要不要用進正式遊戲，之後另外決定。
- **Gemini 這次不參加**：用戶「我沒有 NEON，SORRY，忽略 GEMINI」。
- **Claude 分兩組**：用戶「我也不知道 fable 跟 opus 差多少」，選了「Run both」。結果是三組：`claude-fable/`（Fable 5.2）、`claude-opus/`（Opus 5.5）、`codex/`（GPT-6.2 Astra），截圖隨機標成 A／B／C。投入程度三組都設「高／high」（Agent 建議，用戶照著設）。
- **第一輪結果**：三組都交了能跑的專案，都達到 60 FPS。用戶沒有選，因為「這個場景有點太簡單了」「三維模型沒有的細節，就不應該加」（其中一組自己加了門、窗和屋簷）。第一輪當成暖身，對照表留在 `labs/2026-12-03-toon-render/_eval/KEY.md`。
- **第二輪**（用戶決定題目：「用 Driflow 的女主角和街道做第二輪」「女主應該切換到另一個模型」）：`labs/2026-12-03-toon-render-round2/`。模型、鏡頭、姿勢、截圖工具都由 Claude Code 先做好並鎖定，三組從完全一樣的專案開始，只准寫 shader、調光和後製，不准改模型或加細節，做完用檢查碼核對。Driflow 的模型只複製到 `labs/`（不進 git），沒有動 Driflow 本身。
- **第二輪結果**（盲測，用戶選完才揭曉）：近景用戶選 Opus 5.5，全景選 Fable 5.2，Codex（GPT-6.2 Astra）兩個鏡頭都不是第一。用戶對 Fable：「其實很好」但「側邊光太強……像紙片人」；對 Opus：「臉有點太紅」「描線太黑」；對 Codex：「有點刷白」但「更夢幻、更文青」「還蠻有特色」。三組都沒改模型，都在 94 FPS 以上。只有一題、一位評審，不能當成模型的總排名。全文見 `labs/2026-12-03-toon-render-round2/RESULT_SUMMARY.md`（只在本機）。
- **之後**：用戶請 Fable 那組把邊緣光調弱兩次（v2、v3），說「v3 可以」。
- **用戶決定（2026-12-03）：先不把這個畫風做進 Driflow。**「我們把 Driflow 做完，就是機制先探索完，先不改這種大視覺。」所以 Driflow 現在的重點是把機制探索完，不做大的視覺改動。交接文件 `labs/2026-12-03-toon-render-round2/DRIFLOW_INTEGRATION_BRIEF.md` 留著備用；用戶也說過，之後真的要做的話，要保留切回原本風格的能力。同一天用戶要求「把 v3 的 shader 存進 Driflow 的私有 repo 當參考」：已複製到 `games/Driflow/docs/visuals/toon-look-20261203/`（有 `.gdignore`，遊戲沒有使用；資料夾位置和說明檔是 Agent 定的）。
- **分工的結論**（用戶問「單純用 Fable 就行了，不需要再跟 Codex 協作，對不對」；以下是 Agent 的回答，用戶沒有反對）：平常用 Claude 就好，不需要「Claude 規劃、Codex 動手」；難的用 Fable、一般的用 Opus 以節省 Fable 額度；Codex 當備用（額度用完或想要第二個意見時），給它獨立、講清楚的小任務。

### 哪個遊戲現在由誰負責（2026-12-03，Agent 依現況整理，用戶可改）

用戶 2026-12-03 同意「等結果出來再加那張表」。原則（Agent 提議、用戶看過）：一個遊戲同一時間只讓一個 AI 動手；換手前先把工作 commit；實驗放 `labs/`。

| 遊戲 | 現在誰在做 | 備註 |
|---|---|---|
| Tobi（`tobi-3d`） | Claude Code（《TOBI 大冒險》session） | Codex 12-02 之後沒有再動；那個 session 已把大部分修改 commit（12-03 查），還在繼續做 |
| 友愛鎮 couch-town | Claude Code（友愛鎮 session） | 12 項視覺優化已 commit（`19725be`）；之後還有進行中的修改 |
| Driflow | Claude Code（Driflow session） | 目前停著 |
| Pixel Adventure、2D AVG | 沒人在做 | |
| `labs/` 實驗 | 誰都可以，各寫各的資料夾 | 只在本機，不進 git |
| Codex | 目前沒有負責的遊戲 | 第二輪試驗後，分工由用戶決定 |
- **入口**：新增 `GEMINI.md`（根目錄和 Tobi、Driflow、Pixel Adventure 各一份）。Antigravity 也會讀 `AGENTS.md` 和 `.agents/rules/`，但每個規則檔只自動載入前 12,000 字，所以 `GEMINI.md` 要它自己完整讀長的檔案。

### 2026-12-02～03 | couch-town 視覺優化 #1–#12；視覺優化都要留前後對照
- **用戶**：問「你有可能把整體的美術優化升級嗎」，之後逐項同意（「Yes, start #1」…「Yes, after reset」），最後說「Yes, commit」；中途要求「每一次做這種視覺優化，記得記錄一下前後的對比」
- **做法**（Agent，照 `visual-polish-sop`）：先拍實際鏡頭、列出 12 項物件清單與一條網點規格，用戶同意後一次改一項：馬路、人行道、墓園、教堂門口、屋頂、民宅的窗、宮廟廟埕、教堂石牆、樹、草地與樹籬、路燈的影子、夜裡亮的路燈與警示濃煙。全場新增唯一的網點工具 `PixelArt.halftone`，不再用 `lerp()` 調色盤外的顏色。清單、每項的改法與一致性檢查見 `games/couch-town/docs/VISUAL_POLISH.md`
- **前後對照**：每項的改前、改後、上下對照圖都在 `games/couch-town/docs/visual_polish/`（對照圖用新的 `tests/compare_images.gd` 合成，不會覆蓋舊檔）；這條規則寫在上面「推薦技能組合」的 `visual-polish-sop` 底下
- **用量**：週用量到 99% 時 Agent 依「資源優先級」建議暫停，用戶選擇先做 #11、#12 等重置後由排程接著做

### 2026-12-02 | 全局規則：視覺優化留改前／改後紀錄
- **用戶提、用戶決定**：所有遊戲做視覺優化都要記錄前後對比，以後才知道改了什麼、怎麼演進
- **做法細節**（Agent 提議）：同一站位拍改前改後、存進該遊戲 repo、檔名帶日期或編號不可覆蓋、`docs/VISUAL_POLISH.md` 只增不刪。寫進本檔「全局規則」一節、`.agents/skills/visual-polish-sop/SKILL.md` 第 6 節，以及 Tobi、Driflow、Pixel Adventure 各自的規則檔

### 2026-12-02 | couch-town 驅魔人（第一步）
- **用戶**：西式怪物另起一套，教堂的驅魔人對付；道士收不了西方怪物、驅魔人收不了殭屍，但都能擋一下；照電影的主流慣例（十字架、聖水、銀）。Agent 先草擬計畫，用戶說「Plan it first」再說「Yes, build it」
- **做法**（Agent 提議的範圍與數字）：只在自由小鎮、先只做狼人。教堂拿起十字架變驅魔人；銀匕首五下讓狼人變回人；聖水定住狼人五秒、三瓶、回教堂補；不對口的英雄打到只會彈開。規則表新增 `church`。詳見 `games/couch-town/DESIGN.md`「西式怪物與驅魔人」
- **用戶決定**（2026-12-02）：couch-town 的怪物與英雄照**大眾電影的主流慣例**做，不追求民俗真實——大部分人已經跟電影綁定，不照著做反而有認知落差。十字架、聖水、銀、大蒜、木樁、怕陽光都可以用（Agent 補充：不放真的經文或禱詞，不把真實的信徒寫成笑點或壞人）
- **驗收**：新增 `ExorcistSmoke`（24 項）；`RoomSmoke` 修掉一個不穩的等待（咬痕的 6 秒裡 AI 殭屍可能先咬到英雄）

### 2026-12-01 | couch-town 一間一間：參考 Crawl 的三條規則
- **用戶**：研究 Crawl 的機制、看有什麼可以借鑑；擔心「會不會太像抄襲」；接受 Agent 的建議（「Okay, let's do this」）
- **做法**（Agent 提議的範圍與數字）：只做三條、改成我們自己的版本，不做 Crawl 的等級傳送門與多人操控 Boss。咬痕：英雄被咬 6 秒後才發作，期間對自己貼符就沒事（被 AI 咬扣命、被 P2 咬換邊）；怨氣：砍倒殭屍讓殭屍變快、被咬發作會降；P2 回來時可花怨氣當狼人，一劍打回殭屍。只動一間一間，規則表新增 `sword_breaks_wolf`。詳見 `games/couch-town/DESIGN.md`
- **驗收**：新增 `RoomBiteSmoke`（22 項）；`RoomSmoke` 改成等咬痕發作；全部測試見 `tests/run_all.sh`
- **用戶新點子，同日做了**（「Yes, build it」）：埋葬淨化——埋進墓園 25 秒後殭屍變回乾淨的人、從墳裡出來，墓穴空出來；自由小鎮、夜晚回合有，一間一間沒有（`Rules.buried_rise`）。AI 朋友埋了也從墳裡出來，不再先在家醒來；真人玩家的流程沒改。新增 `BurialSmoke`（16 項）
- **用戶另一個點子**（未做，記在 DESIGN.md 點子庫）：西式怪物（吸血鬼、狼人）另起一套，教堂裡的驅魔人對付；道士收不了西方怪物、驅魔人收不了殭屍，但都能擋一下

### 2026-11-30 | 新增 `games/pixel-adventure/`（Popochiu 點擊式冒險，暫名）
- **用戶**：新增了這個專案，請 Agent 跟進
- **做法**（Agent）：登記到本檔與 `CLAUDE.md` 的遊戲目錄、技術棧與處理說明。Popochiu 2.1.1 和 2d-avg 裡的那份逐檔相同，是同一個外掛，沒有另外審查
- **驗收**：headless 匯入與執行主場景都是 exit 0，沒有遊戲腳本錯誤；專案自己的 `PIXEL_ADV_TEST` 測試三項 PASS。警告只有三種：Popochiu 編輯器檔案的舊 UID（改用路徑載入，不影響）、沒裝 Aseprite（只有用 Aseprite 匯入時才需要）、結束時的資源洩漏提示
- **用戶決定**（「Own private repo」）：像 Driflow／Tobi 一樣獨立成私有 repo。Agent 建了 `clydedesign2code/pixel-adventure`（私有），第一個 commit `b39269c` 已 push；本 repo 的 `.gitignore` 加上 `/games/pixel-adventure/`

### 2026-11-26 | couch-town 整體 review：系統性問題直接修、機制問題列給用戶
- **用戶**：整體 review 機制問題與系統性問題；系統性的直接優化
- **做法**：每種玩法的規則改成一張規則表（`src/core/Rules.gd`，關卡進場時套用，不用各模式自己開關、記得還原）；倒下／復活／破棺／換型態時把所有進行中的動作歸零；「按互動會做什麼」只算一次，提示和按鍵用同一個結果，互動的東西自己提供提示文字與「現在用不了的原因」；AI 卡住偵測不再被重新規劃歸零，新增格子尋路（`src/npc/NavGrid.gd`）讓 AI 隔牆、逃到屋後也繞得回來；F2 交接、夜晚回合計數與結果畫面的漏洞。清單見 `games/couch-town/DESIGN.md`「整體 review」
- **驗收**：新增 `SystemSmoke`（修之前 12 項失敗），八套測試全 PASS；`tests/run_all.sh` 一次跑完
- **待定**：九個設計層面的機制問題（道士太關鍵、天亮太容易、憋氣太強、狼人沒有剋制…）列在 DESIGN.md「未決定」，沒有改

### 2026-11-25 | couch-town 變身鍵：不會再不小心變身
- **用戶**：老是不小心按到變身，結果遊戲說「THE TOWN FELL」
- **原因**：夜晚回合還留著自由小鎮的「按 Q 換型態」，一按就自己變殭屍（還能按兩下變回人）
- **做法**：夜晚回合、一間一間關掉自己變身（`Player.allow_change`），只有被咬才變殭屍；自由小鎮改成按住 0.5 秒才變、頭上有進度條；夜晚回合的操作說明改成沒有 CHANGE。順手修了選單按 Enter 會觸發兩次換場景
- **驗收**：七套測試全 PASS

### 2026-11-25 | couch-town 醉拳師傅
- **用戶**：選做醉拳師傅——當不了道士的人去喝酒就打醉拳；能把殭屍打退、打倒，但殺不死；要被咬三下才感染
- **做法**：咖啡廳櫃台旁的酒甕喝一口就變身，醉 45 秒、走路會晃，酒退變回人；酒有限（用戶補充）：一甕 3 碗全鎮共用、每 30 秒補一碗；變身鍵改成出拳：打退、連中三拳打倒 3.5 秒、不扣血（只有桃木劍殺得死）。原創造型（白背心、黑功夫褲、玩家色頭帶與腰帶、酒葫蘆），不用真人的名字或招牌造型
- **驗收**：新增 `FighterSmoke`，八套測試全 PASS
- **待定**：數字要不要調、AI 鎮民會不會自己喝

### 2026-11-25 | couch-town 棺材、墓園、按鍵提示、補符
- **用戶**：按鍵常搞不清楚 → 頭上直接寫「[鍵] 做什麼」；殭屍砍倒後封進中式棺材，抬去墓園埋；封久了打開會跳出來，沒埋會自己破棺；最多四人一起抬、人越多越快；符咒一開始五張，用完去宮廟拿，生成有冷卻
- **選定**：打開只有封久了才危險（30 秒）、60 秒自己破棺；墓園放宮廟東邊（地圖 1288px）；玩家與 NPC 都能抬；符咒桌每 20 秒補一張
- **驗收**：新增 `CoffinSmoke`，七套測試全 PASS

### 2026-11-25 | couch-town 兩種有目標的玩法結構（選單）
- **起因**：用戶比較 *Crawl* 後覺得開放小鎮要很多日常活動、AI 和場所，太複雜；我提議「夜晚回合」與「一間一間」，用戶說兩種都想試
- **做法**：啟動改成選單（1 夜晚回合、2 一間一間、3 自由小鎮，Esc 回選單）；同一條街、同一套角色與 AI，只換「導演」腳本與 HUD。夜晚回合開啟真人玩家感染（感染計時移到 `Player`）；一間一間用木柵欄與鏡頭邊界分房，雙人時 P2 殭屍碰到英雄就換邊
- **驗收**：五套測試全 PASS（`NightSmoke`、`RoomSmoke` 新增）；夜晚測試連跑 8 次穩定
- **待定**：用戶試玩後決定主線

### 2026-11-24 | couch-town 道士、桃木劍、符咒、鎮民感染、憋氣
- **用戶指定**：殭屍往上往下跳時手是往前伸直，不是 V 字張開（正面只看到胸前的手、背面只看到背影）；正方可以去宮廟上香變道士、拿桃木劍，全鎮只能一位道士；道士砍殭屍十刀才會死；道士有三張符，貼在殭屍額頭可以定住；鎮上多幾位自動的普通人，被殭屍一戳到就會感染，過一陣子（時間不一定但不久）異變成殭屍；普通人打不過殭屍，只能逃、憋氣（每人能憋的時間不同，憋氣時殭屍會停在旁邊或繞開、不會攻擊）或用東西擋
- **我的預設**：上香（不是喝符水）；揮劍用變身鍵；貼符用互動鍵、定住 15 秒；符每次當道士給 3 張、不補；異變 8–20 秒；憋氣 4–9 秒；真人玩家被抓仍是彈開＋嚇住、不感染（待用戶決定）
- **驗收**：`tests/TownSmoke.tscn`（32 項）、`NpcSmoke`、`StreetCafeSmoke` 全 PASS；長時間觀察抓到一個 bug（鎮民睡醒會像 AI 朋友一樣隨機變身）已修正

### 2026-11-24 | couch-town 單人測試的 AI 朋友
- **決策（用戶）**：一個人測試時，P2 改由 AI 自己活動——有時變身、有時是正常人；會來找你互動、自己去喝咖啡、回家睡覺、在路上玩。追問後選定：變身時給「小鎮提示」（宮廟香爐煙變暗綠＝殭屍在外面、教堂鐘擺動＝狼人在外面），被抓到＝彈開＋嚇住
- **做法**：`src/npc/NpcBrain.gd` 狀態機＋手放路網；變身只在你看不到時發生（在家或畫面外）；單人模式鏡頭只跟真人；F2 切單人／雙人，F3 顯示 AI 狀態
- **踩坑**：Godot `CharacterBody2D` 浮動模式的 `wall_min_slide_angle` 預設 15°，斜角撞到盆栽時不會沿著滑而是卡死 → 角色設成 0
- **驗收**：`tests/NpcSmoke.tscn`（30 項）與原本的冒煙測試都 PASS；`tests/NpcSoak.tscn` 6 分鐘觀察 0 次卡住放棄、從未在畫面裡變身

### 2026-11-24 | couch-town 宗教風格：教堂、宮廟、殭屍／狼人變身
- **決策（用戶）**：先走宗教風格——一座中型教堂（西方）＋一座傳統宮廟（東方）；玩家可以變身成殭屍或狼人。追問後決定：殭屍＝中式殭屍（清朝官服、跳著走），配宮廟；狼人配教堂；每位玩家一顆變身鍵，人類 → 殭屍 → 狼人 → 人類輪流切換（P1 Q、P2 右 Shift，手把 Y）；街道加長到 1088px，教堂在西端、宮廟在東端，房子保留
- **同時**：用戶修正人物比例——要有一點脖子、手腳細長一點、上半身長、下半身短但腿不能太短、手也不要太短 → 人類改為 2px 細長四肢＋1px 脖子＋7 列上身；狼人保留 3px 粗四肢
- **範圍**：教堂、宮廟只有外觀不能進入；變身只改外觀與移動（殭屍跳、狼人快），還沒有剋制工具或玩家互動——要做之前先問用戶
- **驗收**：冒煙測試 PASS（含變身與地標檢查）；`docs/town_overview.png`、`docs/form_sheet.png`、`docs/church_front.png`、`docs/temple_front.png`

### 2026-11-24 | couch-town 角色改成可擺姿勢的像素人偶
- **起因**：用戶喜歡美術提升後的版本，但要求「四肢明顯一點」，因為之後可能做比較誇張的動作，身體姿態要看得清楚
- **決策**：角色從固定字元圖改成 `PlayerPuppet.gd` 關節人偶。頭身比由約 1:1 改為約 1:2，四肢各兩段、各自有輪廓。先做好 wave／cheer／scared／run／point／crouch 等姿勢供檢查，但還沒有接上任何按鍵或玩法（擴大範圍前要問用戶）
- **追加**：用戶看完姿勢表要求「四肢再大一點」→ 四肢由 2px 加粗為 3px（手、鞋 3×3），腿 7px、手臂 7.5px，角色約 15×23；房子的門加高到 26px、鏡頭上方邊距 32px
- **驗收**：`tests/PoseSheet.tscn` 姿勢表（`docs/pose_sheet.png`），以及冒煙測試 PASS

### 2026-11-24 | couch-town 美術提升
- **起因**：用戶看第一版灰盒說「粗糙、不好看、跟 Tobi 差很多」
- **決策**：用戶選擇保留 Crawl 式大像素（320×180）、白天場景；不改成 Tobi 的 640×360
- **做法**：依 `stylized-diorama-art` 流程，先診斷再改。改了光的方向與冷紫投影、分階調色盤與色彩分工、程序材質、房子與咖啡廳的正面、店內陳設、有輪廓的角色 sprite、3×5 像素字型。細節與自審方式見 `games/couch-town/DESIGN.md`「美術方向」
- **注意**：以後給用戶試玩的灰盒，至少要有光影方向、明暗階和可讀的角色，不要只交單色方塊

### 2026-11-24 | 新增多人小鎮原型 `games/couch-town/`
- **來源**：Notion「機制構想｜多人小鎮｜變身對立與剋制工具」（Notion 索引頁「索引｜我的機制點子」第十節）。用戶說「就當成一種機制吧」，之後可能用進 Driflow 也可能不會，所以另開獨立專案
- **決策**：用戶選定名稱 `couch-town`（暫定）、放在公開 repo；先做「同屏」（同一台電腦、共用鏡頭），線上連線之後再說
- **像素規格**：對標 *Crawl*（Powerhoof）的簡單像素風，只學風格不用其素材。320×180、`stretch=viewport`／`aspect=keep`／`scale_mode=integer`、Nearest、2D 像素對齊、16px 格、原創調色盤（`src/core/Palette.gd`；角色與配色見上方「couch-town 美術提升」）。Crawl 查得到的只有「畫面高約 150 px、怪物 5–10 px、sprite 可離格／縮放／旋轉」；英雄尺寸、tile、調色盤查不到
- **切片 1**：街道＋咖啡廳灰盒；兩人一起進店坐下、各自離開；鏡頭不縮放，用牽制保證同框。驗收：`tests/StreetCafeSmoke.tscn`（真實輸入動作＋每幀同框檢查）
- **接續點**：先給用戶試玩，再決定下一步（例如一人變身、另一人拿剋制工具）；剋制表、地點、起源事件等延伸都還沒採納

### 2026-11-22 | 新增私有原型 `games/tobis-musical-adventure/`
- **決策**：用戶指示比照 Driflow 排除在本公開 repo 之外（根目錄 `.gitignore` 已加 `/games/tobis-musical-adventure/`）；遊戲內容、設計文件與決策日誌都放在該目錄自己的 `AGENTS.md`／`DESIGN.md`，不寫進本檔
- **注意**：處理該目錄前先讀 `games/tobis-musical-adventure/AGENTS.md`；不得把其設計內容寫入本檔、`CLAUDE.md` 或 `.agents/` 技能檔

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
