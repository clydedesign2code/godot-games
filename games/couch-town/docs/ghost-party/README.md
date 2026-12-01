# 四人僵尸与附物游魂试作

2026-11-30。原项目主菜单新增 **4 GHOST PARTY**，场景为 [GhostParty.tscn](/Users/clydewang/GITHUB/godot-games/games/couch-town/src/modes/GhostParty.tscn)。Boss 留待后续。

## 开始游戏

1. 打开原项目 [project.godot](/Users/clydewang/GITHUB/godot-games/games/couch-town/project.godot)，运行后按主键盘 **4**，或在编辑器打开上述场景按 **F6**。
2. 每人按自己的互动键或手把 **A**，让对应座位显示 READY。
3. 按 **F5／手把 Start** 开始。未准备的座位会明确标成 AI，因此也可以一个人试或三人加一位 AI。

四支手把按实际设备 ID 分配。两位键盘玩家加两支手把时，先在大厅按 **F4**，把 P1/P2 留给键盘、手把分到 P3/P4，再准备。手把断线会暂停；重新连接后按该槽互动键，或使用该槽键盘恢复。也可以按 F5 让 AI 临时接替。

| 玩家 | 移动 | 互动／搬运／附身 | 攻击／推挤 |
|---|---|---|---|
| P1 | WASD | E | Q |
| P2 | 方向键 | Enter | 右 Shift 或 `/` |
| P3 | IJKL | O | U |
| P4 | 数字键盘 8、4、5、6 | 数字键盘 1 | 数字键盘 7 |
| 每支手把 | 左摇杆／十字键 | A | Y |

**F1／手把 Back** 暂停看说明；**Esc** 返回主菜单。四人共用一个键盘需要数字键盘，也受键盘同时按键能力限制；聚会建议使用手把或混合配置。

## 一场怎么玩

每回合 90 秒，两位人类对两位僵尸。人类互动拿起封印棺，搬进右侧绿色香炉区；三口送达即胜。僵尸攻击搬运者、阻止送达，撑到超时即胜。受伤会放下棺材。

人类有 3 点生命，僵尸有 10 点；死亡立即变成游魂，10 秒后返场。游魂能附身椅子、箱子或无人搬运的棺材，用方向瞄准，再攻击推挤。附身最多 4 秒，推挤前有 0.45 秒方向预警，结束后同一道具冷却 3 秒。活人攻击附身道具可以驱离游魂，打断尚未发出的推挤。游魂不能直接完成送棺目标。

一场四回合，轮换阵营和搭档；每人当人类、僵尸各两回合。胜方玩家各得 1 分，四回合后最高分获胜，平分共享胜利。结算等待 1.2 秒后按 F5／Start 继续。

这些时长、生命与队伍组合是本轮试作默认值，等待真人多人试玩后调整。

## 旧模式修复

- 夜晚道士每人每晚有三次护身，耗尽后会感染；反复上香不能恢复护身或清除感染。
- 墓园改为四穴，AI 朋友返家复活后释放占用，消除埋葬容量不足。
- 房间模式的棺材永久封印，清过的房间保持清场状态；其他模式保留破棺。
- 第一剑解除符咒定身，随后两秒不能再次贴符；十刀击倒保留。
- 菜单方向键一次只移动一项，四个手把槽都能导航。
- NightSmoke 等待真实返家计时结束再退出，消除未完成计时器产生的退出警告。

## 验证范围

Godot 4.6.2 Compatibility。统一入口 [run_all.sh](/Users/clydewang/GITHUB/godot-games/games/couch-town/tests/run_all.sh) 包含原有八套及 RegressionSmoke、InputSmoke、PartyEntitySmoke、PartySmoke。最终结果见同目录的 [validation.json](/Users/clydewang/GITHUB/godot-games/games/couch-town/docs/ghost-party/validation.json)，详细日志保存在 `logs/`。

新增测试使用真实键盘和手把事件，覆盖非连续设备 ID、四槽同时操作、完整搬运路线、死亡附物、独占附身、推挤预警与反制、自然十秒返场、自然九十秒超时、四回合积分和平局、断线暂停及恢复。战斗诊断会布置角色位置；搬运路线没有途中传送。另有四个 AI 连续跑完整场，出现了两种胜利。

原生画面已检查。尚未进行四位真人与四支实体手把的聚会试玩，操作手感、声音与平衡不以自动测试代替。

## 原生画面

![四人大厅与输入配置](/Users/clydewang/GITHUB/godot-games/games/couch-town/docs/ghost-party/evidence/party_lobby.png)

![四人试作与搬运目标](/Users/clydewang/GITHUB/godot-games/games/couch-town/docs/ghost-party/evidence/party_play.png)

![游魂附身与推挤预警](/Users/clydewang/GITHUB/godot-games/games/couch-town/docs/ghost-party/evidence/party_possession.png)

![暂停操作说明](/Users/clydewang/GITHUB/godot-games/games/couch-town/docs/ghost-party/evidence/party_help.png)
