# 怪物图鉴 UI 与数据接入

入口：主菜单「旅途整备 → 怪物图鉴」。独立全屏藏卡册以自适应卡牌网格展示所有条目，支持分类筛选、滚动、鼠标点击与键盘确认。点击已解锁卡牌后打开详情页，支持模型拖动旋转和滚轮缩放。卡牌与详情初始直接展示正面；无手动朝向复位按钮。详情页 Esc / 返回按钮返回原卡牌，再按 Esc 返回整备；不在战斗 HUD 中增加入口。

## 展示资源与状态

`scenes/ui/bestiary_data.gd` 展示现有 8 种怪物，全部初始解锁：墓穴猎蛛、蚀毒哨蛛、灾厄巨蝎、骨斧斥候、枯筋腐尸、长剑墓卫、双链执刑官、沙缚王。名称核对项目原有预览场景、巨蝎脚本及王陵目录。生命、攻击、背景、属性与应对文字仍为展示样例，不是战斗配置。页脚标明「模拟资料」。模型直接复用现有 3 个蛛蝎模型及 5 个王陵模型；只实例化独立视觉场景，不实例化敌人 Actor、AI、碰撞体或攻击组件。

额外 4 张为 `reserved: true` 的预留卡位，只复用现有模型的纯黑剪影和问号，不创建模型、不填写怪物名称、背景或战斗资料。卡位不可点击或通过解锁状态接口升级成新怪物，不计入真实怪物收集分母；页脚显示「已收集 08 / 08」及独立的预留卡位数量。预留卡位尚无真实战斗分类，仅在「全部」标签显示。后续获得真实资源后，由数据提供方用真实记录替换卡位。

## 分类标签与项目依据

顶部固定为暗金色横向标签「全部、普通敌人、精英敌人、首领 Boss」，始终保持同一行，选中项使用亮金文字和加粗底线。点击后筛选卡牌并重置滚动位置。数据刷新与空目录不会新增或移除标签。

| 标签 | 现有怪物 | 项目依据 |
| --- | --- | --- |
| 普通敌人 | 墓穴猎蛛、骨斧斥候、枯筋腐尸 | `spider_combat.gd` 中默认 `attack_kind = 0`；`addons/ziyuan_level03/enemy.gd` 的非精英、非首领分支 |
| 精英敌人 | 蚀毒哨蛛、长剑墓卫、双链执刑官 | `RuinSentinel.tscn` 的 `attack_kind = 1` 配合 `spider_combat.gd` 的精英标记；王陵敌人脚本中的 `is_elite` ID 列表 |
| 首领 Boss | 灾厄巨蝎、沙缚王 | `RuinColossus.tscn` 的 `bosses` 分组；王陵敌人脚本的 `is_boss()` |

`bestiary_data.gd` 的 `ENEMY_CATEGORIES` 为上述真实战斗标记的只读展示映射；不根据图鉴模拟数值、外观或名称猜测等级，也不实例化敌人执行 AI。已知 ID / 模型键优先使用项目分类。未来未知条目可由服务传入三种战斗分类之一，未分类条目仅显示在「全部」中。预留卡位不按复用的剪影模型推断分类。

状态为 `0 UNDISCOVERED`、`1 DISCOVERED`、`2 DEFEATED`：

| 状态 | 卡牌 | 模型 | 点击后的详情 |
| --- | --- | --- | --- |
| 未发现 | 未解锁、卷号及问号 | 纯黑正面剪影 | 隐藏真实名称、背景、属性、攻击及弱点 |
| 已发现 | 名称、暗金边框与空心菱形 | 正面形象 | 展示基础资料，弱点待击败后解封 |
| 已击败 | 名称、暗金边框与实心菱形 | 正面形象 | 展示完整记录 |

分类本身可见。卡牌始终显示正面，不进行自动翻牌或旋转。卡牌封面仅在显示 / 尺寸变化时渲染一次，模型保持静止；详情中保留原有待机动作。模型在独立 World3D / SubViewport 中显示，不修改原始模型材质。关闭页面后停止模型处理与视口渲染，主菜单背景恢复运行。

## 正面朝向

原展示相机位于 +Z，但所有现有模型的面部、眼睛和獠牙朝向局部 −Z。`bestiary_data.gd` 的 `FRONT_YAWS` 按资源键记录正面角度，现有 8 个模型均为 PI。`bestiary_model_view.gd` 只旋转展示用 pivot，不修改原场景、模型节点或敌人战斗朝向；每次加载模型即初始化为正面。

