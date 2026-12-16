# Complete level 6/7 art and treasure-map integration

本 PR 完整接入六、七关已验收美术与七关藏宝图。以 main@7bac49bb59ccaef8009b6f37eb8f2443c9d38c0a 为基线，保留团队 PR #38、#39 的基础关卡和战斗逻辑。

## Runtime integration

Level06World.tscn 已引用 foundry_art.gd 并实例化 FoundryArt，同时接入经验证的中灰石材、低饱和机械、暖金局部光及薄雾环境配置。Level07World.tscn 已引用 sanctum_art.gd 并实例化 SanctumArt；夜湖、三灯、穹顶、悬岩、夜心、守灯者与晦的视觉层在场景构建后自动加载。正式 Level06Run/Level07Run 已引用这两个 World，无需额外手动挂接。

## Included and preserved

完整交付模型/材质与 Shader、环境装饰、正式场景绑定、地图 PNG 与导入描述、名称/入口/路线/云雾揭示及相关验证。保留现有布局、机关、战斗、剧情、角色、镜头、UI 和存档；不夹带本地其他功能。旧地图、第五关插画及原模型不删除。与最新主线相同的 8 个模型/UID 文件不重复计入差异；最终共 46 个变更文件。

## Verification

2026-12-16 正式接入复验：第六关美术 12 项，第七关美术与 7 张实机截图 25 项，主菜单至六关、六进七、Boss 二阶段/死亡/复活/三灯/碎火休养/和解及最终结算 79 项，共 116 项通过。正式流程检查确认两个场景的视觉层均实际创建，装饰不增加碰撞。战役退出仍有 6 个 ObjectDB 清理警告，断言均通过。

此前最终地图版本通过 466 项多分辨率排版和 53 项揭示检查，共 519 项；本轮未更改地图代码与资源。静态资源闭包、Git 差异/文件清单及工作区哈希核对用于确保完整性和团队工作保护。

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
- `scenes/dungeon/level06/Level06World.tscn`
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
- `scenes/dungeon/level07/Level07World.tscn`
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
