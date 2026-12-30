# 墨點庭院與歸渡　實機驗收

2026-12-29 至 12-30 ｜ Godot 4.6.2 ｜ macOS，Apple M2 Pro ｜ 互動試玩採 Compatibility

[回到入口](README.md)　[先看無劇透的第一畫面](frames/return-native.png)　[操作說明](study/README.md)　[原始專案](study/project.godot)

下列紀錄包含本機封裝與影片的檢查。儲存庫保留原始專案、兩份互動圖文頁及實機畫面，發行檔與影片另存。重拍前請先依[安裝說明](README.md)同步上色模組。

## 先說結論

最適合先移植的是「動作過去，線索留下」。在[歸渡](study/return_path/return_path.tscn)裡，拂灰的側鋒、灰塵和起輪墨弧可以關閉，水輪圖記、把手位置、繩索、畫板和回路不受影響。同一操作流程測了八個方向，關閉點綴後都能通過。這表示線索有保留。第一次玩的玩家會不會自然注意到，仍需真人盲測。

### 桌面與解題

| 實測項目 | 方法與結果 |
| --- | --- |
| 實際冷啟動 | Mac 執行檔首次錄影時，視窗焦點事件曾在還沒操作時叫出暫停頁。修改後重匯出，再錄 9 幀，確認[從舊畫開始](frames/return-native.png)。做過第一次按下但未推進、施力中失焦、手把中斷、恢復後不偷跑等回歸測試 |
| 發行檔 | Mac 應用程式直接進渡亭，使用本機 ad hoc 簽章，未公證。原件與 UTF-8 壓縮包 解開後均通過 `codesign --verify --deep --strict`，兩份 PCK 逐位元相同。只在本機 Apple Silicon 測試。Godot 元件聲明也包在 PCK 中 |
| 輸入與機關 | [檢查程式](capture/return_check.gd)以鍵盤和手把事件驅動 Godot 視窗，解壓後原始專案與發行版 PCK 各通過 176 項斷言。含 45 粒塵的收尾、按住和放開、兩鍵交疊、錯位回彈、反向調整、八方輪替、同題重試、場景往返、改鍵衝突、重載設定、取消離開。手把為模擬事件，未驗實體握感 |
| 位置與速度 | 1 圈收繩 0.895 m，捲筒半徑取 0.895 ÷ 2π m。高度、繩上紮記位移及滑輪角來自同一段收繩長度。停手後板和木輪不滑動，筆跡可自行淡出。這是帶止逆的幾何關係，未模擬纜索彈性與重力負荷。以每秒 15、30、60、120、165 步驗算，不代表裝置實測幀率 |
| 畫面 | 另跑 15 項取景與狀態斷言，產出 44 張圖。最終原始專案 ZIP 與 App 內 PCK 逐張 PNG 位元完全相同，另 5 張操作驗收圖也相同。原生執行檔另有 1280 × 800 啟動畫面。上述斷言由測試腳本執行 |
| 兩段對照 | [木輪朝下](frames/return-slot6.png)時，說明框已移到左邊，露出把手。[換角度](frames/return-side-view.png)看掛畫和繩索的前後關係。空間墨弧與輪面平行，固定在支架局部位置，由轉角推動，不跟著手柄再多轉一圈 |
| 限制 | 八種方位共用一個機關。掛畫是六個地標的手繪式圖解，未接半月渡正式地圖、探索紀錄或存檔。只有設定會寫入 `user://`。目前無音效、無角色控制、未做新手測試。可轉鏡範圍有限 |

### 要觀察的三件事

第一輪先不告訴試玩者解法。觀察他們拂完灰後會不會回頭看圖，以及第一次壓錯把手後是改方向、再拂一次，還是以為已經卡住。第二輪選「重試本場」，關閉點綴，以同一題觀察玩家能否辨認停輪和升板，再換一個方向排除記住答案的可能。最後才問「你是看哪裡，知道下一步可以做什麼？」同題重試會有學習效應，若要比較兩種呈現，讓另一位玩家先從關閉點綴開始。

### 點綴究竟佔多少畫面

以下用 1600 × 1000 的原始 PNG，固定攝影機、姿態、受光與種子。逐像素比較開關兩張圖，只要 RGB 任一通道的 8 位元差值大於 3 就算改變。比例是整幅圖的差異範圍，不能當成紙面覆蓋率、玩家注意力或引擎幀耗。

