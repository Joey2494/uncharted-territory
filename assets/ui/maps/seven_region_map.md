# 七关行旅图

内置 imagegen 生成 `firebearer_seven_regions.png`（完整插画）及 `firebearer_hidden_parchment.png`（无地形的空白羊皮纸）。旧图保留，关卡选择改用新版资产。

路线：海岸灯塔 → 旧王城遗迹 → 星煤矿井 → 潮汐工坊 → 日晷观测站 → 沉没王城·无光之王 → 深渊兵工厂·吞光夜炉 → 夜之层·晦。上半张为地表，右侧地裂引向下半张地下宫殿、战争总炉与三灯夜域。名字由游戏字体绘制，插画不烘焙文字。

前五处参考现有正式场景，后两处依据 `docs/story-design.md` 第六、七章：王族战争总炉、矿车和夺光引管；最深处的洞窟、三座灯台与安静夜域。后两关尚无实际可运行场景，因此地图中预留独立入口，揭示后仍不可进入，不复用其他关卡冒充。

地图揭示仅读取已有通关、已玩记录，不写存档；第一关初始可见，通关后显露下一处，已有实际游玩记录的地点保留。测试版全部开放的启动权限不再等同于已探索。隐藏地形先替换为空白羊皮纸，再叠流动云雾；名称和入口在动画接近完成时一起出现。相邻已探索区域不会透出未探索建筑。

生成提示词：

1. Full landscape 3:2 antique yellow parchment, fine sepia quill etched linework and dark gold. Seven landmarks plus small coastal lighthouse. Centers: lighthouse (.075,.72), Gothic castle ruins (.20,.47), star-coal mine rails and carts (.25,.18), tidal mechanical workshop basins and waterwheels (.50,.18), mountain observatory dome sundial sacred lamp (.79,.18), sunken tilted Gothic palace and broken crown (.79,.53), abyssal arsenal enormous cylindrical furnace conveyors minecarts intake pipes (.54,.68), deepest Night Stratum cavern with three antique beacon lamps and abstract quiet darkness (.28,.81). Winding dashed S-shaped route in this order. Surface above, underground cutaway below, sparse hatching, worn edges and folds. Empty label bands. No text, no numbers, no monsters, no modern UI, no 3D render, no painted fog. Reference is paper-map style only.
2. Empty landscape 3:2 aged yellow parchment matching the map paper and worn edges, subtle folds, fine grain and restrained stains. No terrain, buildings, symbols, routes, letters, labels or compass. Opaque paper for concealed regions.

验证：`tests/scenes/seven_region_map_tests.gd -- --capture`，截图位于 `.godot/seven-map-*.png`，包含新档、五关和全图，以及不同窗口尺寸。截图中的后两关揭示由隔离的模拟历史驱动，不会改写玩家真实进度。
