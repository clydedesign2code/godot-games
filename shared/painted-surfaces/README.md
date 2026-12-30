# 墨點庭院

一筆可以記下表面磨損、標示施力的一瞬，或者在玩家認出地標時把路接起來。所有例子都由 Godot 3D 場景渲染。色彩、筆跡與攝影機可以分開調整。

## 安裝與試玩

本目錄收錄 Godot 4.6.2 原始專案、互動圖文頁與實測對照。開啟 `ink.html` 或 `index.html` 可在本機看筆法，請保留同層的 `frames/`。瀏覽圖片不需要執行遊戲或取得私人儲存庫權限。

**執行遊戲需要共用上色模組。** 有 `.agents` 私人子模組權限時，從全新簽出的儲存庫根目錄執行下列指令。若使用現有技能庫，請比對專案所記錄的子模組版本。已拿到獨立工具包也可以用包內的 `scripts/sync_paint.py`，略過子模組步驟。

```sh
git submodule update --init -- .agents
tool=".agents/skills/blender-godot-kit/scripts/sync_paint.py"
python3 "$tool" "$PWD/shared/painted-surfaces/study"
python3 "$tool" "$PWD/shared/painted-surfaces/study" --check
```

## 先玩「歸渡」

按住空白鍵拂灰，停下來看看畫面，再決定要做什麼。中途放手不會失去進度。若想先自己找出線索，請先跳過下方的對照圖。

在 Godot 匯入 [原始專案](study/project.godot)，等模型匯入後按 **F5 → J**。工作樹內可直接開啟 [場景](study/return_path/return_path.tscn) 按 **F6**。左右鍵各轉一格，空白鍵施力，**V** 看遠近，**A** 切換局部點綴，**H** 隱藏文字，**Esc** 暫停、改鍵、同題重試或換題。其他操作見 [試玩說明](study/README.md)。

![歸渡的第一畫面，左邊幾株蘆葦，右邊一艘小船，畫心蒙著灰](frames/return-native.png)

這是獨立的單一機關，八種方向。沒有倒數或戰鬥。圖記、把手、纜繩、畫板和地圖都會保留在場景裡。點綴只在局部出現，關閉後仍能解開。試玩只保存設定。

## 先看什麼

| 想比較 | 建議打開 |
| --- | --- |
| 乾掃和水墨在遊戲裡放哪裡 | [可切鏡位與筆跡的實機圖](ink.html) |
| 兩邊做同一動作，乾筆、濕墨差在哪裡 | [急停對照](frames/compare-cart.png) · [水輪對照](frames/compare-wheel.png) |
| 噴點有多密、刷子有多寬 | [庭院與四支筆](index.html) |
| 自己試筆 | [Godot 專案](study/project.godot) · [操作說明](study/README.md) |
| 怎麼核對變化 | [同機位比較](docs/VISUAL_POLISH.md) · [驗收紀錄](verification.md) |

![Godot 四種筆法比較](frames/technique.webp)

## 關掉筆跡，線索還在嗎

以下有解題畫面。

| 在哪一刻看 | 同一個時間與位置 | 這一筆做什麼 |
| --- | --- | --- |
| 刷到畫心 | [有側鋒與灰塵](frames/return-rub-on.png) · [關閉](frames/return-rub-off.png) | 擦亮與浮塵跟著毛束移動。玩家已清出的記號不會跟著消失 |
| 搖輪起步 | [遠看](frames/return-hoist-on.png) · [關閉](frames/return-hoist-off.png) | 濕墨只跟輪上方的一小段弧線，過了起轉便退去 |
| 看輪斗 | [近看濕邊與細飛白](frames/return-detail-on.png) · [關閉](frames/return-detail-off.png) | 墨痕放在木輪附近的空間裡，從遊戲鏡位讀得出轉向 |
| 放開把手 | [吊板停在半空](frames/return-half.png) · [換角度](frames/return-side-view.png) | 看繩上的紮記和畫板移動。轉輪一整圈，吊板上升 0.895 公尺 |
| 找到回路 | [看完整水路圖](frames/return-chart-on.png) | 最後一筆表示可通行的路，關掉點綴也保留。這張卷軸只用來示範，沒有接上探索存檔 |