| 歸渡 | 改變像素 | 畫面比例 | 對照 |
| --- | ---: | ---: | --- |
| 拂灰中 | 38,691 | 2.4182% | [開](frames/return-rub-on.png) · [關](frames/return-rub-off.png) |
| 啟輪，包含柱邊乾掃 | 16,810 | 1.0506% | [開](frames/return-hoist-on.png) · [關](frames/return-hoist-off.png) |
| 啟輪，近看筆勢 | 38,334 | 2.3959% | [開](frames/return-detail-on.png) · [關](frames/return-detail-off.png) |
| 回程圖近看 | 0 | 0% | [完整水路圖](frames/return-chart-on.png)。兩張逐像素相同 |

| 獨立試筆頁 | 改變像素 | 畫面比例 | 對照 |
| --- | ---: | ---: | --- |
| 柱腳乾掃，遠／近 | 702 ／ 8,003 | 0.0439% ／ 0.5002% | [遠](frames/wear-wide.png) · [近](frames/wear-on.webp) · [近關](frames/wear-off.webp) |
| 拂灰 | 54,461 | 3.4038% | [開](frames/wipe-on.webp) · [關](frames/wipe-off.webp) |
| 推車急停 | 17,293 | 1.0808% | [開](frames/stop-on.webp) · [關](frames/stop-off.webp) |
| 水輪起動 | 49,606 | 3.1004% | [開](frames/spin-on.webp) · [關](frames/spin-off.webp)。轉穩後開關兩張完全相同 |
| 單獨試畫回路 | 2,632 | 0.1645% | [開](frames/scroll-on.webp) · [關](frames/scroll-off.webp)。試筆頁刻意單獨比較回程主筆，歸渡把這一筆視為必要資訊 |

### 噴點和寬度

| 鏡位 | 1 倍 | 3 倍 | 8 倍 |
| --- | ---: | ---: | ---: |
| [庭院全景](frames/v0-d8.webp) | 0.1488% | 0.2923% | 0.5513% |
| [牆根與柱子](frames/v1-d8.webp) | 0.5033% | 1.0054% | 1.9204% |
| [牆根近看](frames/v5-d8.webp) | 1.7745% | 4.1880% | 8.5911% |

以各鏡位無點綴圖為基準，柱腳固定 95 滴，牆根依序 235、704、1,879 滴。倍率只增加局部密度，重疊與遮罩會影響實際可見面積。四支筆收尾都能回到各自未甩筆畫面，轉鏡再回正也一致。另一次切去水車再返回，窗邊有 1 個像素不同，未落在筆刷區。

| 筆頭 | 半寬、標準、1.65 倍，mm | 固定配置下每次滴數 | 滴點中心在試色卡 Y 軸的標準差，試色卡像素 |
| --- | --- | ---: | --- |
| 硬毛撥刷 | 40.50 ／ 81 ／ 133.65 | 204 | 13.68 ／ 25.39 ／ 37.27 |
| 圓筆 | 23 ／ 46 ／ 75.90 | 113 | 11.37 ／ 16.00 ／ 20.28 |
| 扁刷 | 34.50 ／ 69 ／ 113.85 | 78 | 7.27 ／ 17.30 ／ 30.85 |
| 飽水大筆 | 41 ／ 82 ／ 135.30 | 50 | 20.45 ／ 27.62 ／ 33.51 |

[12 組原始量測](capture/widths.json)和[量測程式](capture/measure_width.gd)。以筆頭幾何橫截面核對標稱尺寸，允許誤差 0.05 mm，固定各自力道、含液、底濕、種子及密度。三種寬度下滴數不變，散布增加。這些數值為遊戲可調的比例，沒有拿實體畫筆作物理校正。

## 畫筆研究與工具包

