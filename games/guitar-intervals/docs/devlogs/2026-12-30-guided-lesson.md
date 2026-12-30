# 第一課，從雙音到三和弦

[開啟這次發布的網頁版](https://clydedesign2code.github.io/godot-games/guitar-intervals/?v=e8b120f96a383f17#guide) · [教學設計](../LEARNING_PATH.md)

選「引導學習」從 C 和 E 開始。先用固定的根音聽三度，再加入五度。三個步驟隨時可換，查和弦仍是首頁。第三步移到 D 讓學習者試著自己找音，不限時、不計分，找齊後保留位置供真琴對照。

| 123 弦上的 C 和 E | 加入 G，保留原本兩個位置 |
|---|---|
| ![根音和大三度](../visual_polish/2026-12-30_guided-lesson_C-E.png) | ![原位 C 大三和弦](../visual_polish/2026-12-30_guided-lesson_C-E-G.png) |

## 實作

- `src/trainer/guided_lesson.gd` 使用既有指板、弦組圖示、手指配置與撥弦合成器。按圓點或音名可單聽，也可逐音示範或同時播放。換步驟、換弦、靜音或離開時中止上一段示範。
- `src/theory/inversion_theory.gd` 集中處理課程和影片琶音共用的原位指法。第 1 步取同一指法的前兩音，換大小三度只移中間聲部。每個弦組同時考慮 C 和 D 的品位，縮放指板時保留可比較的範圍。
- `src/trainer/trainer.gd` 新增 `#guide`，保留影片入口 `#lesson`。網頁匯出清單登記新腳本，分頁圖示沿用指板三個音的顏色。

## 驗收

- Godot 4.6.2，執行 `godot --path . --script res://tests/test_guided_lesson.gd -- --capture-dir=/tmp/guitar-lesson`。圖形模式 3,912 項檢查通過，涵蓋四個弦組、C／Cm／D／Dm 的弦品與實際音高、轉向、點按、切頁和音訊。修正小螢幕切換三度造成的指板位移及橫向底部按鍵裁切。
- 原有指板、音程、和弦、指法、教學影片和音訊回歸測試通過。影片琶音涵蓋 12 個根音、兩種三和弦與四個弦組。
- 網頁版用 Chromium 觸控模式檢查三步驟、切換弦組、空弦單音及三個入口。從 Web Audio 輸出量測 C–E、C–E♭、C、Cm 與逐音播放。123 和 234 弦的 C 大三和弦為 MIDI 60、64、67，345 和 456 為 48、52、55。
- iPad Air 11 吋模擬器的 Safari 檢查換弦、大小三度、加五度、逐音播放、空弦、移調找音與錯誤提示。GitHub Pages 已核對公開入口、版本標記、資料檔及 WebAssembly 回應。
- iPad 實機喇叭、實體吉他手感和初學者能否隔天自行移調，仍待真人測試。