详情覆盖时，底层卡牌、分类和菜单按钮退出键盘焦点链，防止从详情操作到底层卡册；关闭后恢复，焦点返回当前卡牌。

## 数据输入

页面脚本为 `scenes/ui/bestiary_screen.gd`，场景为 `scenes/ui/bestiary_screen.tscn`，菜单导航持有 `MenuNavigation.bestiary`。所有接口仅更新视图，不计算属性、不写入存档、不自动监听战斗或推断解锁。真实系统应作为唯一数据来源。

同步接入示例（`service` 为后续组员提供的服务）：

```gdscript
var page = get_node("MenuNavigation").bestiary
page.set_data_provider(func() -> Dictionary:
    return {
        "entries": service.get_bestiary_entries(),
        "states": service.get_bestiary_unlock_snapshot(),
    }
)
```

每次 `show_bestiary()` 会调用 `refresh()`。服务尚未就绪时可返回非 Dictionary，保持已有页面。异步服务可监听 `refresh_requested`，取得结果后主动推送：

```gdscript
page.set_entries(records)
page.apply_unlock_snapshot({"crypt_spider": 1, "bone_axe": 2})
page.set_discovery_state("crypt_spider", 2)
```

- `set_entries(Array)`：替换目录并深拷贝资料，过滤空 ID 与重复 ID；清除无效选中项。空目录清空旧模型与资料。
- `apply_unlock_snapshot(Dictionary)`：仅覆盖传入 ID 的状态，未出现 ID 保留原状态；允许权威服务重新锁定。新生产目录中未提供的 `state` 默认为 0；将模拟数据替换为真实目录即可取消样例解锁。
- `set_discovery_state(id, state) -> bool`：单条状态更新，未知 ID 与预留卡位返回 false；状态限制在 0–2。批量状态更新同样跳过预留卡位。
- `set_data_provider(Callable())`：解除同步提供方，改为外部主动推送。
- `select_category(category)`：仅接受「全部、普通敌人、精英敌人、首领 Boss」，无效名称保持当前筛选。
- `select_entry(id) -> bool`：选择当前分类中的卡牌并打开详情，未知 / 被分类过滤的 ID 返回 false。
- `close_details()`：关闭详情并将焦点归还对应卡牌。

记录格式：

```gdscript
{
    "id": "crypt_spider",          # 稳定 ID，不用翻译后的名称作主键
    "model_key": "crypt_spider",   # bestiary_data.gd MODELS 中的独立视觉资源键
    "category": "普通敌人",        # 已知怪物优先按项目分类，未知类型仅在「全部」显示
    "name": "墓穴猎蛛",
    "state": 0,
    "habitat": "遗迹裂隙",
    "lore": "由内容 / 数据服务提供的描述",
    "attributes": {"生命":"120", "攻击":"14", "定位":"敏捷猎手"},
    "attacks": "由服务提供的攻击方式",
    "weakness": "由服务提供的弱点与应对"
}
```

缺失模型时显示「暂无形态记录」，其余资料仍可浏览。新增怪物时，在 `MODELS` 中登记独立视觉场景；不要传入带战斗脚本的敌人场景。接口不从任意路径加载场景。

## 信号

- `back_requested()`：由菜单导航负责关闭页面并恢复主菜单焦点。
- `entry_selected(entry_id)`：点击卡牌或调用 `select_entry` 打开详情时通知外部。
- `refresh_requested()`：打开页面或显式刷新时请求数据，适合异步查询。
- `discovery_state_changed(entry_id, state)`：输入的解锁状态实际变化后通知；是展示更新通知，不是发放奖励或写档请求。

## 验证

`tests/scenes/bestiary_tests.gd` 覆盖原有 8 种名称与资源、全部初始解锁、4 张无名称剪影预留卡位、不暴露复位按钮、实际点击入口 / 卡牌图像、键盘确认、实际点击三个分类标签与精确 ID 集合、单项选中、四标签横向适配、三种真实记录状态、眼部几何是否朝向相机、静止封面、外部数据输入、空目录、非法模型键、两层 Esc / 返回按钮、模态焦点、分辨率与其他菜单入口。预留卡位不能被解锁状态更新为虚构怪物，也不能混入三个战斗分类。测试对档案、金币和战役进度采用隔离路径，并检查浏览前后存档与属性不变。
