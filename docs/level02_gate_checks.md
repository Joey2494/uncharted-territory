# 第二关《深矿》门禁检查表

从 A 到达平台经 B 分流中庭进入 C 导能回廊。修好导能核心后，北路可以直达 D 共鸣前厅。进入 E 巨蝎大厅还需在 G 岩芯勘验室取样、到 H 岩芯样本库取得 103 号调度单，再回 D 核验道岔。击败巨蝎后，从 F 出口离开。

下表按场景 `Gates` 里的 14 扇门逐一核对。✓ 表示脚本已验证。所有门都做了独立的双向碰撞和开关试验。战斗列写明实际封场的房间，未设战斗的房间只在独立试验中施加临时锁。

| 房间及门名 | 开放条件 | 门扇升起后 | 战斗中 | 清场或解锁后 |
| --- | --- | --- | --- | --- |
| A 到达平台 · `Arrival` | ✓ 开局登记到达 | ✓ 双向畅通 | ✓ A 无战斗 | ✓ 不重复开门 |
| B 分流中庭 · `HubSouth` | ✓ 初始开放 | ✓ 双向畅通 | ✓ B 封锁 | ✓ 原路返回 A |
| B · `HubEast` | ✓ 中庭四敌清除 | ✓ 双向畅通 | ✓ B 封锁 | ✓ 通往 C |
| B · `HubWest` | ✓ 初始开放 | ✓ 双向畅通 | ✓ B 封锁 | ✓ 可先去 G 查看断电原因 |
| B · `HubNorth` | ✓ D 拉回环柄或 H 取得调度单 | ✓ 双向畅通 | ✓ B 封锁 | ✓ 未开回环时保持关闭 |
| C 导能回廊 · `RelayWest` | ✓ 初始开放 | ✓ 双向畅通 | ✓ C 封锁，阻挡剑、法术及蛛丝 | ✓ 原路返回 B |
| C · `RelayNorth` | ✓ 清场后集齐三块残片并接通核心 | ✓ 双向畅通 | ✓ C 封锁 | ✓ 核心未通电仍锁，通电后直达 D |
| D 共鸣前厅 · `AntechamberSouth` | ✓ 初始开放，承接 C 北路 | ✓ 双向畅通 | ✓ D 封锁 | ✓ 可退回 C |
| D · `AntechamberWest` | ✓ 与 B 北门联动 | ✓ 双向畅通 | ✓ D 封锁 | ✓ 回环两端同时放行 |
| D · `AntechamberNorth` | ✓ 清场后持 103 号单，按关、开、关核验 | ✓ 双向畅通 | ✓ D 封锁 | ✓ 缺单或岔位错误仍锁 |
| E 巨蝎大厅 · `BossSouth` | ✓ 初始开放，承接 D 北门 | ✓ 双向畅通 | ✓ E 封锁 | ✓ 可退回 D |
| E 至 F 出口 · `BossNorth` | ✓ 击败巨蝎并确认战后记录 | ✓ 双向畅通 | ✓ E 封锁 | ✓ 进入出口区只结算一次 |
| G 岩芯勘验室 · `Vault` | ✓ 导能后拼合岩芯并取中孔 | ✓ 双向畅通 | ✓ G 无战斗 | ✓ 进入 H，错取可重选 |
| H 岩芯样本库 · `Transfer` | ✓ 核准 14 吨、七天并取得 103 号单 | ✓ 双向畅通 | ✓ H 无战斗 | ✓ 沿调度廊返回 D |

## 复测方法

在项目根目录用 Godot 4.7.2 运行以下脚本。战斗房间在玩家完整入场后落锁，清敌并确认战后记录后解除战斗锁。仍有机关条件的门继续保持关闭。

```powershell
godot --headless --path . --fixed-fps 60 --script res://tests/dungeon/test_mine_playtest.gd
godot --headless --path . --fixed-fps 60 --script res://tests/dungeon/test_level02_integration.gd
godot --headless --path . --fixed-fps 60 --script res://tests/dungeon/test_level02_route_walk.gd
godot --headless --path . --fixed-fps 60 --script res://tests/dungeon/test_campaign_flow.gd
```

- [逐门物理试验](../tests/dungeon/test_mine_playtest.gd)用玩家胶囊与物理射线从两侧检查开关、战斗落锁和清场复开。另在 C 西门两侧互换位置，实际挥剑、发射短杖和蛛丝。
- [门禁与重试](../tests/dungeon/test_level02_integration.gd)检查进入房间的深度、清敌名单、机关前置、战后放行、死亡重试和出口结算。
- [连续行走](../tests/dungeon/test_level02_route_walk.gd)分别覆盖直接推进、先查断电勘验室、经回环取样领奖三条路线。
- [连续战役](../tests/dungeon/test_campaign_flow.gd)检查从第一关进入第二关、调度单缺失、错拨道岔、正确放行和通关衔接。

以上是自动化物理和流程验证。固定时间步仅用于复现动作时序，不能据此推算实际渲染帧率。
