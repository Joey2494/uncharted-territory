extends Control
## Presentation and intents only. Supply data from a mock or a real provider.
signal purchase_requested(item_id: StringName)
signal backpack_requested
signal back_requested
signal revive_purchase_requested(request_id: String)
signal revive_purchase_finished(request_id: String, success: bool, message: String)
const PRODUCT_CARD = preload("res://scenes/ui/shop_product_card.gd")
const REVIVE_CARD = preload("res://scenes/ui/revive_product_card.gd")
const REVIVE_ID: StringName = &"revive_card"
const UI_STYLE = preload("res://scenes/ui/commerce_ui_style.gd")
var _cards: Dictionary = {}
var _ids: Array[StringName] = []
var _products: Array = []
var _gold := 0
var _revive_handler := Callable()
var _revive_request := ""
var _revive_data := {"id":REVIVE_ID,"name":"复活卡","category":"特殊卡牌",
	"summary":"角色倒下后，提供一次重新站起的机会。",
	"price":preload("res://data/item_catalog.gd").ITEMS[8].price,"owned":0,"can_buy":true,"purchase_label":"购买",
	"icon":preload("res://assets/ui/revive_card.svg"),"tint":Color.WHITE}

func _ready() -> void:
	theme = UI_STYLE.create_theme()
	%BackButton.pressed.connect(func() -> void: back_requested.emit())
	%BackpackTab.pressed.connect(func() -> void: backpack_requested.emit())

func set_shop_data(gold: int, products: Array) -> void:
	_gold = gold
	_products = products.duplicate(true)
	_render_products()

func _render_products() -> void:
	var gold := _gold
	var products: Array = []
	var revive := _revive_data.duplicate(true)
	for product in _products:
		if product is Dictionary and StringName(product.get("id","")) == REVIVE_ID:
			revive.merge(product,true)
	if not _revive_request.is_empty():
		revive.can_buy = false
		revive.purchase_label = "购买中…"
	products.append(revive)
	for product in _products:
		if product is Dictionary and StringName(product.get("id","")) != REVIVE_ID: products.append(product)
	%WalletLabel.text = "金币 %d" % maxi(gold,0)
	var ids: Array[StringName] = []
	for product in products:
		if product is Dictionary and product.get("id") != null:
			var id := StringName(product.id)
			if not ids.has(id):
				ids.append(id)
	if ids != _ids:
		for card in %ProductGrid.get_children():
			%ProductGrid.remove_child(card)
			card.queue_free()
		_cards.clear()
		_ids = ids
		for id in ids:
			var card = REVIVE_CARD.new() if id == REVIVE_ID else PRODUCT_CARD.new()
			card.name = String(id).to_pascal_case() + "Product"
			card.purchase_requested.connect(_request_purchase)
			%ProductGrid.add_child(card)
			_cards[id] = card
	for product in products:
		if product is Dictionary and _cards.has(StringName(product.get("id",""))):
			_cards[StringName(product.id)].update_product(product)

## Connected service supplies authoritative catalog pricing, eligibility and ownership.
func set_revive_product_data(data: Dictionary) -> void:
	_revive_data.merge(data.duplicate(true),true)
	_revive_data.id = REVIVE_ID
	for product in _products:
		if StringName(product.get("id","")) == REVIVE_ID: product.merge(data.duplicate(true),true)
	if is_node_ready(): _render_products()

## handler(request_id, completion). completion(success, message, authoritative_product_data).
func set_revive_purchase_handler(handler: Callable) -> void:
	_revive_handler = handler

func _request_purchase(item_id: StringName) -> void:
	if item_id != REVIVE_ID:
		purchase_requested.emit(item_id)
		return
	if not _revive_request.is_empty(): return
	if not _revive_handler.is_valid() and revive_purchase_requested.get_connections().is_empty():
		show_feedback("复活卡购买服务尚未接入，暂不可购买。",false)
		return
	_revive_request = "revive-%d" % Time.get_ticks_usec()
	var token := _revive_request
	_render_products()
	show_feedback("正在购买复活卡…",true)
	if _revive_handler.is_valid():
		_revive_handler.call(token,func(success: bool, message: String, data: Dictionary = {}) -> void:
			resolve_revive_purchase(token,success,message,data))
	else:
		revive_purchase_requested.emit(token)

func resolve_revive_purchase(request_id: String, success: bool, message: String, product_data: Dictionary = {}) -> bool:
	if request_id.is_empty() or request_id != _revive_request: return false
	_revive_request = ""
	_revive_data.merge(product_data.duplicate(true),true)
	_revive_data.id = REVIVE_ID
	for product in _products:
		if StringName(product.get("id","")) == REVIVE_ID: product.merge(product_data.duplicate(true),true)
	_render_products()
	show_feedback(message if not message.is_empty() else ("复活卡购买成功" if success else "购买失败，请重试"),success)
	revive_purchase_finished.emit(request_id,success,message)
	return true

func show_shop(back_label: String = "返回主菜单") -> void:
	%BackButton.text = back_label
	show_feedback("购买补给与两种独立弹药，物品收入背包。",true)
	show()
	var target: Button = %BackButton
	for id in _ids:
		var buy: Button = _cards[id].get_buy_button()
		if not buy.disabled:
			target = buy
			break
	_safe_focus.call_deferred(target)

func show_feedback(message: String, success: bool) -> void:
	%FeedbackLabel.text = message
	%FeedbackLabel.add_theme_color_override("font_color",Color("b7c294") if success else Color("d9a08a"))

func get_product_card(item_id: StringName) -> PanelContainer:
	return _cards.get(item_id)


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		back_requested.emit()


func set_demo_mode(enabled: bool) -> void:
	%ModeLabel.text = "演示数据 · 每次启动重置 · Esc 返回" if enabled else "Esc 返回"


func _safe_focus(control: Control) -> void:
	if is_instance_valid(control) and control.is_inside_tree() and control.is_visible_in_tree():
		control.grab_focus()
