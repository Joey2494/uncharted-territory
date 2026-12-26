# Week13：枪械消耗、远程射程与整备提示

2026-12-09：[10af9f8 序章衔接与 Enter 跳过的本地整合及 PR #37 待审状态](sync-10af9f8-local-20261209.md)。

最新发布：[PR #36 状态与 True-my-world-eye 审查记录](publish-formal-20261209.md)，本次不上传测试文件。

2026-12-08 最新：[PR #35 击败解锁图鉴整合到本地](github-sync-pr35-20261208/README.md)，保留[正式第五关直接开放](level05-formal-20261208/README.md)及全部本地改动。

2026-12-08 后续：[第五关无第四关通关前置，首页移除直达体验入口](level05-open-20261208/README.md)。

2026-12-08 核验：[四角色八把武器自动锁敌检查](auto-aim-check-20261208/README.md)，相关回归 191 项通过，未发现漏接。

2026-12-08 后续：[法师 L 法阵支持方向键瞄准](astra-aim-20261208/README.md)。

2026-12-08 后续：[双枪专用弹药与 Knight 耗蓝调整](ammo-mana-20261208/README.md)。

2026-12-08 界面调整：[角色细血蓝条与技能按键统一](ui-compact-20261208/README.md)。本轮发布见 [Week13 发布记录](../week13-release.md)。

2026-12-08 后续：[GitHub 主线合并记录](github-sync-20261208/README.md)，包含本周 PR #29–#32、冲突处理清单和 809 项回归结果。

日期：2026-12-03（北京时间）。本次修改保留在当前工作区，未提交、未推送、未重新导出 EXE。此前 Week12 文档中的射程、线圈枪耗蓝及整备循环为历史规则，以本记录为准。

## 第二个角色 Lan：双枪只耗子弹

用户确认：制式手枪和线圈卡宾枪都不消耗法力，只消耗子弹。

- 手枪维持每发耗蓝 0；线圈卡宾枪由基础 10、满级 9 改为所有等级耗蓝 0。零法力仍可射击，每次成功射击只扣当前弹匣 1 发。
- 移除卡宾枪三级升级的耗蓝覆盖，保留弹匣、伤害及换弹升级，并同步三级升级说明。缺弹、攻击间隔和换弹规则继续生效。
- 角色介绍及被动详情说明双枪不耗法力。

## 第四个角色 Astra 与全部远程武器射程

本次通过缩短两把法杖射程削弱 Astra，其他角色的远程武器也同步缩短。单位为米；Lv1/Lv2 的射程与基础一致。

| 角色 | 武器 | 原基础 → 当前基础 | 原 Lv3 → 当前 Lv3 |
| --- | --- | --- | --- |
| Knight | 符文短杖 | 10 → 7 | 10 → 7 |
| Lan | 制式手枪 | 12 → 8 | 13 → 9 |
| Lan | 线圈卡宾枪 | 14 → 9 | 14 → 9 |
| Iron | 寒晶短杖 | 10 → 7 | 10 → 7 |
| Astra | 练习魔杖 | 11 → 6 | 12 → 7 |
| Astra | 引火法杖 | 11 → 7 | 11 → 7 |

自动锁敌和弹丸实际飞行距离均读取升级后的同一份武器配置。手枪和练习魔杖三级升级仍各增加 1 米，但不会覆盖回旧射程。角色武器详情、HUD 和升级预览读取同一数据；三级升级文字也已同步。两把近战短剑保留 2.2 米 / Lv3 2.5 米。

## “整备完成”频繁出现

原因：原逻辑只检查停火时长、强化到期和六秒冷却；持续站立也会每六秒重新获得强化并发出提示。

- 保留开局停火 1.5 秒后首次整备；每次整备后，必须再次成功攻击，才允许下一次整备。强化到期和冷却结束本身不会重新触发。
- 保留强化持续 5 秒、两次获得至少间隔 6 秒、下一发卡宾枪伤害 +1、手枪不消耗已有强化的规则。
- 消耗强化后立即隐藏头顶提示；角色说明同步解释重新整备条件。

## 修改文件

- `scenes/weapons/weapon_catalog.gd`：六把远程武器基础射程、卡宾枪耗蓝。
- `scripts/integration/upgrade_rules.gd`：三级射程与卡宾枪升级规则及说明。
- `scenes/player/character_ability.gd`：攻击后允许再次整备，消耗强化时立即隐藏提示。
- `scenes/player/character_catalog.gd`：双枪消耗与整备说明。
- `tests/character_week13_test.gd`：本周专项回归。
- `tests/weapon_week11_test.gd`、`tests/upgrade_week12_test.gd`：更新旧卡宾枪耗蓝断言，其他既有本地改动保留。

## 验证

Godot 4.7.2，所有下列测试退出码均为 0。本周及升级专项使用 `.review/` 内独立档案；其他回归通过进程内 `APPDATA` 指向 `.review/week13-user-*` 隔离玩家数据。

| 检查 | 结果 | 日志 |
| --- | --- | --- |
| Week13 专项：六把武器 Lv0–Lv3 射程、双枪零蓝射击与弹药、整备到期不循环、攻击后重新整备和冷却 | 56 项，0 失败 | [character-week13.log](character-week13.log) |
| 武器规则、换弹与补给 | 118 项，0 失败 | [weapons.log](weapons.log) |
| 永久升级与实际消耗 | 229 项，0 失败 | [upgrades.log](upgrades.log) |
| 四角色射程边界、实际锁敌命中、闪避和生命回归 | 191 项，0 失败 | [range-and-character.log](range-and-character.log) |
| 四个正式关卡的武器与补给接入 | 100 项，0 失败 | [campaign.log](campaign.log) |

合计 694 项检查通过，0 失败。针对本次涉及的既有文件执行 `git diff --check`，通过。

复验命令（项目根目录，先设置隔离的 `APPDATA`；`<test>` 替换为上表对应脚本）：

```powershell
$env:APPDATA = "$PWD/.review/week13-user-manual"
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
& 'D:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script 'res://tests/<test>.gd'
```

测试脚本分别为 `character_week13_test`、`weapon_week11_test`、`upgrade_week12_test`、`character_week12_test`、`weapon_campaign_test`。本次未进行手动四关通关或视觉试玩。
