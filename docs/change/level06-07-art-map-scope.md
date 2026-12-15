# Level 6/7 art and treasure-map PR scope

本 PR 基于团队最新 main@7bac49bb59ccaef8009b6f37eb8f2443c9d38c0a，迁移本地美术提交 9c4f14eb5c5ff30b2e7fb9afd2759f34437c0b85。仅提交六、七关美术资产、七关藏宝图表现及相关验证文件。

## Included

模型色彩与材质、表面 Shader、灯光和环境装饰层、地图 PNG 及导入描述、名称排版、纸面揭示与云团效果、手绘路线及对应验证说明。原本地提交的 52 个文件中，8 个文件已与最新 main 一致，不重复计入 PR 差异；本 PR 共 44 个变更文件。

## Team changes preserved

保持最新 main 中已移除试玩入口的菜单状态，不把旧分支的试玩按钮恢复到主线。地图脚本使用三方合并，仅选择本次插画、布局和绘制相关冲突；现有解锁、存档、启动和角色逻辑保持最新 main。

旧地图 PNG、第五关原插画及模型资源不删除。模型文件的差异只涉及调色、材质、表面细节与装饰；未修改原模型动作文件、碰撞、数值或攻击逻辑。

## Excluded integration

用户明确要求基础关卡及场景接入另行提交，因此不修改 Level06Run.tscn、Level07Run.tscn、Level06World.tscn、Level07World.tscn、foundry.gd、works.gd、night.gd、ice_ring.gd、depths.gd、night_actor.gd、fixture.gd、敌人规则、剧情、主菜单启动、存档、角色、技能、前五关、序章、音乐或图鉴。

远端 main 已合入团队 PR #38、#39 的基础关卡；本 PR 保留这些内容。新装饰层在当前工作区绑定场景后已验证，但对应场景绑定按用户约定不在本 PR 中；仅合入本 PR 不等于已经接通新环境层。

## Validation

本地精确暂存版：地图排版 466 项，原试玩控件/信号额外 3 项，逐关揭示 53 项，六关美术 12 项，七关美术 18 项，合计 552 项通过。美术检查在包含基础关卡与本地场景绑定的工作区运行。

合并到最新 main 的 PR 地图脚本、场景、入口及云雾 Shader 与当前已验证版本逐字核对；保留主线已有的试玩入口移除。发布前再次运行地图排版与逐关揭示检查。先前正式入口/旧档流程 92 项通过，退出保留 4 个 ObjectDB 清理警告，相关功能脚本不在本 PR 范围。

已核对文件白名单、依赖与原工作区文件哈希，不删除原资源、不覆盖他人未提交工作。完整变更清单如下。

## File manifest

- `addons/ziyuan_level06/art.gd`
- `addons/ziyuan_level07/art.gd`
- `addons/ziyuan_level07/silk.gdshader`
- `assets/shaders/treasure_map_fog.gdshader`
- `assets/shaders/treasure_map_reveal.gdshader`
- `assets/shaders/treasure_map_reveal.gdshader.uid`
- `assets/ui/maps/firebearer_hidden_parchment.png`
- `assets/ui/maps/firebearer_hidden_parchment.png.import`
- `assets/ui/maps/firebearer_unified_atlas.md`
- `assets/ui/maps/firebearer_unified_atlas.png`
- `assets/ui/maps/firebearer_unified_atlas.png.import`
- `docs/change/level06-07-art-map-scope.md`
- `docs/level06_art.md`
- `docs/level07_art.md`
- `scenes/dungeon/depths/night_model.gd`
- `scenes/dungeon/level06/civilization_surface.gdshader`
- `scenes/dungeon/level06/civilization_surface.gdshader.uid`
- `scenes/dungeon/level06/civilization_surfaces.gd`
- `scenes/dungeon/level06/civilization_surfaces.gd.uid`
- `scenes/dungeon/level06/foundry_art.gd`
- `scenes/dungeon/level06/foundry_art.gd.uid`
- `scenes/dungeon/level06/iron_floor.gdshader`
- `scenes/dungeon/level06/iron_floor.gdshader.uid`
- `scenes/dungeon/level06/night_corrosion.gdshader`
- `scenes/dungeon/level06/night_corrosion.gdshader.uid`
- `scenes/dungeon/level07/night_lake.gdshader`
- `scenes/dungeon/level07/night_lake.gdshader.uid`
- `scenes/dungeon/level07/sanctum_art.gd`
- `scenes/dungeon/level07/sanctum_art.gd.uid`
- `scenes/dungeon/level07/sanctum_stone.gdshader`
- `scenes/dungeon/level07/sanctum_stone.gdshader.uid`
- `scenes/ui/level_select.gd`
- `scenes/ui/level_select.tscn`
- `scenes/ui/treasure_map_entry.gd`
- `scenes/ui/treasure_map_routes.gd`
- `scenes/ui/treasure_map_routes.gd.uid`
- `tests/dungeon/test_level06_art.gd`
- `tests/dungeon/test_level06_art.gd.uid`
- `tests/dungeon/test_level07_art.gd`
- `tests/dungeon/test_level07_art.gd.uid`
- `tests/scenes/map_caption_fit_tests.gd`
- `tests/scenes/map_caption_fit_tests.gd.uid`
- `tests/scenes/seven_region_map_tests.gd`
- `tests/scenes/seven_region_map_tests.gd.uid`
