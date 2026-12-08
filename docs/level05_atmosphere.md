# 沉没王城美术

正式第五关与独立体验共用 `Level05World.tscn`。`palace_atmosphere.gd` 添加四组倾斜的宫殿侧翼、缺损尖拱、五座损坏的王室雕像、破损王座、下沉基座与外围遗迹。所有新增景物不带碰撞，分布在原房间外围和原地面下方，关卡边界、敌人名单、机关与战斗数值不变。

地面和建筑以深黑暗石为主，骨白用于雕塑及拱肋，暗金用于冠饰、柱箍及线脚。石材着色器区分砖缝与整块雕刻石，保留局部裂纹、矿物水痕和潮湿表面的粗糙度差异。低强度冷色填充光维持路线辨识，蜡烛以暖色局部照明形成对比。王座区烛台启用 Compatibility 渲染器支持的立方体阴影，远处遗迹由高度雾衔接。

王冠附近的金色余烬向内收拢，黑色核心维持无光轮廓。效果监听既有 `attack_telegraphed`、`attack_resolved` 和 `died`：日蚀、贡奉招式加强收光并降低王座附近装饰烛台的光强，恢复阶段回亮，死亡时停止王冠效果。装饰光不修改可交互宫灯的充能、吸光伤害或 Boss 弱点规则。

验证入口：`tests/dungeon/test_level05_atmosphere.gd`。加 `-- --capture` 可使用实际 Compatibility 渲染器输出入口、宴厅及王座厅截图到 `.godot/level05-art/`。战役解锁验证使用 `tests/scenes/level05_unlock_tests.gd`；第四关真实通关与第五关继续游戏使用 `tests/dungeon/test_level04_campaign.gd -- --no-bestiary-popup`，该参数仅关闭测试期间暂停战斗的图鉴弹窗。
