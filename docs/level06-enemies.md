# 第六章 · 深渊兵工厂敌人

依据[《拾火者》第六章](story-design.md#第六章-深渊兵工厂--吞光夜炉)制作。场景、数值、模型、动作和攻击实体都在 [addons/ziyuan_level06](../addons/ziyuan_level06/) 下。当前可直接试玩四场战斗。项目正式战役仍到第五关，第六关地图、炉压与伤夜灯台由后续关卡宿主负责。

![铸夜工、炉渣兽、焦铁骑士和裂壳后的吞光夜炉](level06-enemy-evidence/roster.png)

## 试玩

Windows 运行 [PLAY_LEVEL06_ENEMIES.cmd](../PLAY_LEVEL06_ENEMIES.cmd)，或用 Godot 4.7.2 打开 [CombatLab.tscn](../addons/ziyuan_level06/CombatLab.tscn) 按 F6。1–4 选场，Enter 开战或切到下一场，F5 重试，Esc 暂停。WASD 移动，J 攻击，I 切换武器，L 使用技能，Space 闪避，B 查看图鉴。

试炼沿用项目玩家，起始生命 30，无初始护盾。可以查看已保存的图鉴，新增击败记录只保留到离开试炼。金币在换场或重试时清零，试炼不结算正式钱包。

[待战时](level06-enemy-evidence/ready.png)顶部显示当前敌人的名称、剩余生命和最大生命。开战后，敌人头顶同步显示血条，铸夜工未警觉时也可见。暂停仍可从顶部查看生命。击败敌人后血条消失，重试会恢复满血。

## 四种敌人

数值为 [catalog.gd](../addons/ziyuan_level06/catalog.gd) 中的试玩默认值，正式地图可以按房间覆盖生命和伤害。

| 敌人 | ID | 生命 | 移速 | 伤害 | 金币 | 战斗识别和应对 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| 铸夜工 | `night_smith` | 16 | 2.7 | 5 | 30 | 黄铜面罩、装煤背篓、双手投料斗。远处反复倾倒，进入视野内 5.2 米或打伤它后警觉。见它收臂可向侧面闪避。 |
| 炉渣兽 | `slag_beast` | 22 | 3.4 | 5 | 38 | 四足、焦黑分节甲、发光熔隙。缩头收足后沿直线滚动。绕过余火，趁它重新伸爪时反击。 |
| 焦铁骑士 | `charred_knight` | 38 | 3.15 | 6 | 56 | 日蚀甲连接焦红组织。中距离转肩冲撞，近距离左右锻拳交替出击。收招时承受双倍伤害。 |
| 吞光夜炉 | `night_furnace` | 128 | 0 | 7 | 240 | 底座固定，炉口转向。黑火扇射和紫焰回流交替。半血炉壳分开，黑膛露出独眼，加入横向扫射。 |

## 攻击节奏

时间以秒计。前摇最后 45% 锁定方向。近战和飞行物都检查实体碰撞，立柱能截停冲撞、翻滚及黑火。普攻命中保留前后摇，显式控制打断出招并保留收招时间。敌人死亡、失去目标或房间停战会清理所属攻击。

| 招式 | 前摇 | 出手 | 收招 | 判定 |
| --- | ---: | ---: | ---: | --- |
| 扑料 | 0.46 | 0.35 | 0.88 | 加速至每秒 12 米，撞停，单次命中。 |
| 翻斗 | 0.55 | 0.32 | 0.78 | 目标距工匠不足 1.85 米时抬斗，动作中段判定一次。 |
| 熔渣翻滚 | 0.72 | 0.74 | 1.00 | 按实际位移每 0.48 米留一段地火，各段存留 3 秒。同一轨迹共用 0.8 秒伤害间隔，每次 2 点。普通暗处安全。 |
| 炉肩冲撞 | 0.70 | 0.44 | 1.14 | 锁向后直冲，撞到实体即停。 |
| 锻压双击 | 0.64 | 1.02 | 1.22 | 两拳相隔 0.72 秒，分开判定。 |
| 吐黑火 | 0.84 | 0.40 | 1.02 | 一阶段三发，二阶段五发。 |
| 吞火回流 | 0.96 | 1.60 | 1.25 | 炉缝转紫。紫焰若落空会折返，成功命中最多消耗 8 点能量。无敌或格挡拒绝伤害时不扣能量。 |
| 独眼扫炉 | 0.90 | 1.10 | 1.14 | 二阶段独眼横移，依次射出七枚黑火。 |

[地火轨迹](level06-enemy-evidence/hit-slag_beast.png) · [半血露眼](level06-enemy-evidence/eye.png) · [停炉](level06-enemy-evidence/stopped.png) · [图鉴](level06-enemy-evidence/record.png)

## 房间接入

四个独立场景均可挂入关卡。动态刷怪可用 `Catalog.create(id, player)`，或通过 [encounter.gd](../addons/ziyuan_level06/encounter.gd) 生成一组休眠敌人。将遭遇节点挂入世界后传入世界坐标。房间拥有 `get_enemy_spawn_points()` 时也可以调用 `spawn_for_room` 读取 Marker3D。

```gdscript
var encounter := preload("res://addons/ziyuan_level06/encounter.gd").new()
add_child(encounter)
encounter.furnace_stopped.connect(_on_furnace_stopped)
encounter.reward_requested.connect(_on_enemy_reward)
encounter.dialogue_requested.connect(_show_dialogue)
encounter.encounter_cleared.connect(_unlock_room)
if encounter.spawn_roster(player, [{"id": "night_furnace", "position": marker.global_position}], "l6:core"):
    encounter.set_encounter_active(true)
```

- 第五、六关通过 [enemy_encounter.gd](../scenes/dungeon/enemy_encounter.gd) 共用刷怪、目标绑定、击败、清场和奖励转发。第五关仍发送 `crown_shattered`，第六关发送 `furnace_stopped(at)`。宿主用 `reward_requested(source_id, coins)` 结算，来源 ID 由房间前缀和槽位序号组成。
- `dialogue_requested(speaker, text)` 在开战和半血时各发一次。半血保留当前招式的剩余时间。停炉时熄灭炉火、移除碰撞、保留炉体并放出记忆微光。宿主收到停炉事件后可开放检修通道、引导记忆前往灯台，随后播放 `Catalog.DIALOGUE.keeper` 和 `raven`。试炼仅演示字幕和记忆脱离。
- 图鉴用独立模型，战斗对象通过 `died` 接入现有击败记录。模型不生成碰撞、攻击或奖励。焦铁骑士归入精英，吞光夜炉归入首领。

## 验证

在项目根目录使用 Godot 4.7.2。无窗口测试用 `--headless --path . --script` 加下表脚本路径。截图脚本需要图形驱动。

| 脚本 | 检查内容 |
| --- | --- |
| `res://tests/dungeon/test_level06_enemies.gd` | 四个场景、八种招式、掩体、地火、控制、回流、阶段与奖励 |
| `res://tests/dungeon/test_level06_lab.gd` | 真实玩家近战和远程、暂停、切场、死亡、重试及档案隔离 |
| `res://tests/enemy_codex_test.gd` | 首次击败、已知条目、分类与所有模型 |
| `res://tests/enemy_balance_test.gd` | 固定属性与图鉴一致性 |
| `res://tests/dungeon/capture_level06.gd` | 合影、四组动作、半血、停炉和图鉴，输出到 `.godot/level06-preview/` |

正式地图接入后还需结合实际房间尺寸、敌人数量和补给分布复核难度。