## 我的取捨

- **探索先用拂塵。** 保留亮色只到拂過的當下。牆上的水輪圖記留下，再用畫卷上的大輪井回應。用同一輪形引導記憶，先讓玩家自己認出來。試筆頁展示落筆效果，「歸渡」則可實際操作機關。兩者都獨立於正式遊戲。
- **摩擦先用飛白。** 車子的重心和輪胎打滑先演清楚。地面擦痕留在地面，接觸點上方另起一筆，幾粒土點最後落下。乾土可選赭色，潮濕地面可試側鋒。地點和力道不同，換筆也應有原因。
- **起轉先用破墨。** 讓第一個輪斗帶出淡邊和深色內芯。機關進入穩定運轉就收掉。若關閉筆跡，仍能認出轉向與機關狀態。
- **舊物只擦邊角。** 沿木紋在靠近柱腳的綠漆留一小塊木色。暖米牆佔大面，青綠柱面壓暗，少量鐵鏽紅與土黃負責提示。改成暗夜、雪地或不同遊戲須重新配色。
- **噴濺當收尾。** 改寬看毛束展開，改密度看主滴間的空隙。先從 1 倍開始，需要局部堆積再試 3 倍或 8 倍。柱腳與牆根可分開調。

![拂塵後留下的水輪圖記](frames/wipe-end.webp)
![半月渡六地標與回程墨線](frames/scroll-end.webp)

## 用 Godot 試

匯入 `study/project.godot`，等 GLB 匯入完成，按 **F5 → I**。用 **1** 看四種筆法，**2** 看柱腳，**3** 拂塵後按 **Enter** 開卷。**4** 是急停，**5** 是啟輪，**6** 可單獨重看畫卷。**F** 停在示範時間，**A** 關開當前筆跡，**B** 換筆，**V** 換鏡，**空白鍵** 重播。**C** 回庭院，**K** 改牆角密度，**G** 看刷寬。詳細參數與存取方式見[操作說明](study/README.md)。

只拿到原始碼而缺 `study/addons/painted_surfaces` 時，從唯一技能目錄或工具包解壓後的 `painted-surfaces` 執行 `python3 scripts/sync_paint.py "/absolute/path/to/study"`。試作 ZIP 內已安裝。

## 跨專案

共用實作由 `.agents/skills/blender-godot-kit` 提供，範例專案透過同步取得版本。工具包帶有 `references/surface-styles.md`、`references/brush-ink.md`、`references/spatter.md` 及重建筆毫資料的腳本。另一個遊戲只需模組和自己的顏色與材質設定。範例的攝影機、模型和選單留在庭院。

在技能或獨立工具目錄執行，將範例路徑換成已有 `project.godot` 的測試專案。第一次比對若顯示待安裝，結束碼為 1。結束碼 2 表示衝突或錯誤，先檢查自訂內容。安裝完成再比對應為 0。

```sh
python3 scripts/sync_paint.py "/path/to/test-project" --check
python3 scripts/sync_paint.py "/path/to/test-project"
python3 scripts/sync_paint.py "/path/to/test-project" --check
```

表面筆用 `Paint.stroke`，動作筆用 `Brush.ribbon` 和 `seek`。表面處理支援指定不透明素色靜態網格槽，每槽保留一筆局部筆跡、一處舊噴漬和一組事件噴點。空間筆用局部共面路徑，具深度測試，需自行管理生命週期。濕邊、飛滴和厚度皆為美術近似。未做真實墨水運動、任意曲面貼合或全遊戲自動替換。

研究出處和判讀都列在兩份圖文頁的技法段落，原作美術僅用來研究。技術限制、實測數據和重拍方式見[驗收紀錄](verification.md)。
