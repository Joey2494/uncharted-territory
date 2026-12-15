# 七关藏宝图：统一笔触与错落构图

最终资源：[firebearer_unified_atlas.png](firebearer_unified_atlas.png)，1536×1024。使用内置 imagegen 编辑生成，原有地图、第五关透明插画及旧线描脚本保留；正式界面不再叠加不同画风的建筑。

七个地标统一采用棕褐色细墨线、交叉排线、暗金浅染与泛黄羊皮纸。第六关描绘实际地下兵工厂的石柱拱门、炉体、机械桥和铜管；第七关描绘实际夜之层的夜湖、圆形石台、三灯、夜心、浮岩与穹顶柱廊。仅将实际场景转译为古地图手绘，不粘贴游戏截图。

按地貌错落布局，王城和终局圣域较舒展，矿井较紧凑，其余地标随山势、水道和地下断层调整比例，避免等大网格。路线顺序仍为旧王城遗迹→星煤矿井→潮汐工坊→日晷观测站→沉没王城·无光之王→深渊兵工厂·吞光夜炉→夜之层·晦。

名称直接写在纸上，七关字号与字体一致。第五、六关按章名及副标题换成两行；没有新加标签、卷轴或矩形底框。入口及虚线路径由原生界面绘制，图中不烘焙名称、入口或路线。局部排线让开文字。

云团效果保留，云雾中心、已探索保护区和底图遮蔽随插画一起调整。未知地标的实际墨线先替换为纸面，再叠云雾；下一关显露时名称、入口和连接路线同步出现。仅读取现有解锁、游玩和通关状态，不改动 campaign_progress.gd、menu_navigation.gd、场景路径、存档结构或测试版开放权限。

验证脚本：tests/scenes/map_caption_fit_tests.gd（320×640 至 2560×1440 六种尺寸）、tests/scenes/seven_region_map_tests.gd（顺序揭示及移除云雾后仍无未知地标）、tests/dungeon/test_depths_access.gd（正式选关入口、旧档、进入第七关与继续游戏）。截图在 .godot/map-caption-fit-*.png 和 .godot/seven-map-*.png。

2026-12-15 验证：排版 466 项、逐关揭示及隐藏 53 项、正式入口与旧档流程 92 项，共 611 项通过。入口测试退出时保留 4 个 ObjectDB 清理警告。解锁、场景启动及旧插画源脚本的制作前后哈希一致，未修改真实存档。

## 最终构图提示词（内置 imagegen）

Use case: precise-object-edit. Recompose the supplied antique parchment treasure map into a NATURAL, STAGGERED adventure atlas, not a grid, not seven equally sized tiles.
Keep all seven specific architectural designs and their current exquisite sepia quill/engraved crosshatch drawing style. Preserve the matching line weight, brushwork, ink density and warm parchment. Sixth foundry and seventh night sanctuary must remain drawn in exactly the same old-map style as the first five.
Give landmarks different but harmonious footprints. More monumental palaces and the final sanctuary can be larger, the mine and workshop more compact. Vary heights, ground silhouettes and orientations subtly. Do not line up the drawings in straight rows. Their terrain should feel part of a continuous land with winding hills, rocky ridges, small streams and underground strata between them, like a real ancient treasure map.
Precise composition, normalized:
1 Gothic royal city ruins on a rocky terrace, larger, main silhouette bounded x .06.. .335, y .085.. .33, center (.20,.22).
2 Star-coal mine with rails, carts and star emblem, more compact, bounded x .38.. .585, y .065.. .245, center (.48,.155), higher than the first castle.
3 Egyptian-classical tidal workshop, channels and waterwheel, medium, bounded x .67.. .90, y .155.. .365, center (.78,.26), noticeably lower than the mine.
4 Mountain sundial observatory, dome and sacred-lamp pavilion, tall, bounded x .67.. .93, y .425.. .66, center (.80,.55).
5 Tilted sunken Gothic royal palace and broken crown with underground cutaway, larger, bounded x .365.. .635, y .34.. .57, center (.50,.455), higher and left of the observatory.
6 Ancient abyss foundry, cylindrical night furnace, precise pipes, colonnade and inspection bridge, medium-wide, bounded x .075.. .325, y .455.. .66, center (.20,.56), left and lower than the sunken palace.
7 Deepest calm night lake with round stone island, THREE lamp shrines, converging paths and night heart, suspended rocks and distant arc-ribbed dome colonnade, slightly wider finale, bounded x .335.. .63, y .70.. .895, center (.48,.80).
Retain all seven subjects. Remove the old grid placements completely and seamlessly restore matching parchment where they used to be.
Leave small naturally empty parchment areas just below each landmark for game-rendered names and entrance symbols, centered at these points: (.20,.35),(.48,.255),(.78,.38),(.80,.68),(.50,.59),(.20,.68),(.48,.91). Need a little more vertical empty paper below fifth and sixth for two text lines. Do not draw nameplates or ribbons.
Keep the lower-right x .66.. .86 y .90.. .96 blank for the map title; compass small near (.92,.80), away from landmarks.
Sparse connecting terrain contours should suggest a journey from surface ruins to mine to tidal ruins to mountain observatory, then down into buried palace, foundry and deepest night lake. Keep gentle breathing room around the seven drawings. No rigid rectangles, no equal columns or evenly spaced rows.
NO text, letters, numbers, names, labels, scrolls, plaques, drawn route lines, dotted paths, arrows, entrance markers, fog, characters or monsters. Runtime will add routes and text. No extra lighthouse. NO 3D render, modern UI, vector icons, cartoon or saturated color. Same old parchment border, same 3:2 landscape dimensions. This is a production treasure-map painting with hand-engraved penwork, not a layout diagram.

## 文字留白局部编辑提示词（内置 imagegen）

Precise small local edit of this antique parchment map. Keep the entire staggered composition, all SEVEN landmark buildings, their different sizes and positions, the night lake, dome, three lamps, mountains, rivers, overall fine sepia engraved drawing style, compass and border exactly unchanged.
ONLY lighten/remove the incidental terrain hatching in TWO small empty-paper text zones. These are for names the game will render later; do NOT add any text or drawn label.
Zone A: normalized x .515.. .645, y .605.. .685, just below the sunken palace and above-right of the night-dome apex. Remove the little ground contours and decorative river/rubble hatching occupying this small zone, leaving natural uninked matching aged parchment.
Zone B: normalized x .105.. .25, y .700.. .785, below the foundry. Remove the incidental terrain hatching behind this future two-line caption. Preserve the foundry itself above y .66 and the night sanctuary buildings at x above .32.
The resulting empty spaces must be irregular and feather naturally into surrounding paper, NOT rectangles, NOT white patches, NOT panels, NOT ribbons or nameplates, NOT smooth synthetic erase blobs. Retain the parchment grain, folds and warm paper color continuously. Keep landmark geometry intact. Do not remove the lake's actual architecture or move anything. No other changes, no text, no labels, no new symbols, no drawn routes. Same 3:2 image.
