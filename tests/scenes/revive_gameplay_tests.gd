extends SceneTree
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
const CATALOG := preload("res://data/item_catalog.gd")
const PRICE: int = CATALOG.ITEMS[CATALOG.REVIVE_CARD].price
var host: Node
var checks := 0
var failures := 0
func _initialize() -> void:
	PROFILE.override_path = "user://revive-gameplay-profile.cfg"
	PROGRESS.override_path = "user://revive-gameplay-progress.cfg"
	PROFILE.ensure_loaded()
	PROFILE.inventory = {}
	PROFILE.coins = 3*PRICE
	PROFILE.save()
	run.call_deferred()
func frames(n := 8) -> void:
	for i in n: await process_frame
func physics(n := 8) -> void:
	for i in n: await physics_frame
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",label)
func start(scene := "res://Main.tscn") -> void:
	change_scene_to_file(scene)
	await frames(20)
	host = current_scene
func click(control: Control) -> void:
	await frames(3)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = control.get_global_rect().get_center()
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	await frames()
func capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args(): return
	await frames(10)
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(OS.get_environment("GODOT_TEST_OUTPUT_DIR").path_join(label+".png")) == OK,"Capture "+label)
func kill() -> void:
	host._items.guard_active = false
	host._player.shield = 0
	host._player._invulnerability_remaining = 0.0
	host._player.take_damage(999)
	for i in 240:
		if host._run_state != host.RunState.DYING: break
		await physics_frame
	await frames()
func block_saves() -> String:
	var original := PROFILE.override_path
	PROFILE.override_path = "user://missing-revive-directory/profile.cfg"
	PROFILE._loaded_path = PROFILE.override_path
	return original
func restore_saves(path: String) -> void:
	PROFILE.override_path = path
	PROFILE._loaded_path = path
