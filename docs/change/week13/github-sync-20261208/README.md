# 2026-12-08 GitHub 主线合并到本地

日期：2026-12-08（北京时间）。目标：把 GitHub 本周新提交接入当前本地工程，并保留此前确认的 Week13 武器规则。

## 来源与保存点

- 仓库：[Joey2494/uncharted-territory](https://github.com/Joey2494/uncharted-territory)。合并目标为远端 `main`，不是逐个合入尚未合并的功能分支。
- 拉取并合入的主线版本：[9625cb28572d539f283f90d7b4838c7ce60416e4](https://github.com/Joey2494/uncharted-territory/commit/9625cb28572d539f283f90d7b4838c7ce60416e4)。最新主线提交时间为 12 月 8 日 17:38（北京时间）。
- 本地分支：`codex/week12-team-integration`。操作前 HEAD 为 `2ab4602`，另有以 `916eaa5` 为另一父版本的旧合并未结束，索引有 5 个冲突项；这些工作区文件已无冲突标记。
- 先把全部本地已修改及未跟踪文件、删除清单、原索引与合并元数据备份到 `.review/week13-pre-github-merge-20261208/`。清单含 634 项、现存文件共 132989763 字节，并保存 SHA-256。备份为本机恢复用途，不进入版本库。
- 保留当前工作区成果后，完成旧合并，形成保存点 `3aa172f`（父版本 `2ab4602`、`916eaa5`）；旧打包文件 `week12.zip` 保持原样，未加入提交。
- 随后执行 `git merge --no-ff --no-commit origin/main`，解决冲突、验证后提交本地合并。本次没有推送、修改 GitHub PR、更新本地 `main` 或重新导出 EXE。

完整新增可达提交共 64 个，包含旧本地分支缺失的前置依赖，见 [incoming-commits.txt](incoming-commits.txt)。本周主要来源如下：

| 来源 | 主线合并版本 | 接入内容 |
| --- | --- | --- |
| [PR #30](https://github.com/Joey2494/uncharted-territory/pull/30) | `68a0912` | 第五关敌人、图鉴及战役战斗平衡 |
| [PR #31](https://github.com/Joey2494/uncharted-territory/pull/31) | `1ca92c6` | 四属性升级、攻击成长、角色头顶生命/法力条与死亡复活同步、金币显示 |
| [PR #29](https://github.com/Joey2494/uncharted-territory/pull/29) | `ddf8a50` | 六幕序章及藏宝图选关 |
| [PR #32](https://github.com/Joey2494/uncharted-territory/pull/32) | `9625cb2` | 《拾火者》剧情、首领对白、第五关沉没王城与路线机关、字幕自语 |

同时包含此前主线 PR #25–#28 的关卡、发布基线及防卡住等依赖。

## 冲突处理与本地规则

本次新合并有 81 个冲突文件，其中 11 个在两侧版本间仅有空白差异。逐文件结果见 [conflict-resolutions.json](conflict-resolutions.json)。

- 地图、剧情、序章、成长界面、存档、图鉴、敌人及配套测试采用最新主线版本，避免旧整合内容覆盖本周功能。
- `weapon_catalog.gd` 和 `character_catalog.gd` 保留本地 Week13 的数值与说明：双枪每发只扣 1 枚弹药、各等级耗蓝 0；六把远程基础射程依次为手枪 8、卡宾枪 9、练习魔杖 6、引火 7、符文 7、寒晶 7 米；手枪与练习魔杖满级分别为 9、7 米。
- `upgrade_rules.gd` 保留主线新增的攻击属性、费用及标签，同时应用本地三级射程和卡宾枪零耗蓝规则。
- `character_ability.gd` 同时保留主线的移动/闪避打断静止整备计时，以及本地的“再次成功攻击后才能重新整备”。移动本身不会重新允许整备；强化消耗后立即隐藏头顶提示，持续闲置不循环刷提示。
- 自动合并曾保留旧 `project.godot` 的系统语音配置。剧情测试发现后移除，恢复主线的字幕自语规则。
- 最新主线的四关武器测试仍断言卡宾枪耗蓝。将这两项断言改为验证零蓝射击只扣 1 弹、冷却拒绝射击时不扣资源。
- 导入生成的 Week13 测试 UID 一并保留；本轮新生成的第五关证据截图 `.import` 属本机导入缓存，不纳入合并提交。

核对全部运行代码与主线的非空白差异后，仅剩上述四个 Week13 武器/角色配置与能力文件；其余运行代码已与主线内容一致。本地历史文档、测试和证据仍保留在保存点与工作树中。

## 验证结果

Godot 4.7.2，测试通过进程内 `APPDATA` 指向 `.review/sync-*` 隔离存档。以下 10 组共 **809 项检查通过，0 失败**，退出码均为 0。

| 检查 | 通过数 | 日志 |
| --- | ---: | --- |
| Week13 射程、双枪耗蓝与整备规则 | 56 | [character_week13_test.log](character_week13_test.log) |
| 四属性升级和交易界面 | 34 | [character_growth_tests.log](character_growth_tests.log) |
| 头顶状态条死亡、复活、结算同步 | 37 | [overhead_lifecycle_tests.log](overhead_lifecycle_tests.log) |
| 新旧档案序章入口 | 11 | [prologue_entry_tests.log](prologue_entry_tests.log) |
| 藏宝图选关 | 45 | [treasure_map_tests.log](treasure_map_tests.log) |
| 第五关敌人 | 157 | [test_level05_enemies.log](test_level05_enemies.log) |
| 既有武器、换弹和补给 | 118 | [weapon_week11_test.log](weapon_week11_test.log) |
| 四个正式关卡武器接入 | 100 | [weapon_campaign_test-final.log](weapon_campaign_test-final.log) |
| 战役剧情与取景 | 140 | [test_campaign_story-final.log](test_campaign_story-final.log) |
| 第五关从菜单进入、东/西两路线、机关及结算 | 111 | [test_level05_campaign.log](test_level05_campaign.log) |

编辑器导入退出码 0，无脚本解析错误，见 [import.log](import.log)；导入启动时存在一条编辑器 Safe save 权限提示。部分测试退出有既有 ObjectDB 实例清理警告。第五关流程测试使用实际移动和交互，清敌通过伤害接口加速；不代表真人完整战斗及导出版本验收。

首次回归的两项卡宾枪旧断言失败、系统语音配置一项失败均已修正；初次日志保留在 `weapon_campaign_test.log`、`test_campaign_story.log`，最终复验以上表 `*-final.log` 为准。

## 复验方式

```powershell
$env:APPDATA = "$PWD/.review/week13-sync-manual"
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
& 'D:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script 'res://tests/character_week13_test.gd'
```

其他测试脚本与上表日志同名：成长、头顶状态条、序章、藏宝图位于 `tests/scenes/`，第五关和剧情测试位于 `tests/dungeon/`，其余位于 `tests/`。
