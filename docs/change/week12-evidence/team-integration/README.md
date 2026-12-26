# 第十二周本地整合验证

来源：PR #23/#24 已合并主线 `916eaa5`。21 组无界面回归，加一组实际 OpenGL 渲染，共 3502 项检查通过；独立进程存档重读 PASS（不计入数值检查数）。编辑器导入退出码 0，无脚本解析错误。

| 脚本 | 检查数 | 结果 | 日志 |
| --- | ---: | --- | --- |
| `upgrade_week12_test` | 229 | 通过 | [upgrade_week12_test.log](upgrade_week12_test.log) |
| `weapon_week11_test` | 121 | 通过 | [weapon_week11_test.log](weapon_week11_test.log) |
| `character_week12_test` | 191 | 通过 | [character_week12_test.log](character_week12_test.log) |
| `weapon_campaign_test` | 100 | 通过 | [weapon_campaign_test.log](weapon_campaign_test.log) |
| `permanent_backpack_test` | 110 | 通过 | [permanent_backpack_test.log](permanent_backpack_test.log) |
| `enemy_codex_test` | 78 | 通过 | [enemy_codex_test.log](enemy_codex_test.log) |
| `failure_asset_preservation_test` | 76 | 通过 | [failure_asset_preservation_test.log](failure_asset_preservation_test.log) |
| `revival_rewards_test` | 214 | 通过 | [revival_rewards_test.log](revival_rewards_test.log) |
| `enemy_impact_tests` | 45 | 通过 | [enemy_impact_tests.log](enemy_impact_tests.log) |
| `scenes/revive_world_tests` | 64 | 通过 | [scenes-revive_world_tests.log](scenes-revive_world_tests.log) |
| `scenes/bestiary_tests` | 117 | 通过 | [scenes-bestiary_tests.log](scenes-bestiary_tests.log) |
| `scenes/ui_space_focus_tests` | 76 | 通过 | [scenes-ui_space_focus_tests.log](scenes-ui_space_focus_tests.log) |
| `scenes/death_purchase_tests` | 25 | 通过 | [scenes-death_purchase_tests.log](scenes-death_purchase_tests.log) |
| `scenes/character_growth_tests` | 34 | 通过 | [scenes-character_growth_tests.log](scenes-character_growth_tests.log) |
| `dungeon/test_level04_campaign_routes` | 138 | 通过 | [dungeon-test_level04_campaign_routes.log](dungeon-test_level04_campaign_routes.log) |
| `dungeon/test_level04_art_collision` | 662 | 通过 | [dungeon-test_level04_art_collision.log](dungeon-test_level04_art_collision.log) |
| `dungeon/test_level03_enemy_integration` | 47 | 通过 | [dungeon-test_level03_enemy_integration.log](dungeon-test_level03_enemy_integration.log) |
| `dungeon/test_level04_enemy_integration` | 101 | 通过 | [dungeon-test_level04_enemy_integration.log](dungeon-test_level04_enemy_integration.log) |
| `scenes/level01_passage_art_tests` | 1002 | 通过 | [scenes-level01_passage_art_tests.log](scenes-level01_passage_art_tests.log) |
| `upgrade_readback_test` | 重读 | 通过 | [upgrade_readback_test.log](upgrade_readback_test.log) |
| `upgrade_campaign_test` | 33 | 通过 | [upgrade_campaign_test.log](upgrade_campaign_test.log) |
| `upgrade_campaign_render` | 39 | 通过 | [upgrade-render.log](upgrade-render.log) |

所有档案与 APPDATA 均隔离到项目 `.review` 测试目录。各组命令见 `verification.json`；请把 godot 替换成本机 Godot 4.7.2 的路径，先运行 upgrade_week12_test，再运行 upgrade_readback_test。实际渲染还应加 `--rendering-method gl_compatibility`。

战斗与路线用来源已有 `--no-bestiary-popup` 参数，避免首次发现弹窗暂停夹具；图鉴专项不加该参数，验证实际遭遇、自动提示与暂停恢复。游戏生产默认自动提示保持开启。成长组件单测显式断开生产数据源，以单独验证默认禁用与外部响应；正式接入由 upgrade_campaign_test 验证。

首轮失败及处理：商城旧断言只计六种商品，现含复活卡；第三关旧测试仍要求基础生命 5、符文短杖耗能 5，已按 Week12 改为 10、10。复活与路线首轮被首次图鉴弹窗暂停，使用上述夹具参数复验通过。Space/M 场景切换暴露残影立即释放崩溃，已修复为退出时隐藏并延迟释放，76 项 Space/M 检查和 191 项 Week12 检查复验通过。首轮日志在 `.review/week12-team-first-attempt/`。

67 个来源场景美术、材质与图鉴相关文件的保留核对见 `source-preservation.json`。部分既有集成进程退出仍有 ObjectDB 清理警告；故障注入用例的预期存档失败不能作为实际玩家档案损坏。第四关支线路线为通过受伤接口加速清敌的自动流程检查，不代表人工战斗平衡；未进行 EXE 导出验收。
