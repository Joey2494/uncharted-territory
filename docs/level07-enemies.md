# 第七章 · 夜之层敌人

依据[《拾火者》第七章](story-design.md#第七章-夜之层--晦)制作。四场战斗可以独立试玩。正式第七关现已沿用既有三灯、会面、碎火休养、与黎传信和和解结局流程，并使用这一套完整的晦与噬光者造型；正式关卡的敌人名单与数值保持原样。终局空间及视觉接入见[夜之层美术说明](level07_art.md)。

![无面影、噬光者、影主和晦的 Godot 模型](level07-enemy-evidence/roster.png)

## 开始试炼

双击 [PLAY_LEVEL07_ENEMIES.cmd](../PLAY_LEVEL07_ENEMIES.cmd)，或用 Godot 4.7.2 打开 [CombatLab.tscn](../addons/ziyuan_level07/CombatLab.tscn) 按 F6。按 1–4 选场，Enter 开战。想先体验抢光，按 4 再按 T。

- WASD 移动，J 攻击，I 切换武器，L 使用技能，Space 闪避，E 重燃附近的古灯。
- Esc 暂停，F5 重试，B 查看[图鉴](level07-enemy-evidence/record.png)。顶部显示敌人名称、当前生命、最大生命和红色血条。交战后，敌人头顶同步显示数值和血条，精英及首领带金边。
- 试炼玩家初始生命 30。金币换场清零，击败记录在关闭试炼后清除。试炼可以读取已有图鉴，不写入战役钱包或通关记录。

## 从动作识别攻击

第六章以黄铜、熔隙和厚甲为主。第七章以墨蓝剪影、冷白轮廓和半空飘动的衣袖表现伤夜。三座灯台用暖金色标出庇护范围。地面静止的蓝黑纹路可以安全停留，紫色流纹表示侵蚀。下表的生命、单次直接伤害、移速及奖励取自 [catalog.gd](../addons/ziyuan_level07/catalog.gd)。

| 敌人及实机画面 | 生命 | 伤害 | 移速 | 金币 | 攻击与应对 |
| --- | ---: | ---: | ---: | ---: | --- |
| [无面影](level07-enemy-evidence/faceless_shade.png) | 19 | 5 | 4.15 | 36 | 空白面孔、下垂长臂。斜步逼近，贴身抬脸咬合，稍远时前扑撕咬。等它锁定方向，再横移反击。 |
| [噬光者](level07-enemy-evidence/wind-light_devourer.png) | 24 | 5 | 4.45 | 46 | 优先扑向最近可见的亮灯。合翼蓄力 1.35 秒，期间命中可救灯。蚀光或收招时挨打会侧飞 0.24 秒，转向玩家俯冲一次，再回去寻灯。连续普攻不会重置反扑。若玩家躲远，追击 1.25 秒后重新寻灯。熄灯会留下紫潮。 |
| [影主 · 精英](level07-enemy-evidence/shadow_elder.png) | 44 | 6 | 2.85 | 68 | 长须与垂袖围成老者轮廓。它抽走玩家的影子，半秒后驱使影子沿原路反扑。另一招从双袖送出两道弧光，交汇在玩家先前的位置。 |
| [晦 · 首领](level07-enemy-evidence/hui.png) | 152 | 7 | 0 | 300 | 星环、鹿角、亮眼与夜心。第一阶段交替释放五束星流和七发弦月横扫。第二阶段外壳裂开，加入从两翼包抄、正面齐射、再从两翼合拢的千影归潮。冰棱能挡住飞行攻击。 |

## 晦的抢光

![半血后的实战视角，南灯残影可被单独攻击](level07-enemy-evidence/seized.png)

1. 试炼从三灯齐亮开始。晦的外壳降至 76 点时，旧星流消散，西灯、东灯熄灭，南灯被残影遮住。一次大伤害也会停在阶段分界。
2. 黑潮中有 4.5 秒护火时间，耗尽后每秒造成 2 点侵蚀伤害。离开紫潮可恢复护火，回到灯下恢复更快。灯光只负责抵御侵蚀，仍需躲避直接攻击。
3. 先击散南灯上方 4 点生命的残影，再到暗灯 2.1 米内按 E。[恢复一盏灯](level07-enemy-evidence/relit.png)就有局部庇护。三灯齐亮后黑潮消退，晦的外壳受到双倍伤害。残影不发金币，也不占图鉴。
4. 外壳生命归零后[晦停手并打开夜心](level07-enemy-evidence/truce.png)。战斗停止、伤夜退去，保留晦的形体并播放和解对白。奖励只结算一次。

## 接入房间

- 将 [encounter.gd](../addons/ziyuan_level07/encounter.gd) 实例放在房间中心。默认创建 [NightField](../addons/ziyuan_level07/night_field.gd)，三个灯位按西、东、南使用局部坐标。需要自定义时，在入树前指定房间内的 `field` 和三个 `anchors`。
- 用 `spawn_roster(player, roster, source_id)` 生成敌人。每个配置提供 `id`、世界坐标 `position`，也可覆盖 `hp` 与 `damage`。ID 依次为 `faceless_shade`、`light_devourer`、`shadow_elder`、`hui`。有出生点的房间也可调用 `spawn_for_room`。
- 新一批敌人会重置三灯。若宿主需要缺灯开局，在生成后将 `field.active` 设为真，调用 `field.extinguish(index)` 设置暗灯，再调用 `set_encounter_active(true)`。晦在缺灯时隐藏，第三灯接通后自动现形。将交互键绑定到 `field.relight()`，T 键仅用于独立试炼。
- 监听 `dialogue_requested`、`reward_requested`、`shell_broken` 和 `encounter_cleared`。正式关卡由宿主处理剧情和存档。离开时调用 `clear_encounter()` 清理残影、星流和灯台状态。

## 验证

在项目根目录运行以下 Godot 脚本。前两项覆盖九种招式、阶段切换、实际玩家近战与远程命中、灯台、血条、暂停、重试和临时图鉴。最后一项用图形窗口检查四场战斗的两处血条像素，并输出模型及战斗画面至 `.godot/level07-preview/`。

```powershell
godot --headless --path . --fixed-fps 60 --script res://tests/dungeon/test_level07_enemies.gd
godot --headless --path . --fixed-fps 60 --script res://tests/dungeon/test_level07_lab.gd
godot --path . --windowed --fixed-fps 60 --script res://tests/dungeon/capture_level07.gd
```
