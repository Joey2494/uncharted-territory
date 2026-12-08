# 死亡复活卡选择与基础复活

`Main` 已接通真实背包与 `ReviveCardService`。死亡动画完成后统一显示「使用复活卡 / 支付80金币购买并立即复活 / 重新开始」，同时读取真实复活卡数量与金币余额。无卡或金币不足时禁用对应按钮，仍可重新开始。商城展示数量不作为另一份库存。

死亡及选择期间临时冻结地牢、停止计时，保留本轮收益；使用前再次查询。请求期间禁用三个按钮，拒绝旧结果与重复请求，失败可重试。重新开始先执行失败结算，再走原场景重载流程；Esc 只聚焦重新开始，不自动结束本局。使用复活卡每次减一张，购买并立即复活不消耗已有卡片。

四个正式关卡通过 `death_is_recoverable` 将死亡交由共享宿主管理。可复活的死亡不调用地图、战斗房和机关的永久停止接口；宿主冻结关卡，仅允许死亡动画继续。复活后恢复同一关卡的处理，保留房间进度、存活敌人、门锁动画及机关状态。只有放弃复活时才执行 `stop_run()` 终局清理；独立地图默认仍沿用原终局规则。

## 基础规则与独立接口

- `ReviveCardService.get_count()`：查询真实库存。
- `ReviveCardService.consume()` → `ItemInventory.consume_revive_card()`：独立消耗和保存。
- `ReviveCardService.revive_player(player)` → `Player.revive(restored_hp=-1, protection_seconds=1.0)`：独立角色恢复。
- `ReviveCardService.use(request_id, player, done)`：校验死亡状态与请求，组合消费 / 复活，回调 `done(success, message)`。
- `ReviveCardService.purchase_and_revive(request_id, player, done)`：校验后通过 `ItemInventory.purchase_immediate_revival()` 支付并恢复角色，无需额外背包空位。
- `Player.can_revive()`：必须已死亡且原死亡动画完成。

基础实现原地恢复满生命并保护 1 秒，恢复物理、输入、攻击及技能输入，重置死亡动画与待机动画使下次死亡正常播放。精力、护盾、原有能力冷却、地图、敌人状态、机关、路线与本轮奖励不重置。恢复数值参数独立，可由正式逻辑替换。

主菜单购入的卡与已保存卡消费后保存扣减，失败结算不会返还已用卡；战斗内新购卡沿用原本轮金币 / 背包政策。保存失败不消费、不复活，弹窗保留供重试。

## 替换正式服务

```gdscript
var choice = host.get_node("DeathRevive")
choice.configure(
    func() -> int: return formal_service.get_count(),
    func(request_id, player, done): formal_service.use(request_id, player, done)
)
```

也可仅配置数量查询并监听 `use_requested(request_id, player)`，随后调用 `resolve_use(request_id, success, message)`。配置回调时不同时走信号通道。回调成功前，正式服务需原子处理扣卡及完整角色恢复；若只返回成功但角色仍死亡，界面不会放行回到战斗。

弹窗采用鼠标 / Enter；Esc 聚焦重新开始。局部吞掉空格按下和松开，避免 UI 确认与闪避重叠，不修改全局 ui_accept。`Main.RunState.REVIVE` 位于枚举末尾，未改既有状态数值。

验证：`tests/scenes/revive_gameplay_tests.gd` 使用真实交易与角色接口；`death_revive_tests.gd` 验证可替换回调、重复请求、失败重试、动画、窄屏和无卡分支；`death_purchase_tests.gd` 检查购买、扣款及重开；`revive_world_tests.gd` 覆盖四关复活后的移动、战斗、进度、开门和机关。四套共148项通过，使用隔离档案，未赠送实际玩家金币。
