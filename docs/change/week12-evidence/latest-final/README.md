# GitHub 最新文件本地同步验证

最终 11 组回归通过，使用隔离 APPDATA 与档案。来源 PR #25 最终整合提交 490143f（对应 main 合并点 ee0a30c），包括 PR #26 提示生命周期修复。

| 脚本 | 本轮结果 |
| --- | --- |
| `scenes/castle_hints_tests` | CASTLE_HINTS_RESULT 106 checks, 0 failures |
| `scenes/right_hint_dock_tests` | RIGHT_HINT_DOCK_RESULT 297 checks, 0 failures |
| `scenes/story_codex_revival_tests` | STORY_CODEX_REVIVAL: 11 checks, 0 failures |
| `upgrade_campaign_test` | UPGRADE_CAMPAIGN: 33 checks, 0 failures |
| `upgrade_week12_test` | UPGRADE_WEEK12: 229 checks, 0 failures |
| `dungeon/test_level04_instruments` | level04 puzzle instruments: 78 checks / 0 failed |
| `dungeon/test_campaign_story` | 战役剧情与取景：131 项，0 失败 |
| `dungeon/test_level03_enemy_integration` | LEVEL03_ENEMY_INTEGRATION: 63 checks, 0 failures |
| `dungeon/test_level04_art_collision` | LEVEL04_ART_COLLISION: 680 checks, 0 failures; 208 scenery bodies |
| `dungeon/test_level04_fixed_structures` | LEVEL04_FIXED_STRUCTURES: 60 checks, 0 failures |
| `upgrade_readback_test` | UPGRADE_READBACK: PASS coins=93150 |

复现：设置 APPDATA 为项目 .review 下的隔离目录后，使用 Godot 4.7.2 --headless --path . --script res://tests/脚本.gd -- --no-bestiary-popup。重读检查须在升级专项之后运行；图鉴互斥测试保留真实控制器。初次复验暴露并已清理自动合并产生的两个重复方法定义，最终日志无脚本解析或运行错误。部分既有进程退出仍有 ObjectDB 清理警告。本轮未导出 EXE、未暂存、未提交、未推送。完整来源路径与最终哈希见 file-manifest.json。
