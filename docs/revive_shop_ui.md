# 复活卡：购买与库存

复活卡现为真实商品：`Catalog.REVIVE_CARD = 8`，价格 80 金币、每次购买 1 张、最多 999 张。商品价格与描述来自 `data/item_catalog.gd`；复用现有商城金币、背包槽位、图标及商品结果反馈。复活卡在背包显示真实数量，按钮为「死亡后选择使用」，不能在存活时使用。

## 交易与保存

- 主菜单购买：原子保存本次复活卡扣款与发放。跨场景、选关及重启仍持有，不因尚未进入关卡而丢失；不提前结算其他商品的待结算变动。
- 战斗商城购买：沿用现有本轮金币与背包交易，通关才保存、失败 / 重开丢弃本轮变动。
- 死亡消耗：优先用本轮新购卡；消耗已保存卡时立即原子保存扣减，避免失败或重开后恢复已用卡。
- 死亡界面购买并立即复活：支付80金币，优先使用本轮正收益，剩余费用从永久金币保存扣除；不占额外背包空间、不扣已有卡。存档失败保持原余额与死亡状态，永久余额已扣部分不会因后来失败或重开返还。
- 购买 / 消耗存档失败回滚；不足金币、叠加上限、非商城状态、重复请求均拒绝。购买结果不能通过 UI 回调伪造扣费或库存。
- 未修改旧存档格式，背包新增整数 ID 8，旧存档缺失时读取为 0。没有向实际玩家档案赠送测试金币或道具。

## 独立接口

`Main` 自动安装 `ReviveCardService`（`scripts/integration/revive_card_service.gd`）。可替换整层适配器，也可继续用现有 UI 的 setter / 信号接入正式后端。

| 层 | 接口 | 职责 |
| --- | --- | --- |
| 商品 | `Catalog.get_item(Catalog.REVIVE_CARD)` | 价格、名称、描述 |
| 购买 | `ItemInventory.purchase_revive_card(commerce)` | 权限、金币、容量、菜单持久化 / 本轮交易 |
| 库存 | `ItemInventory.get_revive_card_count()` / `get_count(8)` / `get_snapshot()` | 真实数量及通知 |
| 消耗 | `ItemInventory.consume_revive_card()` | 死亡完成后减一，保存失败则不扣 |
| 档案 | `Profile.change_backpack_item(id, quantity_delta, gold_delta)` | 用既有原子写档和回滚保存单品交易 |
| 购买适配器 | `ReviveCardService.purchase(request_id, done)` | 防重入、调用购买、刷新商城、返回结果 |

商城仍保留 `set_revive_product_data(data)`、`set_revive_purchase_handler(handler)`、`revive_purchase_requested(request_id)`、`resolve_revive_purchase(request_id, success, message, product_data)`、`revive_purchase_finished(...)`。回调配置时优先于请求信号，避免双重发单；只接受当前请求 ID。正式服务应返回真实 `price / owned / can_buy / purchase_label` 快照。真实商城刷新会覆盖旧的 UI 展示数据。

验证：`tests/scenes/revive_gameplay_tests.gd` 覆盖真实购买、保存 / 失败回滚、背包、跨场景、连续死亡消耗复活、耗尽、四个角色及第四关，并覆盖战斗内购买及原本轮交易回滚。`revive_shop_tests.gd` 单独断开默认适配器，验证可替换 UI 端口。
