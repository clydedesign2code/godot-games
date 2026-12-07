# 銀河城地圖產生器的成品

這裡放地圖產生器跑出來的成品，方便在專案裡直接看和取用。產生器本身在共用技能 `.agents/skills/metroidvania-map-design/`（合併後才會出現在這裡的 submodule）。

這些是通用的灰盒地圖，不屬於任何一款遊戲的正式設計。各遊戲自己的地圖設計放在該遊戲自己的 `docs/`。

## 每一批有什麼

每個資料夾是一批，以日期命名。每個種子（seed）有三個檔：

| 檔案 | 內容 |
| --- | --- |
| `seed-XXX-map.png` | 有說明的地圖：地形、移動方式的名稱、門與開關、捷徑，右邊是圖例 |
| `seed-XXX-terrain.json` | 格子資料：`rows` 是地形，另有 `mechanisms`（移動方式）、`gates`（門、開關、捷徑）、`markers`、`report` |
| `seed-XXX-world.json` | 排房間的結果：空間、畫面、門口、區域 |

`rows` 的符號：`.` 岩石，`o` 空間，`-` 可從下面跳上去的平台，`H` 可上可下的移動方式，`^` 只能往上的移動方式，`=` 會動的平台，`D` 開關門，`s` 踩踏開關，`d` 單向門，`h` 還沒踢下來的梯子。

## 2026-12-07

- 可以操作角色試玩的 Godot 4 灰盒：`graybox-seed-012/`、`graybox-seed-007/`（兩個資料夾也打包成 `godot-graybox.zip`）。用 Godot 4 開資料夾裡的 `project.godot`，編輯器載入後遊戲會自己開始（`addons/graybox_autoplay` 外掛；不要就刪掉這個資料夾），F5 可重開。
- 操作：方向鍵或 WASD 移動，空白鍵跳，上下鍵爬梯，M 看全圖，R 回起點，H 顯示隱藏牆。
- 地圖新增隱藏牆：看起來是牆、其實走得過去，後面是放獎勵的小房間，或是一條捷徑。檢查時把隱藏牆都當實心牆，所以不找也能走完。
- 檢查：Godot 4.6.2 無畫面自動測試通過（能載入、站穩、走、跳）。還沒有人完整走過一遍；會動的平台目前是固定木板；角色手感是通用估計值，不是任何一款遊戲的。

## 2026-12-06

- 四張地圖：seed 007、009、010、012。各約 25 個畫面、5 個區域，一個畫面 1280×720，一格 40px。
- 做法：先選移動方式（梯子、電梯、彈力墊、風柱等），再挖出它需要的地形。繞一圈回來的連接做成可解鎖的捷徑：從上面踢下來的梯子、只能從另一側打開的門、踩踏開關的門。
- 檢查：四張都通過「每個畫面走得到也回得來」的格子估算，而且是在所有門和捷徑都關著的情況下通過。這不是引擎實測，還沒有在 Godot 裡跑過。
- 角色能力假設：跳高 2 格、跳遠 3 格、身高 3 格。
- 兩張放大圖：`closeup-kick-down-ladder.png`、`closeup-gate-and-step-switch.png`。

## 重新產生

```
python3 scripts/plan_world.py examples/five-region.json out --seeds 1-16 --top 6
python3 scripts/carve_terrain.py out/seed-*/world.json --px 8 --lang zh
python3 scripts/export_godot.py out/seed-012/terrain.json --out graybox-seed-012
```
