extends Node
## Replaceable adapter. Purchase / inventory / consume / actor restoration stay independent.
const Catalog := preload("res://data/item_catalog.gd")
const Presenter := preload("res://scenes/items/commerce_presenter.gd")
const Profile := preload("res://scripts/integration/player_profile.gd")
@onready var host: Node = get_parent()
var _completed: Dictionary = {}
var _using := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	host._commerce.shop.set_revive_purchase_handler(purchase)
	host._revive.configure(get_count,use,purchase_and_revive)

func get_count() -> int:
	return host._items.get_revive_card_count()

func product_snapshot() -> Dictionary:
	for product in Presenter.products(host._items,host._commerce):
		if product.id == &"revive_card": return product
	return {}

func purchase(request_id: String, done: Callable) -> void:
	if request_id.is_empty() or not host._commerce.allows_inventory_action(host._items,true) or host._transition_queued:
		done.call(false,"当前无法购买",product_snapshot())
		return
	if _completed.has(request_id):
		done.call(false,"重复购买请求已忽略",product_snapshot())
		return
	_completed[request_id] = true
	var error: String = host._items.get_purchase_error(Catalog.REVIVE_CARD,1,host._commerce)
	var ok := false
	if error.is_empty():
		ok = host._items.purchase_revive_card(host._commerce)
		if not ok: error = Profile.message if not Profile.message.is_empty() else "购买失败，请重试"
	host._commerce._refresh()
	done.call(ok,"已购入复活卡 ×1" if ok else error,product_snapshot())

func consume() -> bool:
	return host._items.consume_revive_card()

func revive_player(player: Node) -> bool:
	return player.revive()

func purchase_and_revive(request_id: String, player: Node, done: Callable) -> void:
	if request_id.is_empty() or _using or _completed.has(request_id) or player != host._player or host._transition_queued or host._run_state != host.RunState.REVIVE:
		done.call(false,"当前无法复活")
		return
	_completed[request_id] = true
	if not player.can_revive() or host._items.gold < int(Catalog.get_item(Catalog.REVIVE_CARD).price):
		done.call(false,"金币不足或角色尚未完成死亡动画")
		return
	_using = true
	var ok: bool = host._items.purchase_immediate_revival()
	_using = false
	done.call(ok,"复活成功" if ok else "购买复活失败，请检查存档后重试。")

func use(request_id: String, player: Node, done: Callable) -> void:
	if request_id.is_empty() or _using or _completed.has(request_id) or player != host._player or host._transition_queued or host._run_state != host.RunState.REVIVE:
		done.call(false,"当前无法复活")
		return
	_completed[request_id] = true
	if get_count() <= 0 or not player.can_revive():
		done.call(false,"没有可用复活卡或角色尚未完成死亡动画")
		return
	_using = true
	var ok := consume()
	if ok: ok = revive_player(player)
	_using = false
	done.call(ok,"复活成功" if ok else (Profile.message if not Profile.message.is_empty() else "复活失败，请重试"))
