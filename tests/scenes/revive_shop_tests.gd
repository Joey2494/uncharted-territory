extends SceneTree
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
var checks := 0
var failures := 0
var requested: Array = []
var results: Array = []
var completion := Callable()

func _initialize() -> void:
	PROFILE.override_path = "user://revive-ui-profile.cfg"
	PROGRESS.override_path = "user://revive-ui-progress.cfg"
	PROFILE.set_coins(2*int(preload("res://data/item_catalog.gd").ITEMS[8].price))
	run.call_deferred()
func frames(n := 8) -> void:
	for i in n: await process_frame
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",label)
func capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args(): return
	await frames(15)
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(OS.get_environment("GODOT_TEST_OUTPUT_DIR").path_join(label+".png")) == OK,"Capture "+label)
func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://Main.tscn")
	await frames(25)
	var host: Node = current_scene
	host._start_screen.get_node("%ShopButton").pressed.emit()
	await frames()
	var shop: Control = host._commerce.shop
	# Isolate the replaceable UI ports from the now-connected default gameplay service.
	shop.set_revive_purchase_handler(Callable())
	var card: PanelContainer = shop.get_product_card(&"revive_card")
	var wallet: int = host._inventory.gold if "_inventory" in host else host._commerce._inventory.gold
	var inventory: Node = host._commerce._inventory
	var save := FileAccess.get_sha256(PROFILE.override_path)
	check(shop.visible and card != null,"Existing shop includes revive card")
	check(card._name_label.text == "复活卡" and card._price.text == str(preload("res://data/item_catalog.gd").ITEMS[8].price)+" 金币" and card._icon.texture != null,"Icon, name and reference price displayed")
	check(not card._summary.text.is_empty() and card.get_buy_button().text == "购买","Description and purchase action displayed")
	check(shop.get_product_card(&"health_potion") != null,"Original products remain available")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = card.get_buy_button().get_global_rect().get_center()
	click.pressed = true
	root.push_input(click)
	await frames(2)
	click = click.duplicate()
	click.pressed = false
	root.push_input(click)
	await frames()
	check("尚未接入" in shop.get_node("%FeedbackLabel").text and shop._revive_request.is_empty(),"Unconnected UI does not fabricate a purchase or remain pending")
	await capture("01-revive-card")
	shop.revive_purchase_requested.connect(func(token): requested.append(token))
	shop.revive_purchase_finished.connect(func(token,success,message): results.append([token,success,message]))
	card.get_buy_button().pressed.emit()
	var token: String = shop._revive_request
	check(requested.size() == 1 and not token.is_empty() and card.get_buy_button().disabled,"Purchase signal and pending button")
	card.get_buy_button().pressed.emit()
	check(requested.size() == 1,"Pending request prevents duplicate submission")
	check(not shop.resolve_revive_purchase("stale",true,"错误响应"),"Stale result is rejected")
	check(shop.resolve_revive_purchase(token,false,"购买失败，请稍后重试") and not card.get_buy_button().disabled,"Failure feedback permits retry")
	check(results.size() == 1 and not results[0][1],"Failure result signal delivered")
	card.get_buy_button().pressed.emit()
	token = shop._revive_request
	check(shop.resolve_revive_purchase(token,true,"购买成功",{"owned":1,"price":90}),"Authoritative success accepted")
	check(card._owned.text == "已持有 1" and card._price.text == "90 金币","Ownership and price come from result snapshot")
	check(not shop.resolve_revive_purchase(token,true,"重复响应"),"Duplicate success is rejected")
	shop.set_revive_purchase_handler(func(_token,done): completion = done)
	card.get_buy_button().pressed.emit()
	check(completion.is_valid() and requested.size() == 2,"Callback provider takes precedence over signal transport")
	completion.call(true,"服务确认成功",{"owned":2})
	check(card._owned.text == "已持有 2" and results.size() == 3,"Callback result uses the same result port")
	await capture("02-purchase-result")
	shop.set_revive_product_data({"price":120,"can_buy":false,"purchase_label":"暂不可购买"})
	check(card.get_buy_button().disabled and card._price.text == "120 金币","Provider controls eligibility and pricing")
	host._commerce._refresh()
	check(shop.get_product_card(&"revive_card") == card and card._price.text == str(preload("res://data/item_catalog.gd").ITEMS[8].price)+" 金币","Authoritative commerce refresh replaces the UI fixture while preserving the card instance")
	for resolution in [Vector2i(1024,768),Vector2i(720,1080)]:
		root.size = resolution
		await frames(12)
		check(card._icon.size.x >= 72 and card._summary.size.y >= 38,"Card content remains readable at "+str(resolution))
		await capture("03-size-%dx%d" % [resolution.x,resolution.y])
	check(inventory.gold == wallet and FileAccess.get_sha256(PROFILE.override_path) == save,"UI success/failure never spends coins or writes player save")
	# Existing product purchase uses the original inventory transaction, on isolated test data.
	var previous_count: int = inventory.get_count(0)
	shop.get_product_card(&"health_potion").get_buy_button().pressed.emit()
	await frames()
	check(inventory.get_count(0) == previous_count+1 and inventory.gold == wallet-10,"Existing potion purchase still charges and delivers through the original controller")
	host._commerce.close_panel()
	await frames()
	check(host._start_screen.visible,"Shop return flow remains available")
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames()
	print("REVIVE_SHOP_RESULT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
