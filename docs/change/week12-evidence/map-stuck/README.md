# 第四关全房间卡住排查

2026-12-02。本地源码验证，未导出 EXE，未上传代码、测试或证据。

`before.json` / `before.log`：全图首轮 727 次，H 校准台复现 3 次完全卡死。
`h-before.json` / `h-before.log`：H 加密方向检查，122 次复现 4 次。
`map-final.json` / `map-final.log`：最终 A–L 十二房、131 个按平面中心去重的实体采样点、1416 次有效场景，0 失败。

其他最终结果：`console-1452.log` 四角色 C/H 四张台子的 1452 项；`art-656.log` 实物碰撞 656 项；`structures-60.log` 固定结构与入口 60 项；`routes-215.log` 十二房四支线真实输入 215 项；`movement-191.log` 锁敌、闪避、生命及反馈 191 项；`index-21.log` C 房机制 21 项；`shutter-26.log` H 演示、战斗、扫光及暂停机制 26 项。均为 0 失败，不将不同范围检查简单相加推定完整覆盖。

复现：Godot 4.7.2，在项目根目录运行对应 `tests/dungeon/test_level04_prop_escape.gd`（加 `--dense`）或 `test_level04_console_escape.gd`。命令采用 `--headless --path . --fixed-fps 60 --script res://tests/dungeon/脚本名.gd -- --no-bestiary-popup`，全图结果路径由 `PROP_AUDIT_OUTPUT` 环境变量指定；APPDATA 须隔离到 `.review`。静态审计固定战斗更新，保留所有静态实体碰撞与正式玩家移动。

全图检查包含有效起点胶囊净空与地板支撑、实际接近和反向退离；退路被柱子阻挡时尝试其他 WASD，只有无法脱离才算完全卡死。十二房实走通过真实输入移动，受伤接口加速清敌，不代表人工战斗和平衡验收。几何采样方向有限，不宣称覆盖所有动态推挤、姿态与角度组合。

生产源文件及本地测试的 SHA-256 见 `source-manifest.json`。具体修复、失败尝试及旧测试契约适配见上级 `week12.md` 的本轮记录；中间日志继续保存在项目 `.review`。
