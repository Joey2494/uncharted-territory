# Level 6/7 art and treasure-map commit scope

本次只提交六、七关美术资产、七关藏宝图表现及相关验证文件。关卡基础代码和场景接入由用户明确要求留待另行提交。

## Included

模型构建与纯视觉动画、材质和 Shader、灯光与环境装饰层、地图 PNG 和导入描述、名称排版、纸面揭示与云团效果、路线绘制、对应验证及说明。

## Excluded and preserved

不包含 Level06Run.tscn、Level07Run.tscn、Level06World.tscn、Level07World.tscn、foundry.gd、works.gd、night.gd、ice_ring.gd、depths.gd、night_actor.gd、fixture.gd、敌人规则/数值、剧情流程、主菜单启动规则、存档、角色、技能、前五关、序章、音乐、图鉴等现有未提交功能。旧 PNG 与原资源不删除。

地图提交使用部分暂存，保留 HEAD 中已有的两个试玩按钮、信号、连接和布局；工作区原先删除试玩按钮的改动没有被覆盖，也没有混入此提交。

## Validation boundary

- 精确暂存版地图：六种分辨率排版 466 项，加原试玩节点、信号及处理器 3 项，共 469 项通过。
- 精确暂存版逐关揭示与底图遮蔽：53 项通过。
- 六关美术：12 项通过；七关美术：18 项通过。以上关卡检查在当前包含基础关卡的工作区运行。
- 先前正式入口、旧档与继续流程 92 项通过，但其功能脚本及该回归脚本不纳入本提交；该回归退出仍有 4 个 ObjectDB 清理警告。
- 六、七关基础场景尚未进入 Git，本提交不能单独提供新关卡。基础关卡与场景绑定需在后续独立提交中接入这些美术层。
- 静态美术/地图 preload 和 extends 依赖均存在于 HEAD 或本次暂存文件中；没有已跟踪文件删除。暂存白名单核对、git diff --cached --check 及工作区 SHA-256 检查用于确认范围。

## File manifest

- `addons/ziyuan_level06/art.gd`
- `addons/ziyuan_level06/art.gd.uid`
- `addons/ziyuan_level06/visual.gd`
- `addons/ziyuan_level06/visual.gd.uid`
- `addons/ziyuan_level07/art.gd`
- `addons/ziyuan_level07/art.gd.uid`
- `addons/ziyuan_level07/silk.gdshader`
- `addons/ziyuan_level07/silk.gdshader.uid`
- `addons/ziyuan_level07/visual.gd`
- `addons/ziyuan_level07/visual.gd.uid`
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
- `scenes/dungeon/depths/night_model.gd.uid`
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