少水、快行時，毛束之間比較容易露出紙底。提按、速度、紙濕、筆肚與筆尖載墨不等都可改變一筆的形狀。[亞洲藝術博物館的筆法示範](https://education.asianart.org/resources/an-introduction-to-chinese-brushpainting-techniques/)與[館藏局部，尤看 2、3、6、8](https://education.asianart.org/resources/a-visual-vocabulary-of-brushstrokes/)是這次對照的實物參考。遊戲裡分開做扁鬃擦痕、中鋒飛白、側鋒濃淡、濕底破墨。著色器用局部幾何座標、毛束和紙齒資料場近似含水及暈開，沒有模擬整張紙的液體擴散。

《快打旋風 IV》的開發者談到蓄力時用輪廓反光及粒子帶出黑色墨氣。[GAME Watch 技術訪談](https://game.watch.impress.co.jp/docs/series/3dcg/494044.html)。《V》的說法側重像流體的「氣」。[4Gamer 訪談](https://www.4gamer.net/games/283/G028398/20150619133/)。《6》則有街頭塗鴉和鮮豔的色彩飛濺。[Capcom 發表說明](https://news.capcomusa.com/2022/06/02/street-fighter-6-redefines-the-genre-in-2023/)。歸渡借鑑的是短短一瞬表現施力的時機，畫與物件均為本地原創或既有自製資產。

**交付範圍**　 本機工具包有 28 個檔案，包含 20 個安裝到目標專案的執行檔案、同步程式、檢查及說明。`--check` 已比對庭院全部 20 份檔案。從封裝解壓重跑 18 次安裝、比對、衝突、重複安裝、符號連結與打包測試，保留測試專案的 `project.godot`，重打包指紋一致。工具只對指定的素色、不透明靜態網格槽上色。筆跡是每槽一筆可替換的局部印記或附到節點的共面筆帶。單筆長寬比 0.8 至 40。共用模組不含渡亭關卡、選單或任何遊戲的路線資料。

| 項目 | 結果 |
| --- | --- |
| 表面模組 | Compatibility 和 Metal Forward+ 各 83 項通過，含材質還原、未指定面、法線、遮擋與動態噴點。各輸出 21 張圖 |
| 筆跡模組 | 同兩後端各 59 項通過，含連續建立與回收 64 道軌跡，各 27 張圖。Forward+ 混合後筆帶明度肉眼略高，換後端仍應重看顏色 |
| 曾發生的問題 | 兩次早期 Metal 表面測試印出通過後，退出時在著色器快取清理階段異常。調整測試結尾，先隱藏物件、同步並等候再退出，連續三輪和最終封裝檢查均正常退出。沒有證據可斷言引擎問題已根除。歸渡預設採 Compatibility |
| 試筆舊頁 | 水墨介面共 86 項操作檢查，含重播、時間軸、換鏡、存取筆方。更新歸渡後從原始 ZIP 再跑 48 張水墨和 62 張噴濺。和前一包相比，109 張完全相同，僅硬毛刷飛滴圖 7 個像素有差，單一通道最多 2／255 |
| 媒體 | 五段 歸渡、水墨、乾濕對比、噴濺、密度與刷寬 均為 1600 × 1000、30 fps、18.4 秒、無聲。每段 552 幀，逐幀解碼並查時間戳，抽看關鍵幀。另用最終 App 的 PCK 重拍歸渡，552 張 JPEG 全部和編碼前一致。影片是固定步長擷取，沒有用它估算即時幀率 |
| 文件 | [水墨](ink.html)與[噴濺](index.html)有原尺寸無損 WebP 與外部資料。另有兩份單檔 HTML，內嵌 53 張與 34 張無損圖片，影片需另外打開。單檔在加入歸渡前製作，內容為筆法研究 |

## 重現測試

在此目錄用 Bash 執行，預設使用 Mac 的 Godot 4.6.2 路徑。其他安裝位置可設定 `GODOT` 環境變數。若用單獨的專案 ZIP，將 `project` 設為解壓後的專案絕對路徑。`capture` 在這一份研究目錄裡，並未包進執行檔。不要用無頭模式讀取畫面。固定圖形測試會開啟視窗並自行結束。影格目錄必須是空的。為了讓輸入測試可重跑，改鍵設定寫進測試輸出目錄。最後回庭院並再進場時會讀取當地既有設定，建議用預設按鍵。

```bash
engine="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
project="$PWD/study"
checkdir="$(mktemp -d)"
mkdir "$checkdir/inputs" "$checkdir/stills" "$checkdir/pair" "$checkdir/tech"
"$engine" --headless --path "$project" --editor --quit

capture_study() {
  "$engine" --path "$project" --rendering-method gl_compatibility \
    --audio-driver Dummy --resolution 1600x1000 --disable-render-loop \
    --disable-vsync --script "$PWD/capture/$1.gd" -- "$checkdir/$2" "${@:3}"
}
capture_study return_check inputs --test
capture_study return_check stills --proof
capture_study ink_pair pair --stills
capture_study compare_technique tech
"$engine" --path "$project" --headless --script "$PWD/capture/measure_width.gd" -- "$checkdir/widths.json"
printf '%s\n' "$checkdir"
```

`return_check.gd` 的 `--test` 預期 176 項、5 張圖。`--proof` 預期 15 項、44 張圖。若另建空目錄改用 `--film`，會輸出 552 張 JPEG 並檢查 8 個狀態。`ink_pair.gd` 加 `--stills` 會輸出 16 張圖，省略則輸出 552 張 JPEG。`compare_technique.gd` 另出 14 張。試筆按鍵、原有兩套場景的自動取景參數見 [專案說明](study/README.md)。

[檔案指紋](SHA256SUMS.txt)可以在此目錄用 `shasum -a 256 -c SHA256SUMS.txt` 比對。
