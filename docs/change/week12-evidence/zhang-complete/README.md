# 张宏伟 PR 25 本地整合验证

2026-12-01。23 组回归通过，另有独立 OpenGL 渲染检查；只记录本轮实际执行结果。

| 脚本 | 最终结果 | 日志 |
| --- | --- | --- |
| `dungeon/test_campaign_story` | 战役剧情与取景：131 项，0 失败 | [dungeon-test_campaign_story.log](dungeon-test_campaign_story.log) |
| `dungeon/test_adventure_early` | ADVENTURE_EARLY: 35 checks, 0 failures | [dungeon-test_adventure_early.log](dungeon-test_adventure_early.log) |
| `scenes/adventure_reader_tests` | ADVENTURE_READER_TESTS_PASS | [scenes-adventure_reader_tests.log](scenes-adventure_reader_tests.log) |
| `dungeon/test_level02_integration` | LEVEL02_INTEGRATION: 87 checks, 0 failures | [dungeon-test_level02_integration.log](dungeon-test_level02_integration.log) |
| `dungeon/test_level03_enemy_integration` | LEVEL03_ENEMY_INTEGRATION: 63 checks, 0 failures | [dungeon-test_level03_enemy_integration.log](dungeon-test_level03_enemy_integration.log) |
| `upgrade_campaign_test` | UPGRADE_CAMPAIGN: 33 checks, 0 failures | [upgrade_campaign_test.log](upgrade_campaign_test.log) |
| `upgrade_week12_test` | UPGRADE_WEEK12: 229 checks, 0 failures | [upgrade_week12_test.log](upgrade_week12_test.log) |
| `enemy_codex_test` | ENEMY_CODEX_RESULT checks=78 failures=0 | [enemy_codex_test.log](enemy_codex_test.log) |
| `scenes/revive_world_tests` | REVIVE_WORLD_RESULT: 64 checks, 0 failures | [scenes-revive_world_tests.log](scenes-revive_world_tests.log) |
| `scenes/interaction_bubble_tests` | INTERACTION_BUBBLE_RESULT 469 checks, 0 failures | [scenes-interaction_bubble_tests.log](scenes-interaction_bubble_tests.log) |
| `scenes/boss_header_tests` | BOSS_HEADER 144 checks, 0 failures | [scenes-boss_header_tests.log](scenes-boss_header_tests.log) |
| `dungeon/test_camera_direction_changes` | CAMERA_DIRECTION_CHANGES tap_swing=0.1294 peak_speed_change=3.3290 lead=0.490 reversed_lead=0.483 rest_error=0.0001 | [dungeon-test_camera_direction_changes.log](dungeon-test_camera_direction_changes.log) |
| `dungeon/test_level04_campaign_routes` | LEVEL04_CAMPAIGN_ROUTES: 144 checks, 0 failures; input_walk=false | [dungeon-test_level04_campaign_routes.log](dungeon-test_level04_campaign_routes.log) |
| `upgrade_readback_test` | UPGRADE_READBACK: PASS coins=93150 | [upgrade_readback_test.log](upgrade_readback_test.log) |
| `dungeon/test_level04_instruments` | level04 puzzle instruments: 77 checks / 0 failed | [dungeon-test_level04_instruments.log](dungeon-test_level04_instruments.log) |
| `dungeon/test_level04_fixed_structures` | LEVEL04_FIXED_STRUCTURES: 60 checks, 0 failures | [dungeon-test_level04_fixed_structures.log](dungeon-test_level04_fixed_structures.log) |
| `dungeon/test_level02_route_walk` | LEVEL02_ROUTE_WALK: 72 checks, 0 failures | [dungeon-test_level02_route_walk.log](dungeon-test_level02_route_walk.log) |
| `dungeon/test_level03_projectile_occlusion` | LEVEL03_PROJECTILE_OCCLUSION: 28 checks, 0 failures | [dungeon-test_level03_projectile_occlusion.log](dungeon-test_level03_projectile_occlusion.log) |
| `scenes/ui_space_focus_tests` | UI_SPACE_FOCUS_RESULT 76 checks, 0 failures | [scenes-ui_space_focus_tests.log](scenes-ui_space_focus_tests.log) |
| `scenes/character_skill_consistency_tests` | CHARACTER_SKILL_CONSISTENCY_RESULT 157 checks, 0 failures | [scenes-character_skill_consistency_tests.log](scenes-character_skill_consistency_tests.log) |
| `dungeon/test_level04_art_collision` | LEVEL04_ART_COLLISION: 665 checks, 0 failures; 203 scenery bodies | [dungeon-test_level04_art_collision.log](dungeon-test_level04_art_collision.log) |
| `dungeon/test_level04_combat_visibility` | LEVEL04_COMBAT_VISIBILITY_RESULT failures=0 | [dungeon-test_level04_combat_visibility.log](dungeon-test_level04_combat_visibility.log) |
| `scenes/castle_hints_tests` | CASTLE_HINTS_RESULT 106 checks, 0 failures | [scenes-castle_hints_tests.log](scenes-castle_hints_tests.log) |

使用 Godot 4.7.2，APPDATA 和游戏档案均在 `.review` 隔离目录。复现命令在 verification.json 中。upgrade_readback_test 依赖先运行 upgrade_week12_test；战斗测试用已有 --no-bestiary-popup 避免首次图鉴弹窗暂停，图鉴专项保留自动提示验证。

第二关三条路线使用真实移动与交互，第四关覆盖十二房四支线；敌人以受伤接口加速清场，不代表人工平衡验收。首轮失败与中间复验仍保留在相邻 zhang-* 目录，最终交付结果以本目录为准。部分旧测试退出仍有 ObjectDB 清理警告。未导出 EXE，未创建最终 Git 合并提交，未上传 GitHub。
