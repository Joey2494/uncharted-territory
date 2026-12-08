# 角色升级 UI 接入

## 2026 年 11 月 30 日本地正式数据接入

已通过 `scripts/integration/character_upgrade_service.gd` 接入永久钱包、人物三项属性和八把独立武器等级。进入“开始游戏”后的角色选择页，点击“人物与武器升级”，沿用本页卡片、字体、配色与右侧人物预览；按角色切换查看该角色的三项属性及两把专属武器。原独立升级全屏页已经移除。

生产快照通过现有 provider 提供，使用“角色属性”“武器升级”两个标签；不展示不存在的经验系统，也不开放攻击、移速、技能或精通升级。`attributes` 对应生命/能量/护盾；为兼容原展示端协议，`skills` 列表承载武器卡片，用户看到的标题为“武器升级”，后端仍使用独立武器账本。

按升级系统设计要求，生产适配器在交易前弹出金币确认。确认携带原等级，重复确认、切换角色、关闭页面及失效回调不产生重复消费。展示组件继续不计算费用或扣款；真实事务由 `Profile.purchase_upgrade` 负责。所有业务请求只在主菜单角色页可见时开放，战斗和暂停不开放升级。

下文保留通用展示接口文档：其中“数据未接入时的空快照”和“直接提交请求”描述组件默认行为；正式游戏已注册数据源，并由适配器提供确认和交易。`character_growth_tests.gd` 会显式断开正式适配器，单独验证未接入组件的安全默认值和异步响应契约；完整生产接线见 `tests/upgrade_campaign_test.gd`。

升级界面位于角色选择页左侧，通过「角色升级」定位按钮进入。保留原布局、右侧人物模型、镜头和动作；战斗 HUD 没有升级入口。

生产界面不再加载模拟培养记录，也没有预览、演示确认、虚拟点数或本地成功回调。真实数据尚未接入时，等级、经验、消耗显示 `—`，属性/技能项目保留但升级按钮禁用，不虚构成长数值。

## 数据输入

ready 后调用 `selector.growth.set_character_data(character_id, snapshot)`，或注册 `set_data_provider(func(character_id) -> Dictionary: return service.ui_snapshot(character_id))`。每次切换角色读取对应数据；同角色更新通过 set_character_data 推送。界面只显示外部值，不读取或修改玩家属性。

```gdscript
{
    "level_text": "Lv. 3", "experience_text": "经验 12 / 80",
    "experience_value": 12, "experience_max": 80,
    "growth_text": "外部提供的成长信息", "resource_text": "外部提供的资源余量",
    "context": {"offer_id":"upgrade_42", "revision":7},
    "attributes": [
        {"id":"attack", "title":"攻击力", "value_text":"等级 2",
         "description":"外部提供的升级说明", "cost_text":"外部提供的消耗", "enabled":true}
    ],
    "skills": [
        {"id":"active", "title":"专属技能", "value_text":"等级 1",
         "description":"外部提供的升级说明", "cost_text":"外部提供的消耗", "enabled":true}
    ]
}
```

各列表项目 id 必须非空且唯一；enabled 缺省为 false。经验值仅驱动进度条。所有文本和按钮可用性由调用方提供；界面不计算升级资格、效果或消耗。未连接数据源时 `character_upgrade_data.gd` 只提供未就绪的显示结构。

## 直接升级请求

点击项目「升级」直接提交，无预览或二次演示步骤。

```gdscript
selector.growth.set_upgrade_handler(func(request_id, character_id, kind, upgrade_id, context, complete):
    service.request_upgrade(character_id, kind, upgrade_id, context,
        func(result):
            if complete.is_valid(): complete.call(result))
)
# result = {"success":true, "message":"升级完成"}
# 或 {"success":false, "message":"升级失败，请重试"}
```

也可连接 `upgrade_requested(request_id, character_id, kind, upgrade_id, context)`，稍后调用 `resolve_request(request_id, result)`。两种方式选一种执行请求。旧名称 set_confirmation_handler 保留为兼容别名。

kind 为 attributes / skills。提交期间阻止重复点击；只有外部成功响应才显示「已升级」，失败恢复可操作状态。成功不会由 UI 增加等级、经验、属性或扣除资源；服务应通过 set_character_data 提供完整的新快照，更新等级显示与下一次升级资格。没有响应时不会自动成功。

切换角色、关闭页面、取消等待或替换数据使旧请求失效，并发出 `request_cancelled(request_id)`。错配或过期结果返回 false。取消仅终止 UI 等待，不承诺回滚外部业务。实际升级计算、属性/技能应用、扣费、幂等和存档均由组员后续逻辑负责。

格式错误发出 `data_rejected(character_id, message)`；输入快照及上下文复制后使用。异步回调在页面释放后应检查 Callable.is_valid()。

## 验证

`godot --headless --path . --script res://tests/scenes/character_growth_tests.gd`

可追加 `-- --capture` 并设置 GODOT_TEST_OUTPUT_DIR 输出四角色的正式未就绪界面。测试中的数值仅存在于外部服务桩，不用于生产界面。
