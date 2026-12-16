# 2026-12-16 远程主线同步与本地整合

## 版本与范围

- 仓库：`Joey2494/uncharted-territory`，获取远程 `origin/main`。
- 当前本地分支：`codex/week12-team-integration`。
- 合并前：`24f03dc61eea9236c5d273aab57195726ac00b96`。
- 本次远程版本：`d52fdb12477e60336434c642e0a38801d3ab7b10`，PR #40。
- 本地合并提交：`25fccbcc8e8f48ae2fb8c6b2bacefc855c56ea89`，双亲为合并前版本与本次远程版本。已确认远程 main 是本地 HEAD 的祖先。
- 纳入 17 个此前不在当前分支中的远程提交；与第一父版本比较，214 个文件变化。原有本地提交历史继续保留。

## 合入内容

1. PR #37：序章衔接、预加载与 Enter 跳过发布历史；此前本地已整合原实现，本次接入正式主线历史。
2. PR #38：六、七关敌人试炼、敌人模型和图鉴条目，噬光者受击停滞修复。
3. PR #39：第五关改为留影送火，首次送达决定祭灯侧；正式接入第六关深渊兵工厂、第七关夜之层、停炉返程、三灯与和解结局；扩大七关战斗区；战后手记确认后解除封锁；统一 29 类图鉴、旧档别名和实战记录。
4. PR #40：统一藏宝图及迷雾显示，将 FoundryArt、SanctumArt 接到正式六、七关 World 场景；保留团队玩法、玩家、镜头、界面和存档逻辑。

## 冲突处理

运行文件的三处冲突包含 CRLF/LF 差异。忽略换行逐行比较后采用新主线版本：

- `scenes/dungeon/components/combat_room_encounter.gd`：通过 `after_battle` 回调，在确认读物后释放战斗门；停止的战局不重新开门。
- `scenes/dungeon/dungeon_map.gd`：以出口门 `opening_started` 信号启动出口状态，使用新版中庭提示。
- `scenes/ui/enemy_health_label_3d.gd`：保留 `show_before_aggro`、可调条高和归零立即隐藏。

恢复原本地修改时，两份测试发生冲突：

- `tests/dungeon/test_level05_campaign.gd`：保留新主线送火流程、战后确认和六关衔接，以及本地正式入口、已知敌人不重复提示的检查。复活使用新主线的“原数量减一”断言，替代旧的“数量归零”断言。
- `tests/enemy_codex_test.gd`：保留本地等待延迟到达记录的两帧，同时保留主线 29 类图鉴与六、七关检查。

另适配原本已修改的 `tests/scenes/overhead_lifecycle_tests.gd`：两次清场后按新规则确认战后读物，再验证复活、出口和结算血条生命周期；退出复用主线清理辅助函数，避免固定帧率下音效回收警告。

## 本地修改保护

- 合并前完整备份 89 项修改/未跟踪文件至 `.review/week14-sync-20261216-backup/`，含原 HEAD、文件 SHA-256 和 tracked.patch。
- 恢复分支：`codex/backup-before-week14-sync-20261216`。
- 保留 stash：`b9d2362c77d88b0126c45bebd4a66b254cf6d795`，未删除。
- 最终逐文件审计：89 项无缺失；忽略换行后 86 项完全相同，另外三份测试是上述兼容适配。既有修改仍以未提交状态保留；未跟踪资料及 `week12.zip` 保留。
- 网络整包传输遇到 EOF，改为按大小过滤获取后核对对象；最终 `git rev-list --objects --missing=print origin/main` 无缺失对象，临时 partial clone 配置已移除。

## 验证

Godot 4.7.2，隔离 APPDATA：`.review/week14-sync-20261216/userdata`；headless、固定帧率 60。首次沙箱导入有编辑器设置 safe-save 权限提示，正常应用权限复验导入退出码 0，无脚本/解析错误。

| 检查 | 结果 |
| --- | --- |
| 六关 / 七关美术 | 12 / 18 项，0 失败 |
| 六关 / 七关试炼 | 87 / 100 项，0 失败 |
| 六关 / 七关敌人 | 129 / 72 项，0 失败 |
| 全图鉴 | 220 项，0 失败 |
| 序章入口 | 11 项，0 失败 |
| 双枪弹药配套 | 39 项，0 失败 |
| 第五关一条实际流程及六关衔接（`--one`） | 80 项，0 失败 |
| 六到七关实际战役流程 | 75 项，0 失败 |
| 六七关图鉴整合 | 46 项，0 失败 |
| 七区域地图 / 地图文字布局 | 47 / 466 项，0 失败 |
| 血条生命周期适配后 | 45 项，0 失败 |
| 玩家头顶血蓝条 | 0 失败（脚本未统计检查数） |

以上 16 组通过，共 1447 项有计数检查。`git diff --cached --check` 在合并时通过；最终工作区以 `core.whitespace=cr-at-eol` 检查通过。索引无未合并项。

遗留情况：旧 `tests/scenes/treasure_map_tests.gd` 仍引用已移除的 `preview_requested` / `%PreviewButton`，运行报脚本错误并在 180 秒后超时。本次没有修改该旧脚本，也没有将其计为通过；新版地图由上述 513 项检查覆盖。全图鉴和序章测试虽断言通过，headless 退出仍有资源/RID 或 ObjectDB 清理提示，详见日志。

完整本机日志及首次失败、适配后的结果保留在 `.review/week14-sync-20261216/`；可复验脚本为 `.review/run_week14_sync_checks.py`、`.review/run_week14_campaign_checks.py`、`.review/run_week14_map_checks.py`。机器可读摘要见同目录 `verification-20261216.json`。本次只做本地合并和记录，未推送、未创建 PR、未导出 EXE；未进行可见窗口视觉试玩。
