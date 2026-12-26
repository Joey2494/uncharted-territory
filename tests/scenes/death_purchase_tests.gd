extends "res://tests/scenes/revive_gameplay_tests.gd"
## Integration coverage for the death purchase, using an isolated profile.
func _initialize() -> void:
	PROFILE.override_path = "user://death-purchase-profile.cfg"
	PROGRESS.override_path = "user://death-purchase-progress.cfg"
	PROFILE.ensure_loaded()
	run.call_deferred()

func fixture(coins: int, cards := 0, earnings := 0) -> void:
	PROFILE.coins = coins
	PROFILE.inventory = {CATALOG.REVIVE_CARD:cards}
	PROFILE.save()
	await start()
	host._on_run_started()
	await physics(8)
	host._items._change_gold(earnings)
	await kill()

func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	await fixture(PRICE-1)
	var choice: Node = host._revive
	check(choice.panel.visible and choice.use_button.disabled and choice.buy_button.disabled and not choice.abandon_button.disabled,"No cards and 79 coins keep restart available")
	check(str(PRICE-1) in choice.count_label.text and "0" in choice.count_label.text,"Death view shows actual balances")
	choice.request_use()
	choice.request_purchase()
	check(host._player.is_dead() and host._items.gold == PRICE-1 and choice.panel.visible,"Insufficient resources do not charge or leave the choice")
	await capture("01-insufficient")
	await fixture(PRICE)
	choice = host._revive
	check(not choice.buy_button.disabled,"Exactly 80 coins permits immediate revival with zero cards")
	await capture("02-death-options")
	root.size = Vector2i(720,1080)
	await frames(12)
	check(Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(choice.panel.get_node("%Card").get_global_rect()),"Portrait layout contains the entire card")
	await capture("03-portrait")
	root.size = Vector2i(960,540)
	await frames(12)
	check(Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(choice.panel.get_node("%Card").get_global_rect()),"Small landscape contains the entire card")
	await capture("04-small-landscape")
	root.size = Vector2i(1280,720)
	var original := block_saves()
	choice.request_purchase()
	check(host._player.is_dead() and host._items.gold == PRICE and PROFILE.coins == PRICE and choice.panel.visible,"Failed save rolls back payment and keeps the actor dead")
	check(not choice.buy_button.disabled and not choice.abandon_button.disabled,"Failed payment unlocks retry and restart")
	restore_saves(original)
	var position: Vector3 = host._player.global_position
	var elapsed: float = host._elapsed_seconds
	await click(choice.buy_button)
	check(host._run_state == host.RunState.PLAYING and host._player.hp == host._player.max_hp and host._player.is_invulnerable(),"Paid revival restores HP, protection and the playing state")
	check(host._items.gold == 0 and PROFILE.coins == 0 and host._items.get_revive_card_count() == 0,"The listed card price is durably charged without leaving a purchased card")
	check(host._player.global_position.distance_to(position) < 1 and host._elapsed_seconds >= elapsed,"Paid revival preserves the room, position and run clock")
	choice.request_purchase()
	check(PROFILE.coins == 0,"Repeat click after success cannot charge twice")
	await kill()
	check(host._revive.panel.visible and host._revive.buy_button.disabled,"Next death refreshes depleted wallet")
	host._revive.abandon()
	await start()
	check(host._items.gold == 0,"Later death and reload cannot refund paid saved coins")
	await fixture(PRICE+20,2,30)
	choice = host._revive
	choice.request_purchase()
	check(host._items.gold == 50 and PROFILE.coins == 50 and host._items.pending_gold() == 0 and host._items.get_revive_card_count() == 2,"Payment spends 30 pending coins before saved coins, preserving owned cards")
	await fixture(PRICE+20,0,-10)
	host._revive.request_purchase()
	check(host._items.gold == 10 and PROFILE.coins == 20 and host._items.pending_gold() == -10,"Payment respects existing run spending without double charging")
	await fixture(0,0,PRICE)
	host._revive.request_purchase()
	check(host._run_state == host.RunState.PLAYING and host._items.gold == 0 and PROFILE.coins == 0,"Pending earnings alone can fund revival")
	await fixture(PRICE,CATALOG.MAX_STACK)
	host._revive.request_purchase()
	check(host._run_state == host.RunState.PLAYING and host._items.get_revive_card_count() == CATALOG.MAX_STACK and host._items.gold == 0,"Immediate purchase works with a full card stack and consumes only the new card")
	await fixture(PRICE,1)
	host._revive.request_use()
	check(host._run_state == host.RunState.PLAYING and host._items.gold == PRICE and PROFILE.inventory[CATALOG.REVIVE_CARD] == 0,"Card revival consumes one card without charging coins")
	await fixture(PRICE,1,7)
	choice = host._revive
	var callbacks: Array[Callable] = []
	choice.purchase_handler = func(_token,_player,done): callbacks.append(done)
	choice.request_purchase()
	var token: String = choice._request
	choice.request_purchase()
	choice.request_use()
	choice._restart()
	check(callbacks.size() == 1 and choice.use_button.disabled and choice.buy_button.disabled and choice.abandon_button.disabled and choice.retry_button.disabled and not host.retry_checkpoint(),"Pending purchase locks all actions and rejects duplicate requests")
	check(not choice.resolve_use("stale",true),"Stale purchase callback is rejected")
	callbacks[0].call(false,"购买失败，请重试")
	check(choice.panel.visible and not choice.buy_button.disabled and host._items.gold == PRICE+7,"Failure restores choices without spending funds")
	check(not choice.resolve_use(token,true),"Completed failure cannot later resolve as success")
	await click(choice.abandon_button)
	var deadline := Time.get_ticks_msec()+15000
	while Time.get_ticks_msec() < deadline and (current_scene == host or current_scene == null or not current_scene.is_node_ready()):
		await process_frame
	await frames()
	check(current_scene != host and current_scene.get_run_state() == current_scene.RunState.PLAYING and not paused,"Confirmed restart reloads the level directly")
	check(PROFILE.coins == PRICE and PROFILE.inventory[CATALOG.REVIVE_CARD] == 1,"Restart preserves owned cards and saved coins while discarding pending earnings")
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames()
	print("DEATH_PURCHASE_RESULT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