func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	await start()
	host._start_screen.get_node("%ShopButton").pressed.emit()
	await frames()
	var shop: Control = host._commerce.shop
	var buy: Button = shop.get_product_card(&"revive_card").get_buy_button()
	check(not buy.disabled,"Real shop permits a funded revive purchase")
	await click(buy)
	check(host._items.gold == 2*PRICE and host._items.get_revive_card_count() == 1,"Actual purchase spends 80 and delivers one card")
	check(PROFILE.coins == 2*PRICE and PROFILE.inventory.get(CATALOG.REVIVE_CARD,0) == 1,"Menu purchase atomically persists wallet and inventory")
	await click(buy)
	check(host._items.gold == PRICE and host._items.get_count(CATALOG.REVIVE_CARD) == 2,"Two purchases produce two cards, without a display-only count")
	await capture("01-purchased")
	host._items._local_gold = -PRICE
	check(host._items.get_purchase_error(CATALOG.REVIVE_CARD,1,host._commerce) == "金币不足" and not host._items.purchase_revive_card(host._commerce),"Insufficient funds cannot grant a card")
	host._items._local_gold = 0
	host._items.revive_card_count = CATALOG.MAX_STACK
	check(host._items.get_purchase_error(CATALOG.REVIVE_CARD,1,host._commerce) == "背包已满","Revive cards share stack capacity checks")
	host._items.revive_card_count = 2
	var original := block_saves()
	check(not host._items.purchase_revive_card(host._commerce) and host._items.get_revive_card_count() == 2 and PROFILE.coins == PRICE,"Save failure rolls back purchase without charging or granting")
	restore_saves(original)
	host._commerce.close_panel()
	host._commerce.open_menu_backpack()
	await frames()
	var entries: Array = preload("res://scenes/items/commerce_presenter.gd").backpack(host._items,host._commerce)
	check(entries.any(func(item): return item.id == &"revive_card" and item.count == 2 and not item.can_use and item.use_label == "死亡后选择使用"),"Backpack shows actual cards with death-only use")
	await capture("02-backpack")
	host._commerce.close_panel()
	await start()
	check(host._items.get_revive_card_count() == 2 and host._items.gold == PRICE,"Scene reload preserves purchased cards and wallet")
	host._on_run_started()
	await physics(12)
	host._items._change_gold(7)
	var position: Vector3 = host._player.global_position
	check(not host._player.revive() and not host._items.consume_revive_card(),"Living actor cannot consume or revive")
	await kill()
	check(host._run_state == host.RunState.REVIVE and host._revive.panel.visible,"Real purchased inventory opens the death choice without a mock provider")
	await capture("03-owned-death-choice")
	original = block_saves()
	host._revive.request_use()
	check(host._player.is_dead() and host._items.get_revive_card_count() == 2 and PROFILE.inventory[CATALOG.REVIVE_CARD] == 2,"Failed durable consumption does not spend card or revive")
	restore_saves(original)
	await click(host._revive.use_button)
	check(host._run_state == host.RunState.PLAYING and host._player.hp == host._player.max_hp and not host._player.is_dead(),"Real use restores full HP and resumes gameplay")
	check(host._items.get_revive_card_count() == 1 and PROFILE.inventory[CATALOG.REVIVE_CARD] == 1,"Use consumes exactly one saved card durably")
	check(host._player.is_physics_processing() and host._player.is_processing_unhandled_input() and host._player.get_node("LocomotionAnimation").is_physics_processing(),"Movement, input and locomotion are restored")
	check(host._items.gold == PRICE+7 and host._player.global_position.distance_to(position) < 1,"Revival preserves run rewards and position")
	check(host._player.is_invulnerable(),"Brief protection applies after revival")
	await physics(10)
	check(host._player.get_node("WeaponLoadout").try_attack(),"Weapon attack works after revival")
	await physics(200)
	position = host._player.global_position
	Input.action_press("move_forward")
	await physics(10)
	Input.action_release("move_forward")
	check(host._player.global_position.distance_to(position) > 0.1,"Movement actually advances the restored actor")
	await physics(5)
	check(host._player.try_dodge(),"Dodge works after revival")
	await physics(20)
	await capture("04-revived")
	await kill()
	check(host._run_state == host.RunState.REVIVE and host._items.get_revive_card_count() == 1,"Second death repeats animation and offers remaining card")
	host._revive.request_use()
	check(host._run_state == host.RunState.PLAYING and host._items.get_revive_card_count() == 0,"Second use consumes the last card and revives again")
	await kill()
	check(host._run_state == host.RunState.REVIVE and host._revive.use_button.disabled,"Exhausted inventory still offers purchase and restart")
	host._revive.abandon()
	await start()
	check(host._items.get_revive_card_count() == 0 and host._items.gold == PRICE,"Failed run and reload never restore spent permanent cards")
	# Other characters use the same real service and reset their actual animation state.
	PROFILE.unlocked = ["knight","lan","iron","astra"]
	for id in ["lan","iron","astra"]:
		PROFILE.inventory[CATALOG.REVIVE_CARD] = 1
		PROFILE.set_selected_character(id)
		await start()
		host._on_run_started()
		await physics(8)
		await kill()
		host._revive.request_use()
		check(host._player.character_id == id and host._run_state == host.RunState.PLAYING and not host._player.is_dead() and host._items.get_revive_card_count() == 0,"Real revive works for "+id)
		await physics(8)
		check(host._player.get_node("WeaponLoadout").try_attack(),"Restored weapon works for "+id)
	PROFILE.set_selected_character("knight")
	PROFILE.inventory[CATALOG.REVIVE_CARD] = 1
	PROFILE.save()
	await start("res://scenes/dungeon/Level04Run.tscn")
	host._on_run_started()
	await physics(8)
	await kill()
	check(host._revive.panel.visible,"Level four uses the same real inventory death choice")
	host._revive.abandon()
	check(host._run_state == host.RunState.DEAD and PROFILE.inventory[CATALOG.REVIVE_CARD] == 1,"Level four give-up keeps the unconsumed saved card")
	# Combat purchases retain the established pending-run economy rather than writing winnings early.
	PROFILE.inventory[CATALOG.REVIVE_CARD] = 0
	PROFILE.coins = 2*PRICE
	PROFILE.save()
	await start()
	host._on_run_started()
	await physics(8)
	check(not host._items.purchase_revive_card(host._commerce),"Closed shop cannot spend gold through the purchase port")
	host._commerce.open_shop()
	await frames()
	await click(host._commerce.shop.get_product_card(&"revive_card").get_buy_button())
	check(host._items.gold == PRICE and host._items.get_revive_card_count() == 1 and PROFILE.coins == 2*PRICE and PROFILE.inventory[CATALOG.REVIVE_CARD] == 0,"Combat purchase uses run gold and inventory without prematurely persisting run results")
	host._commerce.close_panel()
	await physics(8)
	await kill()
	host._revive.request_use()
	check(host._run_state == host.RunState.PLAYING and host._items.get_revive_card_count() == 0,"A newly bought run card can revive without consuming a nonexistent saved card")
	await kill()
	host._revive.abandon()
	check(host._run_state == host.RunState.DEAD and host._items.gold == 2*PRICE,"Failed run retains the established rollback policy for its purchases")
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames()
	print("REVIVE_GAMEPLAY_RESULT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
