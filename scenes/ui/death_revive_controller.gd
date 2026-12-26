extends Node
## Death-choice UI and service ports. The service owns card consumption and actor restoration.
signal use_requested(request_id: String, player: Node)
signal revival_confirmed
signal abandoned
const CATALOG := preload("res://data/item_catalog.gd")
const PALETTE := preload("res://scenes/ui/upgrade_palette.gd")
var count_provider := Callable()
var use_handler := Callable()
var purchase_handler := Callable()
var buy_button: Button
var panel: Control
var use_button: Button
var retry_button: Button
var abandon_button: Button
var count_label: Label
var feedback: Label
var _request := ""
@onready var host: Node = get_parent()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 70
	add_child(layer)
	panel = preload("res://scenes/ui/death_screen.tscn").instantiate()
	layer.add_child(panel)
	panel.get_node("%RevivalOptions").show()
	use_button = panel.get_node("%UseCardButton")
	buy_button = panel.get_node("%BuyReviveButton")
	retry_button = panel.get_node("%RetryButton")
	retry_button.show()
	retry_button.pressed.connect(host.retry_checkpoint)
	abandon_button = panel.get_node("%RestartButton")
	count_label = panel.get_node("%Resources")
	feedback = panel.get_node("%Feedback")
	for button in [use_button,buy_button,retry_button,abandon_button]:
		button.add_theme_stylebox_override("normal",PALETTE.box(Color("29251b"),Color("8c754a"),12))
		button.add_theme_stylebox_override("hover",PALETTE.box(Color("3b3121"),Color("d1b77f"),12))
		button.add_theme_stylebox_override("focus",PALETTE.box(Color(0,0,0,0),Color("e2c88e"),12))
	retry_button.add_theme_stylebox_override("normal",PALETTE.box(Color("514329"),Color("b5995e"),12))
	use_button.pressed.connect(request_use)
	buy_button.pressed.connect(request_purchase)
	panel.restart_requested.connect(_restart)
	host._items.state_changed.connect(func(_snapshot):
		if panel.visible: _update_buttons())
	panel.hide()

func configure(count_query: Callable, handler: Callable = Callable(), purchase: Callable = Callable()) -> void:
	count_provider = count_query
	use_handler = handler
	purchase_handler = purchase

func get_card_count() -> int:
	if count_provider.is_valid(): return maxi(0,int(count_provider.call()))
	if host._items.has_method("get_revive_card_count"):
		return maxi(0,int(host._items.get_revive_card_count()))
	return 0

func show_choice() -> void:
	_request = ""
	feedback.text = ""
	panel.get_node("Center/Card/Padding/Content/Description").text = "从「%s」重试，保留机关进度。\n重新开始将回到入口，重置本关。" % host._safety.checkpoint_name
	_update_buttons()
	panel.total_rooms = host._hud.total_rooms
	panel.set_room_index(host._death_room_index)
	panel.show()
	_focus_retry.call_deferred()

func _focus_retry() -> void:
	if panel.is_visible_in_tree(): retry_button.grab_focus()

func _update_buttons() -> void:
	var price: int = CATALOG.get_item(CATALOG.REVIVE_CARD).price
	buy_button.text = "支付%d金币购买并立即复活" % price
	count_label.text = "复活卡：%d 张     金币：%d" % [get_card_count(),host._items.gold]
	var busy := not _request.is_empty()
	use_button.disabled = busy or get_card_count() <= 0
	buy_button.disabled = busy or host._items.gold < price
	retry_button.disabled = busy
	abandon_button.disabled = busy
	use_button.tooltip_text = "没有可用复活卡" if get_card_count() <= 0 else "消耗一张复活卡，原地满血复活"
	buy_button.tooltip_text = "金币不足，需要%d金币" % price if host._items.gold < price else "支付%d金币，购买后立即使用" % price

func can_choose() -> bool:
	return panel.is_visible_in_tree() and _request.is_empty()

func _restart() -> void:
	if not can_choose(): return
	abandon()
	if host.get_run_state() == host.RunState.DEAD:
		host.restart_run()

func request_purchase() -> void:
	var price: int = CATALOG.get_item(CATALOG.REVIVE_CARD).price
	if not panel.visible or not _request.is_empty(): return
	if host._items.gold < price:
		feedback.text = "金币不足，需要%d金币。" % price
		_update_buttons()
		return
	if not purchase_handler.is_valid():
		feedback.text = "购买服务尚未接入，请稍后重试。"
		return
	_request = "death-buy-revive-%d" % Time.get_ticks_usec()
	var token := _request
	feedback.text = "正在购买并复活…"
	_update_buttons()
	purchase_handler.call(token,host._player,func(success: bool, message: String = "") -> void:
		resolve_use(token,success,message))

func request_use() -> void:
	if not panel.visible or not _request.is_empty(): return
	if get_card_count() <= 0:
		feedback.text = "没有可用复活卡。"
		_update_buttons()
		return
	if not use_handler.is_valid() and use_requested.get_connections().is_empty():
		feedback.text = "复活服务尚未接入，请稍后重试或重新开始。"
		return
	_request = "death-revive-%d" % Time.get_ticks_usec()
	var token := _request
	feedback.text = "正在使用复活卡…"
	_update_buttons()
	if use_handler.is_valid():
		use_handler.call(token,host._player,func(success: bool, message: String = "") -> void:
			resolve_use(token,success,message))
	else:
		use_requested.emit(token,host._player)

func resolve_use(token: String, success: bool, message: String = "") -> bool:
	if token.is_empty() or token != _request or not panel.visible: return false
	_request = ""
	# A success label alone cannot revive the actor or release the frozen world.
	if success and not host._player.is_dead() and host._player.hp > 0:
		panel.hide()
		revival_confirmed.emit()
	else:
		feedback.text = message if not message.is_empty() else ("角色尚未恢复，请重试或重新开始。" if success else "使用失败，请重试或重新开始。")
		_update_buttons()
	return true

func abandon() -> void:
	if not panel.visible or not _request.is_empty(): return
	panel.hide()
	abandoned.emit()

func _input(event: InputEvent) -> void:
	if not panel.is_visible_in_tree(): return
	# This local modal uses mouse / Enter. Swallow both halves of Space without changing ui_accept.
	if event is InputEventKey and (event.keycode == KEY_SPACE or event.physical_keycode == KEY_SPACE):
		get_viewport().set_input_as_handled()
	elif event.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		if event.is_action_pressed("ui_cancel") and not event.is_echo(): retry_button.grab_focus()
