# 2026-12-17 · 查和弦的版面：單排指板與整條琴頸總覽

## 起因

使用者表示測驗是最不重要的部分，查和弦用得比查音程多。Claude 試玩 2026-11-30 發布的網頁版後，指出查和弦在電腦與 iPad 上的三個問題：直立 iPad 把指板拆成兩排、指法常落在要往下捲的第二排；「兩者」的兩行標示與手指名稱太小；測驗用的按鈕擠在指板上方。使用者同意調整（「好，開始做查和弦的版面調整」）。調整項目與細節由 Claude 提出。

## 做法

- `fretboard.gd` 新增可選的「品格視窗」：`set_fret_window(enabled, focus, center)`。啟用後只畫一排。放得下 15 品（每品至少 50 px）就顯示整條琴頸；放不下時以每品 64 px 計算能畫幾品，視窗跟著 `focus`（目前指法）置中，含空弦的指法保留琴頭。`center` 大於 0 時改以指定的品為中心。視窗不從第 1 品開始時，左側改畫 46 px 的弦號欄，不畫琴頭。
- 新增 `neck_overview.gd`：60 px 高的整條琴頸總覽，畫出指板顯示的範圍與目前指法，點或拖移送出 `fret_picked`。只有指板沒顯示整條琴頸時才出現。
- 圓點半徑由 `_dot_radius()` 依指板高度與品寬算出（14–26 px），圓點內的字、手指名稱、發聲白圈、錯因標示都跟著同一個半徑。第一弦上方的留白與品號位置隨半徑調整，圓點與白圈不蓋到品號。其他模式的指板高度沒變，半徑仍約 18 px。
- `inversion_practice.gd` 重排控制列，並依視窗剩下的高度設定指板高度（290–400 px）：先試著讓下方的「自我練習」列一起留在畫面內，指板會小於 340 px 時改成只保證換指法與標示切換留在畫面內。
- 只有「查閱且顯示指法」時啟用品格視窗。作答中與遮住位置時回到整條琴頸，避免畫面範圍洩漏答案。

## 取捨

2026-11-30 的 `c66d4f9` 讓查和弦的整條琴頸每個位置都能直接點來試聽。直立 iPad 改成單排後，離指法較遠的品要先點一下總覽。電腦與橫放的 iPad 不受影響。這個取捨尚待使用者確認。

## 踩到的坑

把「指板高度」接到 `item_rect_changed` 時，高度的計算用了指板下方控制列的畫面位置。指板變高會把控制列往下推，位置一變又觸發重算，Godot 以 `Message queue out of memory`（`Container::_sort_children`）結束。改成只用不受指板高度影響的量（指板頂端位置、下方各列自己的高度、視窗高度），一次就收斂。

## 驗證

Godot 4.6.2、GDScript、macOS。14 個測試檔全部 0 失敗、日誌無 ERROR：

- `test_board_layout.gd`：headless 997 項、圖形模式 1001 項。新增單排視窗的範圍、命中、空弦指法、總覽換位置、圓點放大、離開視窗後回到分行。
- `test_inversion_practice.gd`：headless 494 項、圖形模式 503 項。新增三種尺寸 × 三個和弦狀態的版面檢查，以及總覽點選、換指法後回到指法、遮住時回到整條琴頸。
- 其餘：`test_runner`、`test_inversion_theory`、`test_guitar_fingering`、`test_multiselect`、`test_exercise_panel`、`test_shell_chords`、`test_sus_chords`、三個教學連結測試、`test_voice`、`test_voice_flow`（後兩者先以 `tools/build_voice_macos.sh` 建立本機語音元件）。

改前改後對照圖六組在 `docs/visual_polish/`，紀錄在 `docs/VISUAL_POLISH.md`。

尚未驗證：iPad 實機、Safari、網頁版（未重新發布）。

## 追加：使用者的兩個回覆

- 直立 iPad 的取捨：使用者回覆「保留新的」，單排指板與總覽維持。
- 使用者說「其實我也很不喜歡這個琴頭」。`fretboard.gd` 移除 `_draw_headstock()`，`_nut_x()` 改成固定的弦名欄寬（`size.x * 0.1`，56–70 px），空弦格對齊在 `_open_x()`；有圓點的空弦不再寫弦名（`_shows_dot()`）。圓點半徑另受欄寬限制，空弦的圓點與外圈不會壓到琴枕。換成什麼樣子是 Claude 的判斷；使用者 2026-12-18 回覆「Keep plain column」，確定保留。
- 驗證：14 個測試檔 headless 全部 0 失敗（`test_board_layout` 1034 項）。`test_multiselect` 的項數每次不同（隨機出題），不是漏測。

## 追加：2026-12-18 發布網頁版，補上漏列的腳本

使用者回覆「Publish it」，同意把新版面發布到公開的網頁版。

- 依 README 的流程先用 `tools/build_web.sh` 匯出，在本機瀏覽器開啟後才發布。第一次開啟時遊戲沒有畫面，console 顯示 `Parse Error: Preload file "res://src/fretboard/neck_overview.gd" does not exist`。
- 原因：Web 預設用 `export_filter="resources"`，`export_files` 是手動列出的清單（`export_presets.cfg` 裡有註解：4.6.2 的依賴掃描不追 GDScript 的 `preload`）。提交 `fa3686c` 新增了 `neck_overview.gd`，卻沒有加進清單。匯出本身 exit 0、日誌沒有錯誤行，14 個原生測試也都通過，只有在瀏覽器裡才看得出來。
- 修正：把 `res://src/fretboard/neck_overview.gd` 加進 `export_files`。`tools/build_web.sh` 匯出前先比對 `src/` 下的腳本、場景與清單，漏列就停止並指出檔案（用一個暫時的假腳本確認過：會停，而且不寫出任何檔案）。README 的「發布測試版」補上這條規則。
- 本機瀏覽器測試（修正後的匯出）：1024 × 768、768 × 1024、375 × 812、1360 × 900 四種尺寸；查和弦的單排指板、點總覽換位置、換指法後回到指法、Cm7 四弦加「兩者」與手指名稱、查音程、練習分頁。console 沒有新的錯誤。
- 發布：`publish_web.py --build-dir build/web`，推到 `gh-pages` 的 `0e5846d`，版本 `5ea085c5572e6c1b`；腳本核對了公開入口的版本、資料檔雜湊與 WebAssembly 回應。之後另外在瀏覽器打開公開網址（有、沒有 `?v=` 兩種），768 × 1024 下是新版面，點總覽與切換標示正常，console 沒有錯誤。
- 發布的檔案是 `fa3686c` 加上這裡記的匯出清單修正。仍未驗證：iPad 實機與 Safari。
